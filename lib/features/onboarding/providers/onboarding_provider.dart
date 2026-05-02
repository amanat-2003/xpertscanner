import 'package:flutter/material.dart';
import '../models/feature_item_model.dart';
import '../repository/onboarding_repository.dart';

/// Holds onboarding state: feature list + current page index.
class OnboardingProvider extends ChangeNotifier {
  final OnboardingRepository _repo;

  OnboardingProvider(this._repo);

  List<FeatureItemModel> _features = [];
  List<FeatureItemModel> get features => _features;

  /// Only features that are NOT yet-to-be-implemented (show working ones).
  List<FeatureItemModel> get availableFeatures =>
      _features.where((f) => !f.isYetToBeImplemented).toList();

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  int _currentPage = 0;
  int get currentPage => _currentPage;

  void setCurrentPage(int page) {
    _currentPage = page;
    notifyListeners();
  }

  /// Fetch feature list from Supabase.
  Future<void> loadFeatures() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _features = await _repo.fetchFeatures();
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }
}
