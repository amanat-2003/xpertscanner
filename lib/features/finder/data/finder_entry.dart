import '../../library/data/scan_model.dart';
import 'folder_model.dart';

/// Sealed-style hierarchy for items shown in the Finder. A folder shows the
/// number of scans it contains; a scan shows its label + page count.
sealed class FinderEntry {
  const FinderEntry();
  String get sortKey;
  DateTime get sortTimestamp;
}

class FolderFinderEntry extends FinderEntry {
  const FolderFinderEntry({required this.folder, required this.scanCount});
  final Folder folder;
  final int scanCount;
  @override
  String get sortKey => folder.displayName.toLowerCase();
  @override
  DateTime get sortTimestamp => folder.createdAt;
}

class ScanFinderEntry extends FinderEntry {
  const ScanFinderEntry({required this.scan});
  final Scan scan;
  @override
  String get sortKey => scan.scanName.toLowerCase();
  @override
  DateTime get sortTimestamp => scan.scanLastUpdateTime;
}
