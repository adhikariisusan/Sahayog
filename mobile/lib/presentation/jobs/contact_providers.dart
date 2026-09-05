import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/common/provider_cache.dart';
import 'package:sahayog_mobile/data/datasources/contact_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/contact_repository_impl.dart';
import 'package:sahayog_mobile/domain/repositories/contact_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final contactRemoteDataSourceProvider = Provider<ContactRemoteDataSource>((ref) {
  return ContactRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final contactRepositoryProvider = Provider<ContactRepository>((ref) {
  return ContactRepositoryImpl(ref.watch(contactRemoteDataSourceProvider));
});

/// The client's phone number for a job — only ever resolves once that job
/// is COMPLETED and the current user is its accepted provider; otherwise
/// the backend returns 403 and this provider surfaces an AsyncError.
final jobContactProvider = FutureProvider.autoDispose.family<String, String>((ref, jobId) {
  cacheFor(ref);
  return ref.watch(contactRepositoryProvider).getContact(jobId);
});
