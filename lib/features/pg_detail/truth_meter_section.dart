// =====================================================================
// TruthMeterSection – Novelty feature 2 on the PG page.
// Shows MEASURED Wi-Fi speed next to the owner's CLAIM, and the average
// noise level, with how many tests the numbers are based on.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../models/pg_listing.dart';
import '../../widgets/common.dart';

class TruthMeterSection extends ConsumerWidget {
  final PgListing pg;
  const TruthMeterSection({super.key, required this.pg});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wifiTests = ref.watch(wifiTestsProvider(pg.id)).value ?? const [];
    final noiseTests = ref.watch(noiseTestsProvider(pg.id)).value ?? const [];
    final nightTests = noiseTests.where((t) => t.isNight).length;

    // ---- Wi-Fi verdict text + colour
    final (wifiVerdict, wifiColor) = switch (pg.wifiVerdict) {
      'match' => ('Matches the owner\'s claim', AppTheme.green),
      'below' => ('Slower than claimed', AppTheme.amber),
      'false' => ('Much slower than claimed', AppTheme.red),
      'measured' => ('Measured by residents', AppTheme.green),
      _ => ('No tests yet', AppTheme.grey),
    };
    // ---- Noise colour
    final db = pg.avgNoiseDb;
    final noiseColor = db == null ? AppTheme.grey : (db <= 45 ? AppTheme.green : (db <= 60 ? AppTheme.amber : AppTheme.red));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('PG Truth Meter'),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: _MeterCard(
            icon: Icons.wifi,
            title: 'Wi-Fi speed',
            value: pg.avgWifiMbps == null ? '—' : '${pg.avgWifiMbps!.toStringAsFixed(1)} Mbps',
            color: wifiColor,
            lines: [
              'Owner claims: ${pg.claimedWifiMbps == null ? 'not stated' : '${pg.claimedWifiMbps!.round()} Mbps'}',
              wifiVerdict,
              _countText(pg.wifiTestCount, pg.wifiConfident),
              if (wifiTests.isNotEmpty) 'Last test ${Fmt.ago(wifiTests.first.createdAt)}',
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MeterCard(
            icon: Icons.graphic_eq,
            title: 'Noise level',
            value: db == null ? '—' : '${db.toStringAsFixed(0)} dB',
            color: noiseColor,
            lines: [
              pg.noiseLabel,
              if (pg.claimedQuiet) 'Owner claims: quiet area',
              _countText(pg.noiseTestCount, pg.noiseConfident),
              if (noiseTests.isNotEmpty) '$nightTests of ${noiseTests.length} taken at night',
            ],
          ),
        ),
      ]),
      const SizedBox(height: 6),
      Text('Values are averages of the latest 20 tests taken on-site by phones within 100 m of the PG.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
    ]);
  }

  String _countText(int n, bool confident) {
    if (n == 0) return 'Be the first to test';
    final base = 'Based on $n test${n == 1 ? '' : 's'}';
    return confident ? base : '$base (need ${AppConfig.minEntriesForConfidence} for confidence)';
  }
}

/// A small card with a big number and a few explanation lines.
class _MeterCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;
  final List<String> lines;

  const _MeterCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    required this.lines,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Text(title, style: theme.textTheme.labelLarge),
          ]),
          const SizedBox(height: 8),
          Text(value, style: theme.textTheme.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l, style: theme.textTheme.bodySmall),
            ),
        ]),
      ),
    );
  }
}
