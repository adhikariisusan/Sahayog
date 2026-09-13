import 'package:sahayog_mobile/domain/entities/job_attachment.dart';

class JobAttachmentModel extends JobAttachment {
  const JobAttachmentModel({
    required super.id,
    required super.jobId,
    required super.storageKey,
    required super.url,
    required super.originalFileName,
    required super.mimeType,
    required super.fileSizeBytes,
    required super.sortOrder,
  });

  factory JobAttachmentModel.fromJson(Map<String, dynamic> json) {
    return JobAttachmentModel(
      id: json['id'].toString(),
      jobId: json['job_id'].toString(),
      storageKey: json['storage_key'] as String,
      url: json['url'] as String,
      originalFileName: json['original_file_name'] as String,
      mimeType: json['mime_type'] as String,
      fileSizeBytes: json['file_size_bytes'] as int,
      sortOrder: json['sort_order'] as int,
    );
  }
}
