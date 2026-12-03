// =====================================================================
// PgRepository – PG listings (`pgs` table).
// `.stream()` = live query: Supabase Realtime pushes every insert/update,
// so when a student finishes a Wi-Fi test, every phone showing that PG
// updates instantly without refreshing.
// =====================================================================
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pg_listing.dart';

class PgRepository {
  final SupabaseClient _db;
  PgRepository(this._db);

  /// All active listings, newest first (used by Search and Map).
  Stream<List<PgListing>> streamActive() => _db
      .from('pgs')
      .stream(primaryKey: ['id'])
      .eq('is_active', true)
      .order('created_at')
      .map((rows) => rows.map(PgListing.fromMap).toList());

  /// One listing (null if deleted / hidden).
  Stream<PgListing?> streamPg(String id) => _db
      .from('pgs')
      .stream(primaryKey: ['id'])
      .eq('id', id)
      .map((rows) => rows.isEmpty ? null : PgListing.fromMap(rows.first));

  /// Listings of one owner (Owner dashboard) – includes hidden ones.
  Stream<List<PgListing>> streamOwnerPgs(String ownerId) => _db
      .from('pgs')
      .stream(primaryKey: ['id'])
      .eq('owner_id', ownerId)
      .order('created_at')
      .map((rows) => rows.map(PgListing.fromMap).toList());

  /// Creates a listing and returns its new id.
  /// `owner_id` is filled in by the database (default auth.uid()).
  Future<String> create(Map<String, dynamic> values) async {
    final row = await _db.from('pgs').insert(values).select('id').single();
    return row['id'] as String;
  }

  Future<void> update(String id, Map<String, dynamic> values) async {
    await _db.from('pgs').update(values).eq('id', id);
  }

  /// Hide / show a listing without deleting its history.
  Future<void> setActive(String id, bool active) => update(id, {'is_active': active});

  /// Permanently deletes a listing (photos, tests, requests are cascaded).
  Future<void> delete(String id) async {
    await _db.from('pgs').delete().eq('id', id);
  }
}
