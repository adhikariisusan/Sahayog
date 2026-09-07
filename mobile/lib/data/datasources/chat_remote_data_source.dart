import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/chat_message_model.dart';
import 'package:sahayog_mobile/data/models/conversation_model.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Talks to the backend's REST chat endpoints and its `/ws/conversations`
/// WebSocket. Only place in the app allowed to make chat network calls,
/// per the Clean Architecture rule that API access is confined to the
/// data layer.
class ChatRemoteDataSource {
  ChatRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;
  WebSocketChannel? _channel;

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

  Stream<ChatMessageModel> connect(String conversationId) async* {
    final token = await _tokenStorage.read();
    final wsBase = _baseUrl.replaceFirst('http://', 'ws://').replaceFirst('https://', 'wss://');
    final uri = Uri.parse('$wsBase/ws/conversations/$conversationId?token=$token');

    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    await channel.ready;

    await for (final raw in channel.stream) {
      yield ChatMessageModel.fromJson(jsonDecode(raw as String) as Map<String, dynamic>);
    }
  }

  void disconnect() {
    _channel?.sink.close();
    _channel = null;
  }
}
