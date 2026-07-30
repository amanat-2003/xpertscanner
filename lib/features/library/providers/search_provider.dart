import 'dart:async';
import 'package:flutter/material.dart';
import '../models/scan_model.dart';
import '../repository/library_repository.dart';

class SearchProvider extends ChangeNotifier {
  final LibraryRepository _repo;
  Timer? _debounceTimer;

  SearchProvider(this._repo);

  // State
  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  List<ScanModel> _searchResults = [];
  List<ScanModel> get searchResults => _searchResults;

  Map<String, String> _matchSnippets = {};
  String? getSnippetFor(String scanId) => _matchSnippets[scanId];

  Map<String, int> _matchPageNumbers = {};
  int? getPageNumberFor(String scanId) => _matchPageNumbers[scanId];

  // Filters
  DateTime? _startDate;
  DateTime? get startDate => _startDate;

  DateTime? _endDate;
  DateTime? get endDate => _endDate;

  List<String> _selectedFolderIds = [];
  List<String> get selectedFolderIds => _selectedFolderIds;

  int? _minPages;
  int? get minPages => _minPages;

  int? _maxPages;
  int? get maxPages => _maxPages;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void reset() {
    _searchQuery = '';
    _isLoading = false;
    _error = null;
    _searchResults = [];
    _matchSnippets = {};
    _matchPageNumbers = {};
    _startDate = null;
    _endDate = null;
    _selectedFolderIds.clear();
    _minPages = null;
    _maxPages = null;
    _debounceTimer?.cancel();
    notifyListeners();
  }

  void performSearch(String query) {
    _searchQuery = query;
    notifyListeners();
    _triggerSearch(instant: false);
  }

  void _triggerSearch({bool instant = false}) {
    _debounceTimer?.cancel();
    
    // Don't search if query is empty and no filters are applied
    if (_searchQuery.isEmpty && _startDate == null && _endDate == null && _selectedFolderIds.isEmpty && _minPages == null && _maxPages == null) {
      _searchResults = [];
      _matchSnippets = {};
      _matchPageNumbers = {};
      _isLoading = false;
      _error = null;
      notifyListeners();
      return;
    }

    if (instant) {
      _executeSearch();
    } else {
      _debounceTimer = Timer(const Duration(milliseconds: 300), () {
        _executeSearch();
      });
    }
  }

  Future<void> _executeSearch() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // If multiple folders selected, we might need multiple calls or backend needs to support IN. 
      // For now, if there's just one, we use it. If multiple, we might fetch and filter locally or we update RPC.
      // We will update RPC later if needed, but for now we'll just use the first folder if provided.
      String? folderId = _selectedFolderIds.isNotEmpty ? _selectedFolderIds.first : null;

      final results = await _repo.searchScans(
        query: _searchQuery,
        folderId: folderId,
        minPages: _minPages,
        maxPages: _maxPages,
        startDate: _startDate,
        endDate: _endDate,
      );

      _searchResults = results.map((e) => e.scan).toList();
      
      _matchSnippets.clear();
      _matchPageNumbers.clear();
      for (final result in results) {
        if (result.matchSnippet != null) {
          _matchSnippets[result.scan.id] = result.matchSnippet!;
        }
        if (result.matchPageNumber != null) {
          _matchPageNumbers[result.scan.id] = result.matchPageNumber!;
        }
      }
    } catch (e) {
      _error = e.toString();
      _searchResults = [];
      _matchSnippets = {};
      _matchPageNumbers = {};
    }

    _isLoading = false;
    notifyListeners();
  }

  // --- Filter Modifiers ---

  void setDateFilter(DateTime? start, DateTime? end) {
    _startDate = start;
    _endDate = end;
    _triggerSearch(instant: true); // Immediate execution on filter change
  }

  void toggleFolderFilter(String folderId) {
    if (_selectedFolderIds.contains(folderId)) {
      _selectedFolderIds.remove(folderId);
    } else {
      // Currently only supporting one folder at a time for simplicity with backend RPC
      _selectedFolderIds = [folderId]; 
    }
    _triggerSearch(instant: true);
  }

  void setPageCountFilter(int? min, int? max) {
    _minPages = min;
    _maxPages = max;
    _triggerSearch(instant: true);
  }

  void clearFilters() {
    _startDate = null;
    _endDate = null;
    _selectedFolderIds.clear();
    _minPages = null;
    _maxPages = null;
    _triggerSearch(instant: true);
  }

  // --- Thread Operations from ScanActions ---

  void updateScanInMemory(ScanModel scan) {
    final index = _searchResults.indexWhere((s) => s.id == scan.id);
    if (index != -1) {
      _searchResults[index] = scan;
      notifyListeners();
    }
  }

  void removeScan(String scanId) {
    final index = _searchResults.indexWhere((s) => s.id == scanId);
    if (index != -1) {
      _searchResults.removeAt(index);
      _matchSnippets.remove(scanId);
      _matchPageNumbers.remove(scanId);
      notifyListeners();
    }
  }
}
