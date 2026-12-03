// =====================================================================
// Geographic helpers – pure Dart (no plugins) so they work in unit tests.
// =====================================================================
import 'dart:math' as math;

/// Haversine distance in metres between two latitude/longitude points.
/// Same formula as `public.distance_m()` in supabase/schema.sql, so the app
/// and the server always agree on "how far is the user from the PG".
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const earthRadius = 6371000.0; // metres
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadius * math.asin(math.sqrt(a));
}
