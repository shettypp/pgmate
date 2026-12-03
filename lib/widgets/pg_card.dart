// =====================================================================
// PgCard – the listing card used in Search, Favourites and the Dashboard.
// Shows the cover photo, rent and the 3 trust signals at a glance.
// =====================================================================
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/utils/format.dart';
import '../models/pg_listing.dart';
import 'common.dart';

class PgCard extends StatelessWidget {
  final PgListing pg;
  final double? distanceM; // distance from the student's college
  final bool isFavourite;
  final VoidCallback onTap;
  final VoidCallback? onFavourite; // null hides the heart (owner view)
  final Widget? footer; // extra row (owner stats)

  const PgCard({
    super.key,
    required this.pg,
    required this.onTap,
    this.distanceM,
    this.isFavourite = false,
    this.onFavourite,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ---- cover photo with overlays
          Stack(children: [
            NetImage(pg.coverPhotoUrl, height: 160, width: double.infinity),
            Positioned(
              left: 10,
              top: 10,
              child: _TrustChip(level: pg.verificationLevel),
            ),
            if (!pg.isActive)
              const Positioned(
                left: 10,
                bottom: 10,
                child: Pill('Hidden', color: Colors.black87, icon: Icons.visibility_off),
              ),
            if (onFavourite != null)
              Positioned(
                right: 4,
                top: 4,
                child: IconButton.filledTonal(
                  onPressed: onFavourite,
                  icon: Icon(isFavourite ? Icons.favorite : Icons.favorite_border,
                      color: isFavourite ? Colors.redAccent : null),
                ),
              ),
          ]),
          // ---- text details
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(pg.name,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                Text('${Fmt.rupees(pg.rent)}/mo',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 4),
              Text(
                [
                  pg.locality ?? pg.address,
                  if (distanceM != null) '${Fmt.distance(distanceM!)} from college',
                ].join(' • '),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill(pg.genderLabel, color: theme.colorScheme.primary),
                Pill(pg.sharingLabel, color: theme.colorScheme.primary),
                if (pg.foodIncluded) const Pill('Food', color: AppTheme.accent, icon: Icons.restaurant),
                _wifiPill(),
                if (pg.avgReturnPercent != null)
                  Pill('Deposit ${pg.avgReturnPercent!.round()}% back',
                      color: AppTheme.badge(pg.depositBadge), icon: Icons.savings_outlined),
              ]),
              if (footer != null) ...[const SizedBox(height: 10), footer!],
            ]),
          ),
        ]),
      ),
    );
  }

  /// Wi-Fi pill: measured speed (coloured by how it compares to the claim).
  Widget _wifiPill() {
    final color = switch (pg.wifiVerdict) {
      'match' || 'measured' => AppTheme.green,
      'below' => AppTheme.amber,
      'false' => AppTheme.red,
      _ => AppTheme.grey,
    };
    final text = pg.avgWifiMbps == null
        ? (pg.claimedWifiMbps == null ? 'Wi-Fi untested' : 'Claims ${pg.claimedWifiMbps!.round()} Mbps')
        : 'Wi-Fi ${pg.avgWifiMbps!.round()} Mbps measured';
    return Pill(text, color: color, icon: Icons.wifi);
  }
}

/// "Verified 3/4" badge – how many trust signals the PG has.
class _TrustChip extends StatelessWidget {
  final int level;
  const _TrustChip({required this.level});

  @override
  Widget build(BuildContext context) {
    final color = level >= 3 ? AppTheme.green : (level >= 1 ? AppTheme.amber : AppTheme.grey);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.verified, size: 14, color: Colors.white),
        const SizedBox(width: 4),
        Text(level == 0 ? 'Not verified yet' : 'Verified $level/4',
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
