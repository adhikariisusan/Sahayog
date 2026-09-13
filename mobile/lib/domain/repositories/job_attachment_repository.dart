import 'package:sahayog_mobile/domain/entities/job_attachment.dart';

abstract class JobAttachmentRepository {
  Future<List<JobAttachment>> getAttachments(String jobId);

  Future<JobAttachment> createAttachment({
    required String jobId,
    required List<int> bytes,
    required String fileName,
    required String mimeType,
  });
}
