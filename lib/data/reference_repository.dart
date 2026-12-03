// =====================================================================
// ReferenceRepository – real Bengaluru localities and colleges
// (seeded by supabase/schema.sql). Loaded once and cached by providers.
// =====================================================================
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/reference_data.dart';

class ReferenceRepository {
  final SupabaseClient _db;
  ReferenceRepository(this._db);

  Future<List<Locality>> localities() async {
    final rows = await _db.from('localities').select().order('name');
    return rows.map(Locality.fromMap).toList();
  }

  Future<List<College>> colleges() async {
    final rows = await _db.from('colleges').select().order('name');
    return rows.map(College.fromMap).toList();
  }
}
