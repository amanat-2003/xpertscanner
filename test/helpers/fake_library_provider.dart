import 'package:xpertscanner/features/library/models/scan_model.dart';
import 'package:xpertscanner/features/library/providers/library_provider.dart';
import 'package:xpertscanner/features/library/repository/scan_repository.dart';

/// A [LibraryProvider] for widget tests. Bypasses Supabase by injecting a
/// no-op [ScanRepository], lets tests seed [scans] directly, and records
/// every call to [updateScan] for assertion.
///
/// Implements [ScanRepository] by name only — Dart's library-private
/// `_client` field on the real repo is not part of its public interface,
/// so `implements ScanRepository` outside that library does not require us
/// to provide it.
class FakeLibraryProvider extends LibraryProvider {
  FakeLibraryProvider() : super(_FakeScanRepository());

  final List<ScanModel> _seedScans = [];
  final List<ScanModel> updateScanCalls = [];

  @override
  List<ScanModel> get scans => List.unmodifiable(_seedScans);

  /// Populate the in-memory scan list used by [scans]. Notifies listeners.
  void seed(List<ScanModel> scans) {
    _seedScans
      ..clear()
      ..addAll(scans);
    notifyListeners();
  }

  @override
  Future<void> updateScan(ScanModel scan) async {
    updateScanCalls.add(scan);
    final i = _seedScans.indexWhere((s) => s.id == scan.id);
    if (i != -1) _seedScans[i] = scan;
    notifyListeners();
  }
}

class _FakeScanRepository implements ScanRepository {
  @override
  Future<List<ScanModel>> fetchScans() async => [];

  @override
  Future<ScanModel> insertScan(Map<String, dynamic> metadata) =>
      throw UnimplementedError();

  @override
  Future<void> renameScan(String scanId, String newName) async {}

  @override
  Future<void> moveScan(String scanId, String? newFolderId) async {}

  @override
  Future<void> deleteScan(ScanModel scan) async {}

  @override
  Future<void> updateScan(ScanModel scan) async {}
}
