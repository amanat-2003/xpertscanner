import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../models/user_model.dart';

/// Handles all authentication and user-profile database operations.
class AuthRepository {
  final SupabaseClient _client;

  AuthRepository(this._client);

  // ── Getters ──

  Session? get currentSession => _client.auth.currentSession;
  User? get currentAuthUser => _client.auth.currentUser;

  /// Stream of auth state changes (sign-in, sign-out, token refresh).
  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  // ── Email / Password ──

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
    );
    if (response.user != null) {
      await _upsertUserProfile(response.user!, 'email');
    }
    return response;
  }

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    if (response.user != null) {
      await _upsertUserProfile(response.user!, 'email');
    }
    return response;
  }

  // ── Google Sign-In ──

  Future<AuthResponse> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn(
      serverClientId: AppConfig.googleWebClientId,
    );

    // Clear any previously cached account to force the account picker dialog
    await googleSignIn.signOut();

    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) {
      throw AuthApiException('Google sign-in was cancelled.');
    }

    final googleAuth = await googleUser.authentication;
    final idToken = googleAuth.idToken;
    final accessToken = googleAuth.accessToken;

    if (idToken == null) {
      throw AuthApiException('Missing Google ID token.');
    }

    final response = await _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );

    if (response.user != null) {
      await _upsertUserProfile(response.user!, 'google');
    }
    return response;
  }

  // ── Apple Sign-In ──

  Future<AuthResponse> signInWithApple() async {
    // Generate a cryptographic nonce for security.
    final rawNonce = _generateNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: hashedNonce,
    );

    final idToken = credential.identityToken;
    if (idToken == null) {
      throw AuthApiException('Missing Apple ID token.');
    }

    final response = await _client.auth.signInWithIdToken(
      provider: OAuthProvider.apple,
      idToken: idToken,
      nonce: rawNonce,
    );

    if (response.user != null) {
      await _upsertUserProfile(response.user!, 'apple');
    }
    return response;
  }

  // ── Sign Out ──

  Future<void> signOut() async {
    // Clear Google cached account so the next sign-in prompts for an account
    final googleSignIn = GoogleSignIn(
      serverClientId: AppConfig.googleWebClientId,
    );
    await googleSignIn.signOut();

    await _client.auth.signOut();
  }

  // ── User Profile ──

  /// Fetch the user profile row from public.users.
  Future<UserModel?> fetchUserProfile() async {
    final authUser = currentAuthUser;
    if (authUser == null) return null;

    final data = await _client
        .from(AppConstants.usersTable)
        .select()
        .eq('user_id', authUser.id)
        .maybeSingle();

    if (data == null) return null;
    return UserModel.fromJson(data);
  }

  /// Update the user's display name in public.users.
  Future<void> updateUsername(String newUsername) async {
    final authUser = currentAuthUser;
    if (authUser == null) return;

    await _client
        .from(AppConstants.usersTable)
        .update({
          'username': newUsername,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('user_id', authUser.id);
  }

  /// Delete the current user's account via the `delete-user` edge function.
  /// Requires the function to be deployed to Supabase with service-role key
  /// access (see supabase/functions/delete-user/index.ts).
  Future<void> deleteAccount() async {
    final response = await _client.functions.invoke('delete-user');
    if (response.status >= 400) {
      final body = response.data;
      throw Exception('Failed to delete account: $body');
    }
    // After server-side deletion, sign out locally to clear session.
    final googleSignIn = GoogleSignIn(
      serverClientId: AppConfig.googleWebClientId,
    );
    await googleSignIn.signOut();
    await _client.auth.signOut();
  }

  /// Upsert a row in public.users after sign-in/sign-up.
  Future<void> _upsertUserProfile(User authUser, String provider) async {
    await _client.from(AppConstants.usersTable).upsert({
      'user_id': authUser.id,
      'email': authUser.email ?? '',
      'username':
          authUser.userMetadata?['full_name'] as String? ??
          authUser.userMetadata?['name'] as String?,
      'avatar_url':
          authUser.userMetadata?['avatar_url'] as String? ??
          authUser.userMetadata?['picture'] as String?,
      'auth_provider': provider,
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'user_id');
  }

  /// Generate a random 32-char nonce string.
  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }
}
