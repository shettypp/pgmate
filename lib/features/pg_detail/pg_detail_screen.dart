// =====================================================================
// PgDetailScreen – everything about one PG.
//   • Photo carousel (live-captured photos only)
//   • Rent, deposit, rent-fairness vs. the real locality band
//   • "Verify this PG" (owner, or student whose visit was accepted)
//   • Truth Meter, Live photos, Deposit Refund Score sections
//   • Bottom bar: Request visit / visit status (student) or Edit (owner)
// All data is live – scores update the moment someone adds a test.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../models/pg_listing.dart';
import '../../models/reference_data.dart';
import '../../models/visit_request.dart';
import '../../widgets/common.dart';
import '../student/search_filters.dart';
import 'deposit_section.dart';
import 'photos_section.dart';
import 'request_visit_sheet.dart';
import 'truth_meter_section.dart';

class PgDetailScreen extends ConsumerWidget {
  final String pgId;
  const PgDetailScreen({super.key, required this.pgId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pgAsync = ref.watch(pgProvider(pgId));
    return pgAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => ref.invalidate(pgProvider(pgId)))),
      data: (pg) => pg == null
          ? Scaffold(
              appBar: AppBar(),
              body: const EmptyView(icon: Icons.home_outlined, title: 'This PG is no longer available'),
            )
          : _PgDetailBody(pg: pg),
    );
  }
}

class _PgDetailBody extends ConsumerWidget {
  final PgListing pg;
  const _PgDetailBody({required this.pg});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final me = ref.watch(profileProvider).value;
    final isOwner = me?.id == pg.ownerId;
    final visit = isOwner ? null : ref.watch(myVisitForPgProvider(pg.id));
    final canVerify = isOwner || (visit?.canVerify ?? false);
    final isFav = (ref.watch(favouriteIdsProvider).value ?? const {}).contains(pg.id);
    final distance = distanceFromCollege(me, pg);

    // Look up the real rent band of the PG's locality (if any).
    final localities = ref.watch(localitiesProvider).value ?? const <Locality>[];
    Locality? area;
    for (final l in localities) {
      if (l.name == pg.locality) area = l;
    }

    return Scaffold(
      body: CustomScrollView(slivers: [
        // ---------------------------------------------------- photo header
        SliverAppBar(
          expandedHeight: 260,
          pinned: true,
          actions: [
            if (me?.isStudent ?? false)
              IconButton.filledTonal(
                tooltip: 'Save',
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? Colors.redAccent : null),
                onPressed: () => runWithSnack(context, () async {
                  final repo = ref.read(favouritesRepoProvider);
                  isFav ? await repo.remove(pg.id) : await repo.add(pg.id);
                }),
              ),
            if (isOwner) _OwnerMenu(pg: pg),
          ],
          flexibleSpace: FlexibleSpaceBar(background: PhotoCarousel(pgId: pg.id, fallbackUrl: pg.coverPhotoUrl)),
        ),

        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          sliver: SliverList.list(children: [
            // ---------------------------------------------------- title & price
            if (!pg.isActive)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Pill('Hidden from students', color: AppTheme.grey, icon: Icons.visibility_off),
              ),
            Text(pg.name, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Row(children: [
              Icon(Icons.place_outlined, size: 16, color: theme.colorScheme.outline),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  [pg.address, if (pg.locality != null) pg.locality].join(', '),
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline),
                ),
              ),
            ]),
            if (distance != null) ...[
              const SizedBox(height: 4),
              Text('${Fmt.distance(distance)} from ${me!.college}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary)),
            ],
            const SizedBox(height: 16),
            _PriceRow(pg: pg),
            if (area != null) ...[const SizedBox(height: 10), _RentFairness(pg: pg, area: area)],
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              Pill(pg.genderLabel, color: theme.colorScheme.primary, icon: Icons.wc),
              Pill(pg.sharingLabel, color: theme.colorScheme.primary, icon: Icons.bed_outlined),
              Pill(pg.foodIncluded ? 'Food included' : 'No food',
                  color: pg.foodIncluded ? AppTheme.accent : AppTheme.grey, icon: Icons.restaurant),
              for (final a in pg.amenities) Pill(a, color: AppTheme.grey),
            ]),
            if ((pg.description ?? '').isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(pg.description!, style: theme.textTheme.bodyMedium),
            ],

            // ---------------------------------------------------- verify actions
            if (canVerify) _VerifyCard(pg: pg, isOwner: isOwner),

            // ---------------------------------------------------- owner contact
            if (visit != null && visit.canChat) _ContactOwner(ownerId: pg.ownerId, visit: visit),

            // ---------------------------------------------------- novelty sections
            TruthMeterSection(pg: pg),
            PhotosSection(pg: pg, canDeleteAll: isOwner),
            DepositSection(pg: pg, isOwner: isOwner, myVisit: visit),
          ]),
        ),
      ]),
      bottomNavigationBar: _BottomBar(pg: pg, isOwner: isOwner, isStudent: me?.isStudent ?? false, visit: visit),
    );
  }
}

/// Rent / deposit / sharing summary boxes.
class _PriceRow extends StatelessWidget {
  final PgListing pg;
  const _PriceRow({required this.pg});

  @override
  Widget build(BuildContext context) {
    Widget box(String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ]),
          ),
        );
    return Row(children: [
      box('Rent / month', Fmt.rupees(pg.rent)),
      const SizedBox(width: 8),
      box('Deposit', Fmt.rupees(pg.deposit)),
      const SizedBox(width: 8),
      box('Room', pg.sharingLabel),
    ]);
  }
}

/// "Fair price for Kengeri (₹7,000 – ₹16,000)" – uses real locality data.
class _RentFairness extends StatelessWidget {
  final PgListing pg;
  final Locality area;
  const _RentFairness({required this.pg, required this.area});

  @override
  Widget build(BuildContext context) {
    final verdict = area.rentVerdict(pg.rent);
    final (text, color, icon) = switch (verdict) {
      'below' => ('Below the usual range for ${area.name}', AppTheme.green, Icons.trending_down),
      'above' => ('Above the usual range for ${area.name}', AppTheme.red, Icons.trending_up),
      _ => ('Fair price for ${area.name}', AppTheme.green, Icons.check_circle_outline),
    };
    return Row(children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 6),
      Expanded(
        child: Text('$text (${Fmt.rupees(area.rentMin)} – ${Fmt.rupees(area.rentMax)})',
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      ),
    ]);
  }
}

/// The three "verify" buttons (camera / Wi-Fi / noise).
class _VerifyCard extends StatelessWidget {
  final PgListing pg;
  final bool isOwner;
  const _VerifyCard({required this.pg, required this.isOwner});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget action(IconData icon, String label, String route) => Expanded(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
            onPressed: () => context.push('/pg/${pg.id}/$route'),
            child: Column(children: [Icon(icon), const SizedBox(height: 4), Text(label, textAlign: TextAlign.center)]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Card(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(isOwner ? 'Add proof to your listing' : 'You can verify this PG',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Works only when you are within 100 m of the PG – your GPS is checked by the server.',
                style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            Row(children: [
              action(Icons.photo_camera_outlined, 'Live photo', 'camera'),
              const SizedBox(width: 8),
              action(Icons.wifi, 'Wi-Fi test', 'wifi'),
              const SizedBox(width: 8),
              action(Icons.graphic_eq, 'Noise test', 'noise'),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Call / chat with the owner – only after the visit is accepted.
class _ContactOwner extends ConsumerWidget {
  final String ownerId;
  final VisitRequest visit;
  const _ContactOwner({required this.ownerId, required this.visit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(userProfileProvider(ownerId)).value;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text(owner?.name ?? 'Owner'),
          subtitle: const Text('PG owner'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (owner?.phone != null)
              IconButton.filledTonal(
                tooltip: 'Call',
                icon: const Icon(Icons.call),
                onPressed: () => launchUrl(Uri.parse('tel:+91${owner!.phone}')),
              ),
            const SizedBox(width: 6),
            IconButton.filled(
              tooltip: 'Chat',
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () => context.push('/chat/${visit.id}'),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Owner's ⋮ menu: edit, hide/show, delete.
class _OwnerMenu extends ConsumerWidget {
  final PgListing pg;
  const _OwnerMenu({required this.pg});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      onSelected: (v) async {
        final repo = ref.read(pgRepoProvider);
        switch (v) {
          case 'edit':
            context.push('/pg/${pg.id}/edit');
          case 'toggle':
            await runWithSnack(context, () => repo.setActive(pg.id, !pg.isActive),
                success: pg.isActive ? 'Listing hidden from students' : 'Listing is visible again');
          case 'delete':
            if (await confirm(context, 'Delete listing?',
                    'This permanently deletes the PG with all its photos, tests, reports and requests.',
                    yes: 'Delete', danger: true) &&
                context.mounted) {
              final ok = await runWithSnack(context, () => repo.delete(pg.id), success: 'Listing deleted');
              if (ok && context.mounted) context.pop();
            }
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'edit', child: Text('Edit listing')),
        PopupMenuItem(value: 'toggle', child: Text(pg.isActive ? 'Hide from students' : 'Show to students')),
        const PopupMenuItem(value: 'delete', child: Text('Delete listing')),
      ],
    );
  }
}

/// Sticky bottom bar: the main action for this user.
class _BottomBar extends ConsumerWidget {
  final PgListing pg;
  final bool isOwner;
  final bool isStudent;
  final VisitRequest? visit;
  const _BottomBar({required this.pg, required this.isOwner, required this.isStudent, this.visit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget? child;
    if (isOwner) {
      child = FilledButton.icon(
        onPressed: () => context.push('/pg/${pg.id}/edit'),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Edit listing'),
      );
    } else if (isStudent && visit == null) {
      child = FilledButton.icon(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => RequestVisitSheet(pg: pg),
        ),
        icon: const Icon(Icons.event_available),
        label: const Text('Request a visit'),
      );
    } else if (visit != null) {
      child = OutlinedButton.icon(
        onPressed: () => context.go('/home?tab=visits'),
        icon: const Icon(Icons.event_note),
        label: Text('${visit!.statusLabel} • ${Fmt.shortDate(visit!.visitDate)}'),
      );
    }
    if (child == null) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}
