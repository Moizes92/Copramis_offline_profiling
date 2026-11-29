/// File Upload Service
/// Handles file uploading and base64 conversion
library;

import 'dart:io';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/core/utils/validators/file_size_validator.dart';

/// Result of file upload operation
class FileUploadResult {
  final File file;
  final String fileName;
  final String base64String;
  final String mimeType;
  final int fileSize;

  FileUploadResult({
    required this.file,
    required this.fileName,
    required this.base64String,
    required this.mimeType,
    required this.fileSize,
  });

  /// Convert to JSON for storage/transmission
  Map<String, dynamic> toJson() => {
    'fileName': fileName,
    'base64': base64String,
    'mimeType': mimeType,
    'fileSize': fileSize,
    'filePath': file.path,
  };

  /// Reconstruct from stored JSON.
  /// [filePath] may be empty (e.g. for edit-loaded docs where the original
  /// file path is no longer available) — the File object is still created so
  /// the rest of the app can use the base64/mimeType/fileName fields normally.
  static FileUploadResult? fromJson(Map<String, dynamic> json) {
    try {
      final path = json['filePath'] as String? ?? '';
      final fileName = json['fileName'] as String?;
      final base64 = json['base64'] as String?;
      final mimeType = json['mimeType'] as String?;
      final fileSize = json['fileSize'];
      if (fileName == null || base64 == null || mimeType == null) return null;
      return FileUploadResult(
        file: File(path),
        fileName: fileName,
        base64String: base64,
        mimeType: mimeType,
        fileSize: fileSize is int ? fileSize : (fileSize as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}

/// File upload service for picking and converting files to base64
class FileUploadService {
  /// Pick a file and convert it to base64
  ///
  /// [allowedExtensions] - List of allowed file extensions (e.g., ['pdf', 'jpg'])
  /// [maxFileSizeBytes] - Maximum file size in bytes (optional)
  ///
  /// Returns [FileUploadResult] on success, null if cancelled or error
  static Future<FileUploadResult?> pickAndConvertFile({
    List<String>? allowedExtensions,
    int? maxFileSizeBytes,
  }) async {
    try {
      // Pick file
      final result = await FilePicker.platform.pickFiles(
        type: allowedExtensions != null && allowedExtensions.isNotEmpty
            ? FileType.custom
            : FileType.any,
        allowedExtensions: allowedExtensions,
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        return null; // User cancelled
      }

      final platformFile = result.files.first;
      if (platformFile.path == null) {
        throw Exception('File path is null');
      }

      final file = File(platformFile.path!);

      // Check if file exists
      if (!await file.exists()) {
        throw Exception('File does not exist');
      }

      // Get file size
      final fileSize = await file.length();

      // Apply the global limit even when the caller does not specify one.
      final effectiveMax =
          maxFileSizeBytes != null && maxFileSizeBytes < kMaxFileSizeBytes
          ? maxFileSizeBytes
          : kMaxFileSizeBytes;
      final sizeError = validateFileSize(fileSize, maxBytes: effectiveMax);
      if (sizeError != null) throw Exception(sizeError);

      // Read file bytes
      final bytes = await file.readAsBytes();

      // Convert to base64
      final base64String = base64Encode(bytes);

      // Determine MIME type
      final mimeType = _getMimeType(platformFile.extension ?? '');

      debugPrint('[FileUploadService] File picked: ${platformFile.name}');
      debugPrint('[FileUploadService] Size: ${_formatFileSize(fileSize)}');
      debugPrint('[FileUploadService] MIME: $mimeType');

      return FileUploadResult(
        file: file,
        fileName: platformFile.name,
        base64String: base64String,
        mimeType: mimeType,
        fileSize: fileSize,
      );
    } catch (e) {
      debugPrint('[FileUploadService] Error: $e');
      rethrow;
    }
  }

  /// Convert an existing file to base64
  static Future<String> fileToBase64(File file) async {
    final bytes = await file.readAsBytes();
    return base64Encode(bytes);
  }

  /// Convert base64 string back to bytes
  static Uint8List base64ToBytes(String base64String) {
    return base64Decode(base64String);
  }

  /// Get MIME type from file extension
  static String _getMimeType(String extension) {
    final ext = extension.toLowerCase().replaceAll('.', '');
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'txt':
        return 'text/plain';
      case 'csv':
        return 'text/csv';
      default:
        return 'application/octet-stream';
    }
  }

  /// Format file size for display
  static String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Format file size in bytes to display string (public helper)
  static String formatFileSize(int bytes) => _formatFileSize(bytes);

  /// Validate file extension
  static bool isValidExtension(
    String fileName,
    List<String> allowedExtensions,
  ) {
    if (allowedExtensions.isEmpty) return true;

    final extension = fileName.split('.').last.toLowerCase();
    return allowedExtensions
        .map((e) => e.toLowerCase().replaceAll('.', ''))
        .contains(extension);
  }
}
