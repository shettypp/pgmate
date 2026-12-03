// =====================================================================
// FavouritesRepository – PGs a student saved (synced to the cloud so they
// appear on any phone the student logs into).
// =====================================================================
import 'package:supabase_flutter/supabase_flutter.dart';

class FavouritesRepository {
  final SupabaseClient _db;
  FavouritesRepository(this._db);

  /// Live set of saved PG ids.
  Stream<Set<String>> streamIds(String userId) => _db
      .from('favourites')
      .stream(primaryKey: ['user_id', 'pg_id'])
      .eq('user_id', userId)
      .map((rows) => rows.map((r) => r['pg_id'] as String).toSet());

  Future<void> add(String pgId) async {
    await _db.from('favourites').insert({'pg_id': pgId});
  }

  Future<void> remove(String pgId) async {
    final uid = _db.auth.currentUser!.id;
    await _db.from('favourites').delete().eq('user_id', uid).eq('pg_id', pgId);
  }
}
