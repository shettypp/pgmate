// =====================================================================
// Real reference data loaded from the database (`localities`, `colleges`).
// Seeded by supabase/schema.sql with real Bengaluru areas around RVU.
// =====================================================================

/// A Bengaluru locality with its typical PG rent band.
class Locality {
  final String name;
  final double lat;
  final double lng;
  final int rentMin; // ₹ per month, indicative market range
  final int rentMax;

  const Locality({
    required this.name,
    required this.lat,
    required this.lng,
    required this.rentMin,
    required this.rentMax,
  });

  factory Locality.fromMap(Map<String, dynamic> m) => Locality(
        name: m['name'] as String,
        lat: (m['lat'] as num).toDouble(),
        lng: (m['lng'] as num).toDouble(),
        rentMin: (m['rent_min'] as num).toInt(),
        rentMax: (m['rent_max'] as num).toInt(),
      );

  /// Compares a PG's rent with this area's normal range.
  /// Returns 'below', 'fair' or 'above' – shown as a chip on PG details.
  String rentVerdict(int rent) {
    if (rent < rentMin) return 'below';
    if (rent > rentMax) return 'above';
    return 'fair';
  }
}

/// A college a student can select (used to compute distance to PGs).
class College {
  final String name;
  final double lat;
  final double lng;

  const College({required this.name, required this.lat, required this.lng});

  factory College.fromMap(Map<String, dynamic> m) => College(
        name: m['name'] as String,
        lat: (m['lat'] as num).toDouble(),
        lng: (m['lng'] as num).toDouble(),
      );
}
