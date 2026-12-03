// =====================================================================
// OwnerDashboardScreen (Owner tab 1) – the owner's PGs with live stats:
// pending requests, photos, tests and deposit score per listing.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../models/pg_listing.dart';
import '../../widgets/common.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/pg_card.dart';

class OwnerDashboardScreen extends ConsumerWidget {
  const OwnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pgs = ref.watch(myPgsProvider);
    final requests = ref.watch(ownerRequestsProvider).value ?? const [];
    final name = ref.watch(profileProvider).value?.firstName ?? '';

    return Scaffold(
      appBar: AppBar(title: Text('Hi $name 👋'), actions: const [NotificationBell()]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/listing/new'),
        icon: const Icon(Icons.add_home_outlined),
        label: const Text('Add PG'),
      ),
      body: AsyncView(
        value: pgs,
        onRetry: () => ref.invalidate(myPgsProvider),
        data: (list) {
          if (list.isEmpty) {
            return EmptyView(
              icon: Icons.apartment_outlined,
              title: 'List your first PG',
              message: 'Create the listing while standing at the PG so its location is exact, '
                  'then add live photos and a Wi-Fi test to earn trust.',
              actionLabel: 'Add PG',
              onAction: () => context.push('/listing/new'),
            );
          }
          final pending = requests.where((r) => r.isPending).length;
          final tenants = requests.where((r) => r.isMovedIn).length;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
            // ---- summary tiles
            Row(children: [
              _Stat(label: 'Listings', value: '${list.length}', icon: Icons.apartment),
              const SizedBox(width: 8),
              _Stat(label: 'Pending visits', value: '$pending', icon: Icons.inbox),
              const SizedBox(width: 8),
              _Stat(label: 'Tenants via app', value: '$tenants', icon: Icons.people_outline),
            ]),
            const SizedBox(height: 16),
            for (final pg in list) ...[
              PgCard(
                pg: pg,
                onTap: () => context.push('/pg/${pg.id}'),
                footer: _OwnerFooter(pg: pg, pendingRequests: requests.where((r) => r.pgId == pg.id && r.isPending).length),
              ),
              const SizedBox(height: 14),
            ],
          ]);
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _Stat({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 6),
              Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
      );
}

/// Small stats row under each listing card.
class _OwnerFooter extends StatelessWidget {
  final PgListing pg;
  final int pendingRequests;
  const _OwnerFooter({required this.pg, required this.pendingRequests});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    Widget item(IconData i, String t) =>
        Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 16), const SizedBox(width: 4), Text(t, style: style)]);
    return Wrap(spacing: 14, runSpacing: 6, children: [
      item(Icons.photo_camera_outlined, '${pg.photoCount} photos'),
      item(Icons.wifi, '${pg.wifiTestCount} Wi-Fi tests'),
      item(Icons.graphic_eq, '${pg.noiseTestCount} noise tests'),
      item(Icons.savings_outlined, '${pg.depositReportCount} deposit reports'),
      if (pendingRequests > 0) item(Icons.notifications_active_outlined, '$pendingRequests pending'),
      if (pg.photoCount == 0) item(Icons.tips_and_updates_outlined, 'Tip: add live photos'),
    ]);
  }
}
