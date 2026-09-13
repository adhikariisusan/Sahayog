class JobAttachment {
  const JobAttachment({
    required this.id,
    required this.jobId,
    required this.storageKey,
    required this.url,
    required this.originalFileName,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.sortOrder,
  });

  final String id;
  final String jobId;
  final String storageKey;

  /// Where the actual bytes live — a public object-storage URL. Always
  /// present: the backend computes it from [storageKey] on every read.
  final String url;
  final String originalFileName;
  final String mimeType;
  final int fileSizeBytes;
  final int sortOrder;
}
