/// Mirrors public.scans.
class Scan {
  const Scan({
    required this.scanId,
    required this.userId,
    required this.scanName,
    required this.scanPath,
    required this.noOfPages,
    required this.pageNamesInOrder,
    required this.scanSavedTime,
    required this.scanLastUpdateTime,
    this.folderId,
  });

  final String scanId;
  final String userId;
  final String? folderId;
  final String scanName;

  /// Relative path inside applicationDocumentsDirectory (per plan D2),
  /// e.g. `file_system/Work/{scan_id}`.
  final String scanPath;

  final int noOfPages;
  final List<String> pageNamesInOrder;
  final DateTime scanSavedTime;
  final DateTime scanLastUpdateTime;

  factory Scan.fromJson(Map<String, dynamic> json) {
    return Scan(
      scanId: json['scan_id'] as String,
      userId: json['user_id'] as String,
      folderId: json['folder_id'] as String?,
      scanName: json['scan_name'] as String,
      scanPath: json['scan_path'] as String,
      noOfPages: (json['no_of_pages'] as int?) ?? 0,
      pageNamesInOrder: (json['page_names_in_order'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      scanSavedTime: DateTime.parse(json['scan_saved_time'] as String),
      scanLastUpdateTime:
          DateTime.parse(json['scan_last_updatetime'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'scan_id': scanId,
        'user_id': userId,
        'folder_id': folderId,
        'scan_name': scanName,
        'scan_path': scanPath,
        'no_of_pages': noOfPages,
        'page_names_in_order': pageNamesInOrder,
      };

  Scan copyWith({
    String? scanName,
    String? scanPath,
    String? folderId,
    int? noOfPages,
    List<String>? pageNamesInOrder,
    DateTime? scanLastUpdateTime,
  }) {
    return Scan(
      scanId: scanId,
      userId: userId,
      folderId: folderId ?? this.folderId,
      scanName: scanName ?? this.scanName,
      scanPath: scanPath ?? this.scanPath,
      noOfPages: noOfPages ?? this.noOfPages,
      pageNamesInOrder: pageNamesInOrder ?? this.pageNamesInOrder,
      scanSavedTime: scanSavedTime,
      scanLastUpdateTime: scanLastUpdateTime ?? this.scanLastUpdateTime,
    );
  }
}
