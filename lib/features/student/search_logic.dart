// =====================================================================
// Search logic – pure Dart (no Flutter / Supabase), so it can be unit
// tested easily (see test/unit_test.dart).
//   SearchFilters : the filter values chosen by the student
//   applyFilters  : filters + sorts the list of PGs
// =====================================================================
import '../../core/utils/geo.dart';
import '../../models/app_user.dart';
import '../../models/pg_listing.dart';

enum SortBy { distance, rentLow, trust, newest }

/// Immutable filter values. `copyWith` creates a changed copy.
class SearchFilters {
  final String query;
  final int? maxRent;
  final int? sharing; // null = any
  final bool suitableOnly; // only PGs matching the student's gender
  final bool foodOnly;
  final bool verifiedOnly; // at least one trust signal
  final SortBy sort;

  const SearchFilters({
    this.query = '',
    this.maxRent,
    this.sharing,
    this.suitableOnly = true,
    this.foodOnly = false,
    this.verifiedOnly = false,
    this.sort = SortBy.distance,
  });

  SearchFilters copyWith({
    String? query,
    int? Function()? maxRent, // functions allow setting the value back to null
    int? Function()? sharing,
    bool? suitableOnly,
    bool? foodOnly,
    bool? verifiedOnly,
    SortBy? sort,
  }) =>
      SearchFilters(
        query: query ?? this.query,
        maxRent: maxRent != null ? maxRent() : this.maxRent,
        sharing: sharing != null ? sharing() : this.sharing,
        suitableOnly: suitableOnly ?? this.suitableOnly,
        foodOnly: foodOnly ?? this.foodOnly,
        verifiedOnly: verifiedOnly ?? this.verifiedOnly,
        sort: sort ?? this.sort,
      );

  /// Number of active filters (shown on the filter button).
  int get activeCount =>
      (maxRent != null ? 1 : 0) + (sharing != null ? 1 : 0) + (foodOnly ? 1 : 0) + (verifiedOnly ? 1 : 0);
}

/// A PG plus its distance from the student's college (null if unknown).
class PgResult {
  final PgListing pg;
  final double? distanceM;
  const PgResult(this.pg, this.distanceM);
}

/// Distance from the student's college to a PG.
double? distanceFromCollege(AppUser? user, PgListing pg) =>
    (user != null && user.hasCollegeLocation)
        ? distanceMeters(user.collegeLat!, user.collegeLng!, pg.lat, pg.lng)
        : null;

/// Applies [f] to [all] for [user]. Pure function → easy to unit test.
List<PgResult> applyFilters(List<PgListing> all, SearchFilters f, AppUser? user) {
  final q = f.query.trim().toLowerCase();
  final results = <PgResult>[];
  for (final pg in all) {
    if (q.isNotEmpty &&
        !pg.name.toLowerCase().contains(q) &&
        !pg.address.toLowerCase().contains(q) &&
        !(pg.locality ?? '').toLowerCase().contains(q)) {
      continue;
    }
    if (f.maxRent != null && pg.rent > f.maxRent!) continue;
    if (f.sharing != null && pg.sharing != f.sharing) continue;
    if (f.foodOnly && !pg.foodIncluded) continue;
    if (f.verifiedOnly && pg.verificationLevel == 0) continue;
    if (f.suitableOnly && user?.gender != null && user!.gender != 'other') {
      if (pg.gender != 'any' && pg.gender != user.gender) continue;
    }
    results.add(PgResult(pg, distanceFromCollege(user, pg)));
  }

  switch (f.sort) {
    case SortBy.distance:
      results.sort((a, b) => (a.distanceM ?? double.infinity).compareTo(b.distanceM ?? double.infinity));
    case SortBy.rentLow:
      results.sort((a, b) => a.pg.rent.compareTo(b.pg.rent));
    case SortBy.trust:
      results.sort((a, b) => b.pg.verificationLevel.compareTo(a.pg.verificationLevel));
    case SortBy.newest:
      results.sort((a, b) => b.pg.createdAt.compareTo(a.pg.createdAt));
  }
  return results;
}
