import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';

/// Reads remote feature-flag values from [AppConstants.appConfigTable].
///
/// The table is public-read with RLS; this class never writes.
class AppConfigRepository {
  final SupabaseClient _client;

  AppConfigRepository(this._client);

  /// Returns the current value of the `paywall_enabled` flag.
  ///
  /// Defaults to false on any error — safe default is free access for all.
  Future<bool> fetchPaywallEnabled() async {
    try {
      final row = await _client
          .from(AppConstants.appConfigTable)
          .select('value')
          .eq('key', 'paywall_enabled')
          .single();
      return row['value'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }
}
