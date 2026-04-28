import 'package:flutter/foundation.dart';

import '../../../core/error/global_error_handler.dart';
import '../data/feature_model.dart';
import '../data/feature_repository.dart';
import '../utils/onboarding_storage.dart';

class OnboardingProvider extends ChangeNotifier {
  OnboardingProvider({required FeatureRepository repository})
      : _repository = repository;

  final FeatureRepository _repository;

  bool _hasSeen = false;
  bool _initialised = false;
  bool _loading = false;
  List<FeatureItem> _features = const [];
  Object? _error;

  bool get hasSeenOnboarding => _hasSeen;
  bool get initialised => _initialised;
  bool get loading => _loading;
  List<FeatureItem> get features => _features;
  Object? get error => _error;

  /// Called once at startup before the auth-guard reads `hasSeenOnboarding`.
  Future<void> init() async {
    _hasSeen = await OnboardingStorage.hasSeen();
    _initialised = true;
    notifyListeners();
  }

  Future<void> loadFeatures() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _features = await _repository.fetchAll();
    } catch (e, st) {
      _error = e;
      GlobalErrorHandler.report(e, st);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> markSeen() async {
    if (_hasSeen) return;
    await OnboardingStorage.markSeen();
    _hasSeen = true;
    notifyListeners();
  }
}
