import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_constants.dart';
import '../models/feature_item_model.dart';

/// Fetches the app feature list from the Supabase app_features table.
class OnboardingRepository {
  final SupabaseClient _client;

  OnboardingRepository(this._client);

  Future<List<FeatureItemModel>> fetchFeatures() async {
    final data = await _client
        .from(AppConstants.appFeaturesTable)
        .select()
        .order('display_order', ascending: true);

    return data.map((json) => FeatureItemModel.fromJson(json)).toList();
  }
}
