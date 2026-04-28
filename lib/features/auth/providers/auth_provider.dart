import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../core/error/global_error_handler.dart';
import '../../../core/services/supabase_service.dart';
import '../data/app_user_model.dart';
import '../data/auth_repository.dart';

/// Auth state surface that the rest of the app subscribes to.
///
/// Exposes `signedIn` / `currentUser` synchronously (used by the auth-guard
/// router redirect) and refreshes the AppUser profile asynchronously after
/// any auth event.
class AuthProvider extends ChangeNotifier {
  AuthProvider({required AuthRepository repository, required SupabaseService supabase})
      : _repository = repository,
        _supabase = supabase {
    _subscription = _supabase.authStateChanges.listen(_onAuthEvent);
    // Hydrate immediately if we already have a session from disk.
    if (_supabase.currentUser != null) {
      unawaited(_loadProfile());
    }
  }

  final AuthRepository _repository;
  final SupabaseService _supabase;
  late final StreamSubscription<sb.AuthState> _subscription;

  AppUser? _profile;
  bool _initialised = false;
  bool _loading = false;

  AppUser? get profile => _profile;
  bool get signedIn => _supabase.currentUser != null;
  bool get loading => _loading;
  bool get initialised => _initialised;

  Future<void> signInWithEmail(String email, String password) =>
      _runAuth(() => _repository.signInWithEmail(email: email, password: password));

  Future<void> signUpWithEmail(String email, String password, {String? fullName}) =>
      _runAuth(() => _repository.signUpWithEmail(
            email: email,
            password: password,
            fullName: fullName,
          ));

  Future<void> sendPasswordReset(String email) async {
    _setLoading(true);
    try {
      await _repository.sendPasswordReset(email);
    } finally {
      _setLoading(false);
    }
  }

  Future<void> signInWithGoogle() => _runAuth(_repository.signInWithGoogle);

  Future<void> signInWithApple() => _runAuth(_repository.signInWithApple);

  Future<void> signOut() async {
    _setLoading(true);
    try {
      await _repository.signOut();
    } finally {
      _setLoading(false);
    }
  }

  Future<T?> _runAuth<T>(Future<T> Function() op) async {
    _setLoading(true);
    try {
      return await op();
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
      return null;
    } finally {
      _setLoading(false);
    }
  }

  void _onAuthEvent(sb.AuthState state) {
    // Whenever the session changes, re-hydrate the profile and notify.
    unawaited(_loadProfile());
  }

  Future<void> _loadProfile() async {
    try {
      _profile = await _repository.fetchCurrentProfile();
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
      _profile = null;
    } finally {
      _initialised = true;
      notifyListeners();
    }
  }

  void _setLoading(bool value) {
    if (_loading == value) return;
    _loading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
