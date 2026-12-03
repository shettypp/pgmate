// =====================================================================
// NoiseTestScreen – Novelty feature 2b: measures noise in decibels.
// Best done at night (9 PM – 6 AM) – the server records the hour so the
// PG page can show how many tests were taken at night.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../models/pg_listing.dart';
import '../../services/location_service.dart';
import '../../services/noise_service.dart';
import '../../widgets/common.dart';
import '../../widgets/on_site_status.dart';

class NoiseTestScreen extends ConsumerWidget {
  final String pgId;
  const NoiseTestScreen({super.key, required this.pgId});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Noise test')),
        body: AsyncView(
          value: ref.watch(pgProvider(pgId)),
          data: (pg) => pg == null ? const EmptyView(icon: Icons.error_outline, title: 'PG not found') : _NoiseBody(pg: pg),
        ),
      );
}

class _NoiseBody extends ConsumerStatefulWidget {
  final PgListing pg;
  const _NoiseBody({required this.pg});
  @override
  ConsumerState<_NoiseBody> createState() => _NoiseBodyState();
}

class _NoiseBodyState extends ConsumerState<_NoiseBody> {
  final _siteKey = GlobalKey<OnSiteStatusState>();
  AtPgCheck? _site;
  bool _running = false;
  double _liveDb = 0;
  double _progress = 0;
  NoiseResult? _result;
  bool _saved = false;

  /// Colour/label for a decibel value (same thresholds as the PG page).
  (String, Color) _describe(double db) {
    if (db <= 45) return ('Quiet – good for study', AppTheme.green);
    if (db <= 60) return ('Moderate – normal residential', AppTheme.amber);
    return ('Noisy – traffic / busy area', AppTheme.red);
  }

  Future<void> _start() async {
    setState(() {
      _running = true;
      _result = null;
      _saved = false;
      _progress = 0;
    });
    try {
      final site = await _siteKey.currentState?.recheck();
      if (site == null || !site.ok) throw AppException(site?.problem ?? 'Could not get your location.');

      final result = await ref.read(noiseServiceProvider).measure(
            onLevel: (db, p) {
              if (mounted) {
                setState(() {
                  _liveDb = db;
                  _progress = p.clamp(0, 1).toDouble();
                });
              }
            },
          );
      setState(() => _result = result);

      await ref.read(truthRepoProvider).addNoiseTest(
            pgId: widget.pg.id,
            avgDb: result.avgDb,
            peakDb: result.peakDb,
            lat: site.fix.lat,
            lng: site.fix.lng,
            accuracyM: site.fix.accuracyM,
          );
      setState(() => _saved = true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final db = _result?.avgDb ?? _liveDb;
    final (label, color) = _describe(db);
    final hour = DateTime.now().hour;
    final isNight = hour >= 21 || hour < 6;

    return ListView(padding: const EdgeInsets.all(16), children: [
      OnSiteStatus(key: _siteKey, pg: widget.pg, onResult: (c) => setState(() => _site = c)),
      if (!isNight) ...[
        const SizedBox(height: 10),
        const Pill('Tip: tests between 9 PM and 6 AM show the real night-time noise',
            color: AppTheme.amber, icon: Icons.nightlight_outlined),
      ],
      const SizedBox(height: 32),
      Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: _running ? _progress : (_result == null ? 0 : 1),
                strokeWidth: 10,
                color: color,
              ),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(db.toStringAsFixed(0),
                  style: theme.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800, color: color)),
              const Text('dB'),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      if (_running || _result != null) Center(child: Pill(label, color: color)),
      if (_result != null) ...[
        const SizedBox(height: 8),
        Center(
          child: Text('Average ${_result!.avgDb.toStringAsFixed(1)} dB • Peak ${_result!.peakDb.toStringAsFixed(1)} dB',
              style: theme.textTheme.bodySmall),
        ),
      ],
      if (_saved) ...[
        const SizedBox(height: 12),
        const Center(child: Pill('Saved – the PG\'s Truth Meter is updated', color: AppTheme.green, icon: Icons.check)),
      ],
      const SizedBox(height: 32),
      FilledButton.icon(
        onPressed: _running || !(_site?.ok ?? false) ? null : _start,
        icon: const Icon(Icons.mic_none),
        label: Text(_running
            ? 'Listening…'
            : (_result == null ? 'Start ${AppConfig.noiseTestDuration.inSeconds}-second test' : 'Test again')),
      ),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            'Keep the phone still in the room and stay silent. Only the decibel numbers are saved – '
            'no audio is recorded or uploaded.\n\nGuide: ≤ 45 dB quiet library • 45–60 dB normal home • '
            '> 60 dB busy road.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ),
    ]);
  }
}
