// =====================================================================
// OnSiteStatus – the green/red strip on the camera, Wi-Fi and noise
// screens that says "You are 18 m from the PG ✓" or why you can't test.
// It checks GPS when the screen opens and when "Re-check" is tapped.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../models/pg_listing.dart';
import '../services/location_service.dart';

class OnSiteStatus extends ConsumerStatefulWidget {
  final PgListing pg;

  /// Called with the latest check (or null if GPS failed).
  final ValueChanged<AtPgCheck?> onResult;
  const OnSiteStatus({super.key, required this.pg, required this.onResult});

  @override
  ConsumerState<OnSiteStatus> createState() => OnSiteStatusState();
}

class OnSiteStatusState extends ConsumerState<OnSiteStatus> {
  AtPgCheck? _check;
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    recheck();
  }

  /// Reads GPS again. Public so a screen can call it before uploading.
  Future<AtPgCheck?> recheck() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final c = await ref.read(locationServiceProvider).checkAtPg(widget.pg.lat, widget.pg.lng);
      if (!mounted) return c;
      setState(() => _check = c);
      widget.onResult(c);
      return c;
    } catch (e) {
      if (!mounted) return null;
      setState(() {
        _check = null;
        _error = friendlyError(e);
      });
      widget.onResult(null);
      return null;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = _check?.ok ?? false;
    final color = _checking ? AppTheme.grey : (ok ? AppTheme.green : AppTheme.red);
    final text = _checking
        ? 'Checking your GPS location…'
        : _error ??
            (ok
                ? 'You are ${_check!.distanceM.round()} m from ${widget.pg.name} (±${_check!.fix.accuracyM.round()} m) ✓'
                : _check!.problem);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(children: [
        _checking
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(ok ? Icons.location_on : Icons.location_off, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600))),
        if (!_checking) TextButton(onPressed: recheck, child: const Text('Re-check')),
      ]),
    );
  }
}
