// =====================================================================
// Truth Meter tests (Novelty feature 2): rows of `wifi_tests` and
// `noise_tests`. Both are measured by a phone standing at the PG.
// =====================================================================
import '../core/utils/format.dart';

/// A Wi-Fi speed measurement (download speed in Mbps).
class WifiTest {
  final String id;
  final String userId;
  final String userRole;
  final double mbps; // final result (median of runs)
  final List<double> runs; // each individual run
  final double distanceM;
  final DateTime createdAt;

  const WifiTest({
    required this.id,
    required this.userId,
    required this.userRole,
    required this.mbps,
    required this.runs,
    required this.distanceM,
    required this.createdAt,
  });

  factory WifiTest.fromMap(Map<String, dynamic> m) => WifiTest(
        id: m['id'] as String,
        userId: m['user_id'] as String,
        userRole: (m['user_role'] as String?) ?? 'student',
        mbps: (m['mbps'] as num).toDouble(),
        runs: ((m['runs'] as List?) ?? const []).map((e) => (e as num).toDouble()).toList(),
        distanceM: toDouble(m['distance_m']) ?? 0,
        createdAt: parseTs(m['created_at']),
      );
}

/// A noise measurement (average and peak decibels over ~15 seconds).
class NoiseTest {
  final String id;
  final String userId;
  final String userRole;
  final double avgDb;
  final double peakDb;
  final int hourOfDay; // 0–23, Indian time, set by the server
  final double distanceM;
  final DateTime createdAt;

  const NoiseTest({
    required this.id,
    required this.userId,
    required this.userRole,
    required this.avgDb,
    required this.peakDb,
    required this.hourOfDay,
    required this.distanceM,
    required this.createdAt,
  });

  factory NoiseTest.fromMap(Map<String, dynamic> m) => NoiseTest(
        id: m['id'] as String,
        userId: m['user_id'] as String,
        userRole: (m['user_role'] as String?) ?? 'student',
        avgDb: (m['avg_db'] as num).toDouble(),
        peakDb: (m['peak_db'] as num).toDouble(),
        hourOfDay: (m['hour_of_day'] as num?)?.toInt() ?? 12,
        distanceM: toDouble(m['distance_m']) ?? 0,
        createdAt: parseTs(m['created_at']),
      );

  /// 9 PM – 6 AM counts as a night test (what matters for sleep / study).
  bool get isNight => hourOfDay >= 21 || hourOfDay < 6;
}
