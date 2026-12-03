// =====================================================================
// Search providers. Filtering happens on the phone over the LIVE list of
// PGs, so results update instantly when filters change or a new PG is
// listed. The pure logic lives in search_logic.dart.
// =====================================================================
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'search_logic.dart';

export 'search_logic.dart';

/// Current filters (StateProvider = simple value the UI can change).
final searchFiltersProvider = StateProvider<SearchFilters>((ref) => const SearchFilters());

/// Filtered + sorted results for the Search tab (recomputes automatically).
final searchResultsProvider = Provider<AsyncValue<List<PgResult>>>((ref) {
  final pgs = ref.watch(activePgsProvider);
  final filters = ref.watch(searchFiltersProvider);
  final user = ref.watch(profileProvider).value;
  return pgs.whenData((list) => applyFilters(list, filters, user));
});
