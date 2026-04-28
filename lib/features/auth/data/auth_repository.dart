import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../core/config/env.dart';
import '../../../core/constants/supabase_tables.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/error/failure_mapper.dart';
import '../../../core/services/supabase_service.dart';
import 'app_user_model.dart';

/// All authentication + profile operations live here. Providers depend on
/// this class only — Supabase types never leak into the view layer.
class AuthRepository {
  AuthRepository(this._supabase);

  final SupabaseService _supabase;

  Future<sb.AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    String? fullName,
  }) async {
    try {
      return await _supabase.auth.signUp(
        email: email,
        password: password,
        data: fullName != null ? {'full_name': fullName} : null,
      );
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<sb.AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _supabase.auth.resetPasswordForEmail(email);
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  /// Native Google sign-in. On iOS it uses the iOS client ID; on Android
  /// the system uses the SHA fingerprint registered in Firebase + the Web
  /// client ID for the server-side token swap.
  Future<sb.AuthResponse> signInWithGoogle() async {
    try {
      final googleSignIn = GoogleSignIn(
        clientId: Platform.isIOS && Env.googleIosClientId.isNotEmpty
            ? Env.googleIosClientId
            : null,
        serverClientId:
            Env.googleWebClientId.isNotEmpty ? Env.googleWebClientId : null,
      );
      final account = await googleSignIn.signIn();
      if (account == null) {
        throw const AuthException('Google sign-in cancelled.');
      }
      final googleAuth = await account.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;
      if (idToken == null) {
        throw const AuthException('Google did not return an ID token.');
      }
      return await _supabase.auth.signInWithIdToken(
        provider: sb.OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  /// Native Apple sign-in. The nonce flow follows Supabase's recommendation:
  /// hash the raw nonce, send hashed to Apple, then send raw to Supabase.
  Future<sb.AuthResponse> signInWithApple() async {
    try {
      final rawNonce = _generateNonce();
      final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
        webAuthenticationOptions: Env.appleServiceId.isNotEmpty
            ? WebAuthenticationOptions(
                clientId: Env.appleServiceId,
                redirectUri: Uri.parse(Env.appleRedirectUri),
              )
            : null,
      );
      final idToken = credential.identityToken;
      if (idToken == null) {
        throw const AuthException('Apple did not return an identity token.');
      }
      final response = await _supabase.auth.signInWithIdToken(
        provider: sb.OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );
      // Apple only returns full name on first sign-in — capture it.
      final user = response.user;
      if (user != null && credential.givenName != null) {
        final composed = [credential.givenName, credential.familyName]
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .join(' ');
        if (composed.isNotEmpty) {
          await _ensureProfile(user.id,
              email: user.email, fullName: composed);
        }
      }
      return response;
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<void> signOut() async {
    try {
      await _supabase.auth.signOut();
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  /// Reads (and lazily creates) the public.users row mirroring the auth user.
  Future<AppUser?> fetchCurrentProfile() async {
    final user = _supabase.currentUser;
    if (user == null) return null;
    try {
      final row = await _supabase.client
          .from(SupabaseTables.users)
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (row != null) return AppUser.fromJson(row);

      // Trigger may not have run (e.g., legacy account) → upsert ourselves.
      return _ensureProfile(user.id, email: user.email);
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<AppUser> _ensureProfile(
    String userId, {
    String? email,
    String? fullName,
    String? avatarUrl,
  }) async {
    final payload = AppUser(
      userId: userId,
      email: email,
      fullName: fullName,
      avatarUrl: avatarUrl,
    ).toJson();
    final row = await _supabase.client
        .from(SupabaseTables.users)
        .upsert(payload, onConflict: 'user_id')
        .select()
        .single();
    return AppUser.fromJson(row);
  }

  String _generateNonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => chars[random.nextInt(chars.length)])
        .join();
  }
}
