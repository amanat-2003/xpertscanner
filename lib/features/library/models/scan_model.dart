/// Represents a row in the scans Supabase table.
class ScanModel {
  final String id;
  final String scanName;
  final String scanPath;
  final String userId;
  final String? folderName;
  final int noOfPages;
  final List<String> pageNamesInOrder;
  final String? pdfFilename;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ScanModel({
    required this.id,
    required this.scanName,
    required this.scanPath,
    required this.userId,
    this.folderName,
    required this.noOfPages,
    required this.pageNamesInOrder,
    this.pdfFilename,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ScanModel.fromJson(Map<String, dynamic> json) {
    return ScanModel(
      id: json['id'] as String,
      scanName: json['scan_name'] as String,
      scanPath: json['scan_path'] as String,
      userId: json['user_id'] as String,
      folderName: json['folder_name'] as String?,
      noOfPages: json['no_of_pages'] as int,
      pageNamesInOrder: (json['page_names_in_order'] as List).cast<String>(),
      pdfFilename: json['pdf_filename'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'id': id,
      'scan_name': scanName,
      'scan_path': scanPath,
      'user_id': userId,
      'folder_name': folderName,
      'no_of_pages': noOfPages,
      'page_names_in_order': pageNamesInOrder,
      'pdf_filename': pdfFilename,
    };
  }

  ScanModel copyWith({
    String? scanName,
    String? scanPath,
    String? folderName,
    int? noOfPages,
    List<String>? pageNamesInOrder,
    String? pdfFilename,
  }) {
    return ScanModel(
      id: id,
      scanName: scanName ?? this.scanName,
      scanPath: scanPath ?? this.scanPath,
      userId: userId,
      folderName: folderName ?? this.folderName,
      noOfPages: noOfPages ?? this.noOfPages,
      pageNamesInOrder: pageNamesInOrder ?? this.pageNamesInOrder,
      pdfFilename: pdfFilename ?? this.pdfFilename,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}
