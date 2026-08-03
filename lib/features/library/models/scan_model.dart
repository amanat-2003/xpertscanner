/// Represents a row in the scans Supabase table.
///
/// Files for a scan live on disk at `<appDoc>/file_system/<id>/` (flat layout
/// — folders are pure DB metadata, not directories on disk).
class ScanModel {
  final String id;
  final String scanName;
  final String userId;
  final String? folderId;
  final int noOfPages;
  final List<String> pageNamesInOrder;
  final String? pdfQualityLevel;
  final String? pdfPageSize;
  final String? password;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? scanGdBackupId;
  final DateTime? lastBackedUpAt;
  final DateTime? scanContentUpdatedAt;
  final String? thumbnailGdBackupId;
  final DateTime? lastOcrAt;
  final List<String> suggestedQuestions;

  const ScanModel({
    required this.id,
    required this.scanName,
    required this.userId,
    this.folderId,
    required this.noOfPages,
    required this.pageNamesInOrder,
    this.pdfQualityLevel,
    this.pdfPageSize,
    this.password,
    required this.createdAt,
    required this.updatedAt,
    this.scanGdBackupId,
    this.lastBackedUpAt,
    this.scanContentUpdatedAt,
    this.thumbnailGdBackupId,
    this.lastOcrAt,
    this.suggestedQuestions = const [],
  });

  factory ScanModel.fromJson(Map<String, dynamic> json) {
    return ScanModel(
      id: json['id'] as String,
      scanName: json['scan_name'] as String,
      userId: json['user_id'] as String,
      folderId: json['folder_id'] as String?,
      noOfPages: json['no_of_pages'] as int,
      pageNamesInOrder: (json['page_names_in_order'] as List).cast<String>(),
      pdfQualityLevel: json['pdf_quality_level'] as String?,
      pdfPageSize: json['pdf_page_size'] as String?,
      password: json['password'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
      updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
      scanGdBackupId: json['scan_gd_backup_id'] as String?,
      lastBackedUpAt: json['last_backed_up_at'] != null 
          ? DateTime.parse(json['last_backed_up_at'] as String).toUtc() 
          : null,
      scanContentUpdatedAt: json['scan_content_updated_at'] != null 
          ? DateTime.parse(json['scan_content_updated_at'] as String).toUtc() 
          : null,
      thumbnailGdBackupId: json['thumbnail_gd_backup_id'] as String?,
      lastOcrAt: json['last_ocr_at'] != null 
          ? DateTime.parse(json['last_ocr_at'] as String).toUtc() 
          : null,
      suggestedQuestions: (json['suggested_questions'] as List?)?.cast<String>() ?? [],
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'id': id,
      'scan_name': scanName,
      'user_id': userId,
      'folder_id': folderId,
      'no_of_pages': noOfPages,
      'page_names_in_order': pageNamesInOrder,
      'pdf_quality_level': pdfQualityLevel,
      'pdf_page_size': pdfPageSize,
      'password': password,
      'scan_gd_backup_id': scanGdBackupId,
      'last_backed_up_at': lastBackedUpAt?.toIso8601String(),
      'scan_content_updated_at': scanContentUpdatedAt?.toIso8601String(),
      'thumbnail_gd_backup_id': thumbnailGdBackupId,
      'last_ocr_at': lastOcrAt?.toIso8601String(),
      'suggested_questions': suggestedQuestions,
    };
  }

  /// Surface-level copy.
  ScanModel copyWith({
    String? scanName,
    String? folderId,
    bool clearFolderId = false,
    int? noOfPages,
    List<String>? pageNamesInOrder,
    String? pdfQualityLevel,
    String? pdfPageSize,
    String? password,
    bool clearPassword = false,
    bool clearPdfQualityLevel = false,
    bool clearPdfPageSize = false,
    String? scanGdBackupId,
    DateTime? lastBackedUpAt,
    DateTime? scanContentUpdatedAt,
    String? thumbnailGdBackupId,
    bool clearThumbnailGdBackupId = false,
    DateTime? lastOcrAt,
    bool clearLastOcrAt = false,
    List<String>? suggestedQuestions,
  }) {
    return ScanModel(
      id: id,
      scanName: scanName ?? this.scanName,
      userId: userId,
      folderId: clearFolderId ? null : (folderId ?? this.folderId),
      noOfPages: noOfPages ?? this.noOfPages,
      pageNamesInOrder: pageNamesInOrder ?? this.pageNamesInOrder,
      pdfQualityLevel: clearPdfQualityLevel ? null : (pdfQualityLevel ?? this.pdfQualityLevel),
      pdfPageSize: clearPdfPageSize ? null : (pdfPageSize ?? this.pdfPageSize),
      password: clearPassword ? null : (password ?? this.password),
      createdAt: createdAt,
      updatedAt: DateTime.now().toUtc(),
      scanGdBackupId: scanGdBackupId ?? this.scanGdBackupId,
      lastBackedUpAt: lastBackedUpAt ?? this.lastBackedUpAt,
      scanContentUpdatedAt: scanContentUpdatedAt ?? this.scanContentUpdatedAt,
      thumbnailGdBackupId: clearThumbnailGdBackupId ? null : (thumbnailGdBackupId ?? this.thumbnailGdBackupId),
      lastOcrAt: clearLastOcrAt ? null : (lastOcrAt ?? this.lastOcrAt),
      suggestedQuestions: suggestedQuestions ?? this.suggestedQuestions,
    );
  }
}
