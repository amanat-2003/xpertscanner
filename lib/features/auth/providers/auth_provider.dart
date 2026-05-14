import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:xpertscanner/core/logger/app_logger.dart';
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
      if (!_isLoading) {
        await _loadUserProfile();
      }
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
      await _loadUserProfile();
    });
  }

  Future<bool> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    return _guardedAction(() async {
      await _repo.signUpWithEmail(email: email, password: password);
      await _loadUserProfile();
    });
  }

  Future<bool> signInWithGoogle() async {
    return _guardedAction(() async {
      await _repo.signInWithGoogle();
      await _loadUserProfile();
    });
  }

  Future<bool> signInWithApple() async {
    return _guardedAction(() async {
      await _repo.signInWithApple();
      await _loadUserProfile();
    });
  }

  Future<void> signOut() async {
    await _repo.signOut();
    _isAuthenticated = false;
    _user = null;
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Update the user's display name and refresh the local profile.
  Future<void> updateUsername(String newUsername) async {
    await _repo.updateUsername(newUsername);
    if (_user != null) {
      _user = _user!.copyWith(username: newUsername);
      notifyListeners();
    }
  }

  /// Delete the user's account (server-side) + sign out locally.
  Future<void> deleteAccount() async {
    await _repo.deleteAccount();
    _isAuthenticated = false;
    _user = null;
    notifyListeners();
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
    } on AuthException catch (e) {
      _isLoading = false;
      if (e.code == 'over_email_send_rate_limit') {
        _errorMessage = 'Too many requests. Please try again later.';
      } else {
        _errorMessage = e.message;
      }
      logger.logRed("{_guardedAction} - ${e.toString()}");
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'An unexpected error occurred. Please try again.';
      logger.logRed("{_guardedAction} - ${e.toString()}");
      notifyListeners();
      return false;
    }
  }
}
