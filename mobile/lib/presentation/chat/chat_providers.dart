import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/common/provider_cache.dart';
import 'package:sahayog_mobile/data/datasources/chat_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/chat_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/repositories/chat_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final chatRemoteDataSourceProvider = Provider<ChatRemoteDataSource>((ref) {
  return ChatRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepositoryImpl(ref.watch(chatRemoteDataSourceProvider));
});

final myConversationsProvider = FutureProvider<List<Conversation>>((ref) {
  return ref.watch(chatRepositoryProvider).getMyConversations();
});

/// The conversation for a job — null until an offer has been accepted (see
/// the backend's bid_service.accept_bid, which creates it automatically).
final jobConversationProvider = FutureProvider.autoDispose.family<Conversation?, String>((ref, jobId) {
  cacheFor(ref);
  return ref.watch(chatRepositoryProvider).getConversationForJob(jobId);
});

/// One thread, including who the other participant is.
///
/// The chat header watches this rather than the [Conversation] it was
/// pushed with, so the name and picture at the top are the server's current
/// answer to "who is on this job" — right after login, after acceptance,
/// after navigating back into it, and after a refresh.
final conversationProvider = FutureProvider.autoDispose.family<Conversation, String>((ref, conversationId) {
  cacheFor(ref);
  return ref.watch(chatRepositoryProvider).getConversation(conversationId);
});
