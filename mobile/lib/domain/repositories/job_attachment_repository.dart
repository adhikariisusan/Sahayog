import 'package:sahayog_mobile/domain/entities/job_attachment.dart';

abstract class JobAttachmentRepository {
  Future<List<JobAttachment>> getAttachments(String jobId);

  Future<JobAttachment> createAttachment({
    required String jobId,
    required String storageKey,
    required String originalFileName,
    required String mimeType,
    required int fileSizeBytes,
  });
}
