class DocumentModel {
  final int id;
  final int userId;
  final String title;
  final String? filename;
  final String fileType;
  final int fileSizeBytes;
  final int wordCount;
  final int charCount;
  final String? content;
  final DateTime createdAt;

  const DocumentModel({
    required this.id,
    required this.userId,
    required this.title,
    this.filename,
    required this.fileType,
    required this.fileSizeBytes,
    required this.wordCount,
    required this.charCount,
    this.content,
    required this.createdAt,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    return DocumentModel(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      title: json['title'] as String,
      filename: json['filename'] as String?,
      fileType: (json['file_type'] as String?) ?? 'text',
      fileSizeBytes: (json['file_size_bytes'] as num?)?.toInt() ?? 0,
      wordCount: (json['word_count'] as num?)?.toInt() ?? 0,
      charCount: (json['char_count'] as num?)?.toInt() ?? 0,
      content: json['content'] as String?,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class ReferenceDocumentModel {
  final int id;
  final String title;
  final String? sourceName;
  final String? filename;
  final String fileType;
  final int wordCount;
  final int sentenceCount;
  final bool isIndexed;
  final DateTime createdAt;

  const ReferenceDocumentModel({
    required this.id,
    required this.title,
    this.sourceName,
    this.filename,
    required this.fileType,
    required this.wordCount,
    required this.sentenceCount,
    required this.isIndexed,
    required this.createdAt,
  });

  factory ReferenceDocumentModel.fromJson(Map<String, dynamic> json) {
    return ReferenceDocumentModel(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String,
      sourceName: json['source_name'] as String?,
      filename: json['filename'] as String?,
      fileType: (json['file_type'] as String?) ?? 'text',
      wordCount: (json['word_count'] as num?)?.toInt() ?? 0,
      sentenceCount: (json['sentence_count'] as num?)?.toInt() ?? 0,
      isIndexed: (json['is_indexed'] as bool?) ?? true,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
