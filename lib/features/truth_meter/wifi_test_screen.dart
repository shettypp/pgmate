// =====================================================================
// WifiTestScreen – Novelty feature 2a: real Wi-Fi speed test at the PG.
// Must be (1) within 100 m of the PG and (2) connected to Wi-Fi.
// Result is compared with the owner's claimed speed.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../models/pg_listing.dart';
import '../../services/location_service.dart';
import '../../services/wifi_speed_service.dart';
import '../../widgets/common.dart';
import '../../widgets/on_site_status.dart';

class WifiTestScreen extends ConsumerWidget {
  final String pgId;
  const WifiTestScreen({super.key, required this.pgId});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Wi-Fi speed test')),
        body: AsyncView(
          value: ref.watch(pgProvider(pgId)),
          data: (pg) => pg == null ? const EmptyView(icon: Icons.error_outline, title: 'PG not found') : _WifiBody(pg: pg),
        ),
      );
}

class _WifiBody extends ConsumerStatefulWidget {
  final PgListing pg;
  const _WifiBody({required this.pg});
  @override
  ConsumerState<_WifiBody> createState() => _WifiBodyState();
}

class _WifiBodyState extends ConsumerState<_WifiBody> {
  final _siteKey = GlobalKey<OnSiteStatusState>();
  AtPgCheck? _site;
  bool _running = false;
  int _run = 0; // which of the 3 runs is in progress
  double _liveMbps = 0;
  WifiSpeedResult? _result;
  bool _saved = false;

  Future<void> _start() async {
    setState(() {
      _running = true;
      _result = null;
      _saved = false;
      _liveMbps = 0;
    });
    try {
      // 1. fresh GPS check right before testing
      final site = await _siteKey.currentState?.recheck();
      if (site == null || !site.ok) throw AppException(site?.problem ?? 'Could not get your location.');

      // 2. run the download test (3 runs)
      final result = await ref.read(wifiServiceProvider).runTest(
            onProgress: (run, mbps) {
              if (mounted) {
                setState(() {
                  _run = run;
                  _liveMbps = mbps;
                });
              }
            },
          );
      setState(() => _result = result);

      // 3. save – the server re-checks the distance and updates the average
      await ref.read(truthRepoProvider).addWifiTest(
            pgId: widget.pg.id,
            mbps: result.mbps,
            runs: result.runs,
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
    final claimed = widget.pg.claimedWifiMbps;
    final shown = _result?.mbps ?? _liveMbps;

    // Verdict for the finished result vs. the owner's claim.
    String? verdict;
    Color verdictColor = AppTheme.green;
    if (_result != null && claimed != null && claimed > 0) {
      final ratio = _result!.mbps / claimed;
      if (ratio >= 0.8) {
        verdict = 'Matches the claimed ${claimed.round()} Mbps ✓';
      } else if (ratio >= 0.5) {
        verdict = 'Slower than the claimed ${claimed.round()} Mbps';
        verdictColor = AppTheme.amber;
      } else {
        verdict = 'Much slower than the claimed ${claimed.round()} Mbps';
        verdictColor = AppTheme.red;
      }
    }

    return ListView(padding: const EdgeInsets.all(16), children: [
      OnSiteStatus(key: _siteKey, pg: widget.pg, onResult: (c) => setState(() => _site = c)),
      const SizedBox(height: 32),
      // ---- big speed number
      Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: _running ? null : (_result == null ? 0 : 1),
                strokeWidth: 10,
              ),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(shown.toStringAsFixed(1),
                  style: theme.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800)),
              const Text('Mbps'),
              if (_running) Text('Run ${_run + 1} of ${AppConfig.speedTestRuns}', style: theme.textTheme.bodySmall),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 24),
      if (verdict != null)
        Center(child: Pill(verdict, color: verdictColor, icon: Icons.fact_check_outlined)),
      if (_result != null) ...[
        const SizedBox(height: 12),
        Center(
          child: Text('Runs: ${_result!.runs.map((r) => r.toStringAsFixed(1)).join(' / ')} Mbps (median used)',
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
        icon: const Icon(Icons.speed),
        label: Text(_result == null ? 'Start test' : 'Test again'),
      ),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            'How it works: connect to the PG Wi-Fi and turn OFF mobile data. The app downloads '
            '${AppConfig.speedTestBytes ~/ 1000000} MB from a public speed-test server ${AppConfig.speedTestRuns} times '
            'and saves the median speed with your GPS position.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ),
    ]);
  }
}
