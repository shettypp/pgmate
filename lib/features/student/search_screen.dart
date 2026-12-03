// =====================================================================
// SearchScreen (Student tab 1) – live list of PGs with search + filters.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/utils/format.dart';
import '../../widgets/common.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/pg_card.dart';
import 'search_filters.dart';

class SearchScreen extends ConsumerWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(searchResultsProvider);
    final filters = ref.watch(searchFiltersProvider);
    final favourites = ref.watch(favouriteIdsProvider).value ?? const {};
    final user = ref.watch(profileProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Hi ${user?.firstName ?? ''} 👋'),
          if (user?.college != null)
            Text('PGs near ${user!.college}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
        ]),
        actions: const [NotificationBell()],
      ),
      body: Column(children: [
        // ---- search box + filter button
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search name or area (e.g. Kengeri)',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) =>
                    ref.read(searchFiltersProvider.notifier).update((f) => f.copyWith(query: v)),
              ),
            ),
            const SizedBox(width: 8),
            Badge(
              isLabelVisible: filters.activeCount > 0,
              label: Text('${filters.activeCount}'),
              child: IconButton.filledTonal(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => const _FilterSheet(),
                ),
                icon: const Icon(Icons.tune),
              ),
            ),
          ]),
        ),
        // ---- results
        Expanded(
          child: AsyncView(
            value: results,
            onRetry: () => ref.invalidate(activePgsProvider),
            data: (list) {
              if (list.isEmpty) {
                return EmptyView(
                  icon: Icons.search_off,
                  title: filters.activeCount > 0 || filters.query.isNotEmpty
                      ? 'No PGs match your filters'
                      : 'No PGs listed yet',
                  message: 'New listings appear here live as owners add them.',
                  actionLabel: filters.activeCount > 0 ? 'Clear filters' : null,
                  onAction: () => ref.read(searchFiltersProvider.notifier).state = const SearchFilters(),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(activePgsProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (c, i) {
                    if (i == 0) {
                      return Text('${list.length} PG${list.length == 1 ? '' : 's'} found',
                          style: Theme.of(context).textTheme.labelLarge);
                    }
                    final r = list[i - 1];
                    final isFav = favourites.contains(r.pg.id);
                    return PgCard(
                      pg: r.pg,
                      distanceM: r.distanceM,
                      isFavourite: isFav,
                      onTap: () => context.push('/pg/${r.pg.id}'),
                      onFavourite: () => runWithSnack(context, () async {
                        final repo = ref.read(favouritesRepoProvider);
                        isFav ? await repo.remove(r.pg.id) : await repo.add(r.pg.id);
                      }),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Bottom sheet with all filter controls.
class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(searchFiltersProvider);
    final notifier = ref.read(searchFiltersProvider.notifier);
    void set(SearchFilters Function(SearchFilters) change) => notifier.update(change);
    final budget = ref.watch(profileProvider).value?.budget;
    final theme = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Filters', style: theme.textTheme.titleLarge),
            const Spacer(),
            TextButton(onPressed: () => notifier.state = const SearchFilters(), child: const Text('Reset')),
          ]),
          const SizedBox(height: 8),
          Text('Max rent: ${f.maxRent == null ? 'Any' : Fmt.rupees(f.maxRent!)}', style: theme.textTheme.labelLarge),
          Slider(
            value: (f.maxRent ?? 30000).toDouble(),
            min: 4000,
            max: 30000,
            divisions: 26,
            onChanged: (v) => set((x) => x.copyWith(maxRent: () => v >= 30000 ? null : v.round())),
          ),
          if (budget != null)
            ActionChip(
              avatar: const Icon(Icons.account_balance_wallet_outlined, size: 18),
              label: Text('Use my budget (${Fmt.rupees(budget)})'),
              onPressed: () => set((x) => x.copyWith(maxRent: () => budget)),
            ),
          const SizedBox(height: 16),
          Text('Room sharing', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final s in [null, 1, 2, 3])
              ChoiceChip(
                label: Text(s == null ? 'Any' : Fmt.sharing(s)),
                selected: f.sharing == s,
                onSelected: (_) => set((x) => x.copyWith(sharing: () => s)),
              ),
          ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Only PGs suitable for my gender'),
            value: f.suitableOnly,
            onChanged: (v) => set((x) => x.copyWith(suitableOnly: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Food included'),
            value: f.foodOnly,
            onChanged: (v) => set((x) => x.copyWith(foodOnly: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Verified by residents only'),
            subtitle: const Text('Has live photos, tests or deposit reports'),
            value: f.verifiedOnly,
            onChanged: (v) => set((x) => x.copyWith(verifiedOnly: v)),
          ),
          const SizedBox(height: 8),
          Text('Sort by', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final s in SortBy.values)
              ChoiceChip(
                label: Text(switch (s) {
                  SortBy.distance => 'Nearest',
                  SortBy.rentLow => 'Lowest rent',
                  SortBy.trust => 'Most verified',
                  SortBy.newest => 'Newest',
                }),
                selected: f.sort == s,
                onSelected: (_) => set((x) => x.copyWith(sort: s)),
              ),
          ]),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Show results')),
          ),
        ]),
      ),
    );
  }
}
