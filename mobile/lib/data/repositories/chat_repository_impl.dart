import 'package:sahayog_mobile/data/datasources/chat_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/chat_message.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/repositories/chat_repository.dart';

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl(this._remoteDataSource);

  final ChatRemoteDataSource _remoteDataSource;

  @override
  Future<List<Conversation>> getMyConversations() => _remoteDataSource.fetchMyConversations();

  @override
  Future<Conversation?> getConversationForJob(String jobId) =>
      _remoteDataSource.fetchConversationForJob(jobId);

  @override
  Future<Conversation> getConversation(String conversationId) =>
      _remoteDataSource.fetchConversation(conversationId);

  @override
  Future<List<ChatMessage>> getMessages(String conversationId) =>
      _remoteDataSource.fetchMessages(conversationId);

  @override
  Future<ChatMessage> sendMessage({required String conversationId, required String body}) =>
      _remoteDataSource.sendMessage(conversationId: conversationId, body: body);

  @override
  Stream<ChatMessage> connect(String conversationId) => _remoteDataSource.connect(conversationId);

  @override
  void disconnect() => _remoteDataSource.disconnect();
}
