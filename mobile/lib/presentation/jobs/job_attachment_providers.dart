import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/common/provider_cache.dart';
import 'package:sahayog_mobile/data/datasources/job_attachment_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/job_attachment_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/job_attachment.dart';
import 'package:sahayog_mobile/domain/repositories/job_attachment_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final jobAttachmentRemoteDataSourceProvider = Provider<JobAttachmentRemoteDataSource>((ref) {
  return JobAttachmentRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final jobAttachmentRepositoryProvider = Provider<JobAttachmentRepository>((ref) {
  return JobAttachmentRepositoryImpl(ref.watch(jobAttachmentRemoteDataSourceProvider));
});

final jobAttachmentsProvider = FutureProvider.autoDispose.family<List<JobAttachment>, String>((ref, jobId) {
  cacheFor(ref);
  return ref.watch(jobAttachmentRepositoryProvider).getAttachments(jobId);
});
