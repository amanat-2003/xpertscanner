import 'package:xpertscanner/features/library/models/scan_model.dart';

/// Build a [ScanModel] with sensible defaults for tests.
ScanModel makeScan({
  String id = 'scan-1',
  String scanName = 'My Scan',
  String? pdfFilename,
  List<String> pageNamesInOrder = const ['page1.jpeg', 'page2.jpeg'],
}) {
  final now = DateTime.utc(2026, 1, 1);
  return ScanModel(
    id: id,
    scanName: scanName,
    userId: 'user-1',
    folderId: null,
    noOfPages: pageNamesInOrder.length,
    pageNamesInOrder: pageNamesInOrder,
    pdfFilename: pdfFilename,
    createdAt: now,
    updatedAt: now,
  );
}
