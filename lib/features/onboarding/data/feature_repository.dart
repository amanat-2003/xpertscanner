import '../../../core/constants/supabase_tables.dart';
import '../../../core/error/failure_mapper.dart';
import '../../../core/services/supabase_service.dart';
import 'feature_model.dart';

class FeatureRepository {
  FeatureRepository(this._supabase);
  final SupabaseService _supabase;

  Future<List<FeatureItem>> fetchAll() async {
    try {
      final rows = await _supabase.client
          .from(SupabaseTables.features)
          .select()
          .order('sort_order', ascending: true)
          .order('id', ascending: true);
      return rows
          .map<FeatureItem>((r) => FeatureItem.fromJson(r))
          .toList();
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }
}
