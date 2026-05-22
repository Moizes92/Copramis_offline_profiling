/// File size validator
///
/// Enforces a maximum file size for document, file, and image fields.
/// The default limit is 3.5 MB — applied across all upload fields.
///
/// Usage:
///   final error = validateFileSize(result.fileSize);
///   final error = validateFileSize(result.fileSize, maxBytes: 1024 * 1024); // 1 MB
library;

/// Maximum allowed file size: 3.5 MB in bytes.
const int kMaxFileSizeBytes = 3_670_016; // 3.5 × 1024 × 1024

/// Validates that a file's size does not exceed [maxBytes].
///
/// [fileSizeBytes] — the actual file size in bytes (from [FileUploadResult.fileSize]).
/// [maxBytes]      — upper limit in bytes (defaults to [kMaxFileSizeBytes] = 3.5 MB).
///
/// Returns `null` if the file is within the allowed size.
String? validateFileSize(
  int? fileSizeBytes, {
  int maxBytes = kMaxFileSizeBytes,
}) {
  if (fileSizeBytes == null) return null;
  if (fileSizeBytes > maxBytes) {
    final maxMb = (maxBytes / (1024 * 1024)).toStringAsFixed(1);
    final actualMb = (fileSizeBytes / (1024 * 1024)).toStringAsFixed(2);
    return 'File size ($actualMb MB) exceeds the maximum allowed size ($maxMb MB)';
  }
  return null;
}
