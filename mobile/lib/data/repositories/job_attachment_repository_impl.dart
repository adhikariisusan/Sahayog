import 'package:sahayog_mobile/data/datasources/job_attachment_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/job_attachment.dart';
import 'package:sahayog_mobile/domain/repositories/job_attachment_repository.dart';

class JobAttachmentRepositoryImpl implements JobAttachmentRepository {
  JobAttachmentRepositoryImpl(this._remoteDataSource);

  final JobAttachmentRemoteDataSource _remoteDataSource;

  @override
  Future<List<JobAttachment>> getAttachments(String jobId) => _remoteDataSource.fetchAttachments(jobId);

  @override
  Future<JobAttachment> createAttachment({
    required String jobId,
    required String storageKey,
    required String originalFileName,
    required String mimeType,
    required int fileSizeBytes,
  }) => _remoteDataSource.createAttachment(
    jobId: jobId,
    storageKey: storageKey,
    originalFileName: originalFileName,
    mimeType: mimeType,
    fileSizeBytes: fileSizeBytes,
  );
}
