import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/signature_model.dart';
import '../../../core/logger/app_logger.dart';

class SignatureProvider extends ChangeNotifier {
  final SupabaseClient _supabase;
  SignatureModel? _currentSignature;
  bool _isLoading = false;

  SignatureProvider(this._supabase);

  SignatureModel? get currentSignature => _currentSignature;
  bool get isLoading => _isLoading;

  /// Fetches the user's signature from Supabase.
  Future<void> fetchSignature() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      _currentSignature = null;
      notifyListeners();
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final response = await _supabase
          .from('signatures')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (response != null) {
        _currentSignature = SignatureModel.fromJson(response);
      } else {
        _currentSignature = null;
      }
    } catch (e) {
      logger.logRed('SignatureProvider: Error fetching signature: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Upserts the given [SignatureModel] to Supabase.
  Future<void> upsertSignature(SignatureModel signature) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    try {
      // Ensure the userId matches the currently logged in user
      final toSave = signature.copyWith(userId: user.id);
      
      final response = await _supabase
          .from('signatures')
          .upsert(
            toSave.toJson(),
            onConflict: 'user_id', // Overwrite if a signature for this user already exists
          )
          .select()
          .single();

      _currentSignature = SignatureModel.fromJson(response);
      notifyListeners();
    } catch (e) {
      logger.logRed('SignatureProvider: Error upserting signature: $e');
      rethrow;
    }
  }
}
