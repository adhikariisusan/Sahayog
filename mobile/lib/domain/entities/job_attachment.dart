class JobAttachment {
  const JobAttachment({
    required this.id,
    required this.jobId,
    required this.storageKey,
    required this.originalFileName,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.sortOrder,
  });

  final String id;
  final String jobId;
  final String storageKey;
  final String originalFileName;
  final String mimeType;
  final int fileSizeBytes;
  final int sortOrder;
}
