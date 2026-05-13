import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/scan_model.dart';
import '../repository/scan_repository.dart';

/// Manages the list of user scans for the Library tab.
class LibraryProvider extends ChangeNotifier {
  final ScanRepository _repo;

  LibraryProvider(this._repo);

  List<ScanModel> _scans = [];
  List<ScanModel> get scans => _scans;

  /// The most recently saved/updated scan.
  ScanModel? get featuredScan => _scans.isNotEmpty ? _scans.first : null;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  /// Load all scans from Supabase.
  Future<void> loadScans() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _scans = await _repo.fetchScans();
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Check if a scan with the given name already exists.
  bool scanNameExists(String name) {
    return _scans.any((s) => s.scanName.toLowerCase() == name.toLowerCase());
  }

  /// Insert a scan record and refresh the list.
  Future<void> insertScan(Map<String, dynamic> metadata) async {
    try {
      final scan = await _repo.insertScan(metadata);
      _scans.insert(0, scan);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  /// Rename a scan.
  Future<void> renameScan(String scanId, String newName) async {
    // Check for duplicate name.
    if (scanNameExists(newName)) throw Exception('Name already exists.');

    await _repo.renameScan(scanId, newName);

    final index = _scans.indexWhere((s) => s.id == scanId);
    if (index != -1) {
      _scans[index] = _scans[index].copyWith(scanName: newName);
      notifyListeners();
    }
  }

  /// Move a scan to a different folder.
  Future<void> moveScan(ScanModel scan, String? newFolder) async {
    await _repo.moveScan(scan, newFolder);
    await loadScans(); // Reload to get updated paths.
  }

  /// Delete a scan (files + Supabase row).
  Future<void> deleteScan(ScanModel scan) async {
    await _repo.deleteScan(scan);
    _scans.removeWhere((s) => s.id == scan.id);
    notifyListeners();
  }

  /// Update scan after editing.
  Future<void> updateScan(ScanModel scan) async {
    await _repo.updateScan(scan);
    final index = _scans.indexWhere((s) => s.id == scan.id);
    if (index != -1) {
      _scans[index] = scan;
      notifyListeners();
    }
  }

  /// Scans grouped by date label (newest-relative, then calendar).
  /// Pure computed property — no side effects.
  Map<String, List<ScanModel>> get groupedScans {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final result = <String, List<ScanModel>>{};

    for (final scan in _scans) {
      final day = DateTime(
        scan.createdAt.year,
        scan.createdAt.month,
        scan.createdAt.day,
      );
      final diffDays = today.difference(day).inDays;

      final String label;
      if (day == today) {
        label = 'Today';
      } else if (day == yesterday) {
        label = 'Yesterday';
      } else if (diffDays >= 2 && diffDays <= 6) {
        label = DateFormat('EEEE').format(scan.createdAt);
      } else if (diffDays >= 7 && diffDays <= 13) {
        label = 'Last week';
      } else if (scan.createdAt.year == today.year) {
        label = DateFormat('MMMM d').format(scan.createdAt);
      } else {
        label = DateFormat('MMMM d, y').format(scan.createdAt);
      }
      result.putIfAbsent(label, () => []).add(scan);
    }

    return result;
  }
}
