import 'package:sahayog_mobile/domain/entities/chat_message.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';

abstract class ChatRepository {
  Future<List<Conversation>> getMyConversations();

  Future<Conversation?> getConversationForJob(String jobId);

  /// Re-reads one thread, including who the other participant currently is.
  Future<Conversation> getConversation(String conversationId);

  Future<List<ChatMessage>> getMessages(String conversationId);

  Future<ChatMessage> sendMessage({required String conversationId, required String body});

  /// Opens a real-time connection for `conversationId`. Yields each new
  /// message as it arrives over the WebSocket; the stream ends when
  /// [disconnect] is called or the connection drops.
  Stream<ChatMessage> connect(String conversationId);

  void disconnect();
}
