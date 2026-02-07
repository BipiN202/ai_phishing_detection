/// Represents an email attachment
class Attachment {
  /// Unique attachment identifier (provided by mail provider)
  final String id;

  /// MIME type (e.g., 'application/pdf', 'image/jpeg')
  final String mimeType;

  /// Original filename
  final String filename;

  /// Size in bytes
  final int sizeBytes;

  /// Base64-encoded content (if downloaded)
  final String? data;

  /// Download URL (if provided by provider)
  final String? downloadUrl;

  Attachment({
    required this.id,
    required this.mimeType,
    required this.filename,
    required this.sizeBytes,
    this.data,
    this.downloadUrl,
  });

  /// Convert to JSON for database storage
  Map<String, dynamic> toJson() => {
        'id': id,
        'mimeType': mimeType,
        'filename': filename,
        'sizeBytes': sizeBytes,
        'data': data,
        'downloadUrl': downloadUrl,
      };

  /// Create from JSON
  factory Attachment.fromJson(Map<String, dynamic> json) => Attachment(
        id: json['id'] as String,
        mimeType: json['mimeType'] as String,
        filename: json['filename'] as String,
        sizeBytes: json['sizeBytes'] as int,
        data: json['data'] as String?,
        downloadUrl: json['downloadUrl'] as String?,
      );
}
