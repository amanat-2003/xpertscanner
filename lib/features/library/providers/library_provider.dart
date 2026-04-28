import 'package:flutter/foundation.dart';

import '../../../core/error/global_error_handler.dart';
import '../data/scan_model.dart';
import '../data/scan_repository.dart';

/// Provides the scan list shown in the Library tab. Offers refresh hooks
/// invoked after Edit Scan saves.
class LibraryProvider extends ChangeNotifier {
  LibraryProvider({required ScanRepository repository})
      : _repository = repository;

  final ScanRepository _repository;
  List<Scan> _scans = const [];
  bool _loading = false;
  bool _initialised = false;

  List<Scan> get scans => _scans;
  bool get loading => _loading;
  bool get initialised => _initialised;
  Scan? get featured => _scans.isEmpty ? null : _scans.first;

  Future<void> refresh() async {
    _loading = true;
    notifyListeners();
    try {
      _scans = await _repository.listForCurrentUser();
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
    } finally {
      _loading = false;
      _initialised = true;
      notifyListeners();
    }
  }

  /// Local-only mutation after CRUD ops to avoid a round-trip flicker.
  void replaceScan(Scan updated) {
    final idx = _scans.indexWhere((s) => s.scanId == updated.scanId);
    if (idx == -1) return;
    final next = List<Scan>.from(_scans);
    next[idx] = updated;
    _scans = _sortByRecency(next);
    notifyListeners();
  }

  void removeScan(String scanId) {
    _scans = _scans.where((s) => s.scanId != scanId).toList();
    notifyListeners();
  }

  void prependScan(Scan scan) {
    _scans = _sortByRecency([scan, ..._scans]);
    notifyListeners();
  }

  List<Scan> _sortByRecency(List<Scan> input) {
    final next = List<Scan>.from(input)
      ..sort((a, b) => b.scanLastUpdateTime.compareTo(a.scanLastUpdateTime));
    return next;
  }
}
