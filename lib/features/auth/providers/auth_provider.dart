import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../repository/auth_repository.dart';

/// Manages authentication state and exposes it to the widget tree.
class AuthProvider extends ChangeNotifier {
  final AuthRepository _repo;

  AuthProvider(this._repo) {
    // Listen for auth state changes (sign-in, sign-out, token refresh).
    _repo.onAuthStateChange.listen(_onAuthStateChanged);
    // Check if already signed in on startup.
    _initializeAuth();
  }

  // ── State ──

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isAuthenticated = false;
  bool get isAuthenticated => _isAuthenticated;

  UserModel? _user;
  UserModel? get user => _user;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // ── Initialization ──

  Future<void> _initializeAuth() async {
    if (_repo.currentSession != null) {
      _isAuthenticated = true;
      await _loadUserProfile();
      notifyListeners();
    }
  }

  void _onAuthStateChanged(AuthState state) async {
    final event = state.event;
    if (event == AuthChangeEvent.signedIn ||
        event == AuthChangeEvent.tokenRefreshed) {
      _isAuthenticated = true;
      await _loadUserProfile();
    } else if (event == AuthChangeEvent.signedOut) {
      _isAuthenticated = false;
      _user = null;
    }
    notifyListeners();
  }

  Future<void> _loadUserProfile() async {
    _user = await _repo.fetchUserProfile();
  }

  // ── Actions ──

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _guardedAction(() async {
      await _repo.signInWithEmail(email: email, password: password);
    });
  }

  Future<bool> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    return _guardedAction(() async {
      await _repo.signUpWithEmail(email: email, password: password);
    });
  }

  Future<bool> signInWithGoogle() async {
    return _guardedAction(() => _repo.signInWithGoogle());
  }

  Future<bool> signInWithApple() async {
    return _guardedAction(() => _repo.signInWithApple());
  }

  Future<void> signOut() async {
    await _repo.signOut();
    _isAuthenticated = false;
    _user = null;
    notifyListeners();
  }

  /// Update username and refresh local profile.
  Future<bool> updateUsername(String username) async {
    return _guardedAction(() async {
      await _repo.updateUsername(username);
      await _loadUserProfile();
    });
  }

  /// Delete the user's account (server + auth) and clear local state.
  Future<bool> deleteAccount() async {
    final ok = await _guardedAction(() async {
      await _repo.deleteAccount();
    });
    if (ok) {
      _isAuthenticated = false;
      _user = null;
      notifyListeners();
    }
    return ok;
  }

  /// Clear the error message (e.g., after the UI has read it).
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // ── Private helpers ──

  /// Wraps an async action with loading state and error handling.
  /// Returns true on success, false on failure.
  Future<bool> _guardedAction(Future<void> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await action();
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }
}
