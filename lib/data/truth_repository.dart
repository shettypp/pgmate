// =====================================================================
// TruthRepository – Wi-Fi and noise tests (Novelty feature 2).
// The phone only sends raw readings + GPS. The database:
//   • checks the user is allowed (owner, or student with accepted visit)
//   • checks the reading was taken within 100 m of the PG
//   • recalculates the PG's average (latest 20 tests)
// =====================================================================
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/truth_test.dart';

class TruthRepository {
  final SupabaseClient _db;
  TruthRepository(this._db);

  Stream<List<WifiTest>> streamWifi(String pgId) => _db
      .from('wifi_tests')
      .stream(primaryKey: ['id'])
      .eq('pg_id', pgId)
      .order('created_at')
      .map((rows) => rows.map(WifiTest.fromMap).toList());

  Stream<List<NoiseTest>> streamNoise(String pgId) => _db
      .from('noise_tests')
      .stream(primaryKey: ['id'])
      .eq('pg_id', pgId)
      .order('created_at')
      .map((rows) => rows.map(NoiseTest.fromMap).toList());

  Future<void> addWifiTest({
    required String pgId,
    required double mbps,
    required List<double> runs,
    required double lat,
    required double lng,
    required double accuracyM,
  }) async {
    await _db.from('wifi_tests').insert({
      'pg_id': pgId,
      'mbps': double.parse(mbps.toStringAsFixed(1)),
      'runs': runs.map((r) => double.parse(r.toStringAsFixed(1))).toList(),
      'lat': lat,
      'lng': lng,
      'accuracy_m': accuracyM,
    });
  }

  Future<void> addNoiseTest({
    required String pgId,
    required double avgDb,
    required double peakDb,
    required double lat,
    required double lng,
    required double accuracyM,
  }) async {
    await _db.from('noise_tests').insert({
      'pg_id': pgId,
      'avg_db': double.parse(avgDb.toStringAsFixed(1)),
      'peak_db': double.parse(peakDb.toStringAsFixed(1)),
      'lat': lat,
      'lng': lng,
      'accuracy_m': accuracyM,
    });
  }
}
