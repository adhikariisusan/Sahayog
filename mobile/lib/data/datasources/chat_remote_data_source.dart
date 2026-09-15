import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/chat_message_model.dart';
import 'package:sahayog_mobile/data/models/conversation_model.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Longest gap between reconnect attempts. Capped rather than growing
/// forever, so a drop that lasts a while still retries at a sensible,
/// bounded pace instead of eventually giving up in all but name.
const _maxReconnectBackoff = Duration(seconds: 30);

/// Talks to the backend's REST chat endpoints and its `/ws/conversations`
/// WebSocket. Only place in the app allowed to make chat network calls,
/// per the Clean Architecture rule that API access is confined to the
/// data layer.
class ChatRemoteDataSource {
  ChatRemoteDataSource({
    http.Client? client,
    String? baseUrl,
    required this._tokenStorage,
    WebSocketChannel Function(Uri uri)? channelFactory,
  }) : _client = client ?? http.Client(),
       _baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
       _channelFactory = channelFactory ?? WebSocketChannel.connect;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  /// The real socket by default; overridable so the reconnect/backoff loop
  /// can be tested against a fake transport instead of a live server.
  final WebSocketChannel Function(Uri uri) _channelFactory;

  WebSocketChannel? _channel;
  StreamController<ChatMessageModel>? _controller;
  Timer? _backoffTimer;
  Completer<void>? _backoffCompleter;

  /// Bumped by every [connect] call and captured by that call's own
  /// reconnect loop; a loop that finds it's no longer current — because
  /// [connect] was called again, or [disconnect] fired — stops touching the
  /// channel/controller instead of racing whatever superseded it. This is
  /// what makes "only one connection at a time" true even if [connect] is
  /// ever called again before a matching [disconnect].
  int _generation = 0;

  Future<List<ConversationModel>> fetchMyConversations() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me/conversations'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => ConversationModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<ConversationModel?> fetchConversationForJob(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/jobs/$jobId/conversation'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return ConversationModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// One thread with its participants resolved — what the chat header
  /// reads on open and on refresh, so the name and picture at the top
  /// always come from the server's view of who is on this job.
  Future<ConversationModel> fetchConversation(String conversationId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/conversations/$conversationId'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to load this conversation.');
    }
    return ConversationModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Fetching a thread's history also marks the other party's messages as
  /// read server-side — the unread dot clears because the user actually
  /// opened the thread, not because a widget rebuilt.
  Future<List<ChatMessageModel>> fetchMessages(String conversationId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/conversations/$conversationId/messages'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => ChatMessageModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<ChatMessageModel> sendMessage({required String conversationId, required String body}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/conversations/$conversationId/messages'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'body': body}),
    );
    if (response.statusCode != 201) {
      throwFailure(response);
    }
    return ChatMessageModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Opens a real-time connection and keeps it open across drops: an
  /// unexpected disconnect (network blip, server restart) is retried with
  /// capped exponential backoff rather than ending the stream. The stream
  /// this returns only ever ends when [disconnect] is called — that's the
  /// one and only "leaving chat" signal, unchanged from before this had
  /// reconnect logic, so nothing about `ChatRepository`'s contract or
  /// `chat_screen.dart`'s usage of it needs to change.
  Stream<ChatMessageModel> connect(String conversationId) {
    // A stray previous connection (connect() called again before a
    // matching disconnect()) is torn down first — never two loops running
    // at once.
    _teardown();
    final generation = ++_generation;
    final controller = StreamController<ChatMessageModel>();
    _controller = controller;
    unawaited(_runConnectionLoop(conversationId, generation, controller));
    return controller.stream;
  }

  Future<void> _runConnectionLoop(
    String conversationId,
    int generation,
    StreamController<ChatMessageModel> controller,
  ) async {
    var attempt = 0;
    while (generation == _generation) {
      try {
        final token = await _tokenStorage.read();
        final wsBase = _baseUrl.replaceFirst('http://', 'ws://').replaceFirst('https://', 'wss://');
        final uri = Uri.parse('$wsBase/ws/conversations/$conversationId?token=$token');

        final channel = _channelFactory(uri);
        if (generation != _generation) {
          // disconnect() fired while the socket was still opening.
          unawaited(channel.sink.close());
          return;
        }
        _channel = channel;
        await channel.ready;
        attempt = 0; // a real connection succeeded — the backoff resets.

        await for (final raw in channel.stream) {
          if (generation != _generation) return;
          controller.add(ChatMessageModel.fromJson(jsonDecode(raw as String) as Map<String, dynamic>));
        }
        // The stream ended — the socket closed. Falls through to retry
        // below unless disconnect() already changed the generation.
      } catch (_) {
        // Connecting failed, or the socket errored — same retry path as an
        // ordinary close. Never surfaced to the stream: a transient drop
        // isn't a chat-loading error, it's exactly what reconnecting exists
        // to paper over.
      }

      if (generation != _generation) return;
      attempt++;
      final backoffSeconds = (1 << (attempt - 1)).clamp(1, _maxReconnectBackoff.inSeconds);
      await _wait(Duration(seconds: backoffSeconds));
    }
  }

  /// A cancellable delay — [disconnect] resolves it immediately (rather
  /// than leaving the loop to wake up on its own timer) so leaving chat
  /// tears down promptly instead of lingering until the next backoff fires.
  Future<void> _wait(Duration duration) {
    final completer = Completer<void>();
    _backoffCompleter = completer;
    _backoffTimer = Timer(duration, () {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  void _teardown() {
    _backoffTimer?.cancel();
    _backoffTimer = null;
    final backoffCompleter = _backoffCompleter;
    if (backoffCompleter != null && !backoffCompleter.isCompleted) {
      backoffCompleter.complete();
    }
    _backoffCompleter = null;
    _channel?.sink.close();
    _channel = null;
    _controller?.close();
    _controller = null;
  }

  void disconnect() {
    // Bumping the generation is what makes the running loop's own checks
    // (`generation == _generation`) stop it from touching anything below —
    // including a channel that's still mid-handshake.
    _generation++;
    _teardown();
  }
}
