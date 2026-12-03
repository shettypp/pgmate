// =====================================================================
// NoiseService – measures the sound level (decibels) with the microphone.
// noise_meter gives a stream of readings; we listen for 15 seconds and
// keep the average and the peak. Audio is NOT recorded or uploaded –
// only the two numbers are saved.
// =====================================================================
import 'dart:async';

import 'package:noise_meter/noise_meter.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/config.dart';
import '../core/errors.dart';

/// Final result of a noise test.
class NoiseResult {
  final double avgDb;
  final double peakDb;
  const NoiseResult(this.avgDb, this.peakDb);
}

class NoiseService {
  /// Asks for microphone permission. Throws if the user refuses.
  Future<void> ensurePermission() async {
    final status = await Permission.microphone.request();
    if (status.isPermanentlyDenied) {
      await openAppSettings();
      throw const AppException('Microphone permission is blocked. Enable it in Settings → Apps → PGMate.');
    }
    if (!status.isGranted) {
      throw const AppException('Microphone permission is needed to measure noise.');
    }
  }

  /// Listens for [AppConfig.noiseTestDuration]. [onLevel] receives the live
  /// level and elapsed fraction (0–1) so the UI can draw a meter.
  Future<NoiseResult> measure({void Function(double db, double progress)? onLevel}) async {
    await ensurePermission();

    final samples = <double>[];
    var peak = 0.0;
    final total = AppConfig.noiseTestDuration;
    final stopwatch = Stopwatch()..start();
    final done = Completer<void>();

    final sub = NoiseMeter().noise.listen(
      (reading) {
        final db = reading.meanDecibel;
        if (db.isFinite && db > 0) {
          samples.add(db);
          if (reading.maxDecibel.isFinite && reading.maxDecibel > peak) peak = reading.maxDecibel;
          onLevel?.call(db, stopwatch.elapsedMilliseconds / total.inMilliseconds);
        }
      },
      onError: (Object e) {
        if (!done.isCompleted) done.completeError(AppException('Microphone error: $e'));
      },
    );

    // Stop after the test duration.
    final timer = Timer(total, () {
      if (!done.isCompleted) done.complete();
    });

    try {
      await done.future;
    } finally {
      timer.cancel();
      await sub.cancel();
    }

    if (samples.isEmpty) {
      throw const AppException('No sound readings were received. Please try again.');
    }
    final avg = samples.reduce((a, b) => a + b) / samples.length;
    return NoiseResult(avg, peak < avg ? avg : peak);
  }
}
