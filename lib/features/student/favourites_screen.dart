// =====================================================================
// FavouritesScreen (Student tab 4) – PGs the student saved with ♥.
// Combines two live streams: saved ids + all active PGs.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/pg_card.dart';
import 'search_filters.dart';

class FavouritesScreen extends ConsumerWidget {
  const FavouritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(favouriteIdsProvider);
    final pgs = ref.watch(activePgsProvider);
    final user = ref.watch(profileProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Saved PGs')),
      body: AsyncView(
        value: ids,
        onRetry: () => ref.invalidate(favouriteIdsProvider),
        data: (saved) => AsyncView(
          value: pgs,
          data: (all) {
            // keep only the PGs whose id is in the saved set
            final list = all.where((p) => saved.contains(p.id)).toList();
            if (list.isEmpty) {
              return const EmptyView(
                icon: Icons.favorite_border,
                title: 'No saved PGs',
                message: 'Tap the ♥ on any PG to shortlist it. Saved PGs sync to every phone you log into.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (c, i) => PgCard(
                pg: list[i],
                distanceM: distanceFromCollege(user, list[i]),
                isFavourite: true,
                onTap: () => context.push('/pg/${list[i].id}'),
                onFavourite: () => runWithSnack(context, () => ref.read(favouritesRepoProvider).remove(list[i].id),
                    success: 'Removed from saved'),
              ),
            );
          },
        ),
      ),
    );
  }
}
