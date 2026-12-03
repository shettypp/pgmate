// =====================================================================
// WifiSpeedService – measures real download speed on the PG's Wi-Fi.
// How it works:
//   1. connectivity_plus confirms the phone is on Wi-Fi (not 4G/5G).
//   2. Download a 5 MB file from Cloudflare's public speed-test server,
//      timing how long it takes → Mbps = bits / seconds / 1,000,000.
//   3. Repeat 3 times and use the MEDIAN (ignores one lucky/unlucky run).
// =====================================================================
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

import '../core/config.dart';
import '../core/errors.dart';

/// Final result of a Wi-Fi test.
class WifiSpeedResult {
  final double mbps; // median of the runs
  final List<double> runs;
  const WifiSpeedResult(this.mbps, this.runs);
}

class WifiSpeedService {
  /// True only when the active connection is Wi-Fi.
  Future<bool> isOnWifi() async {
    final types = await Connectivity().checkConnectivity();
    return types.contains(ConnectivityResult.wifi);
  }

  /// Runs the full test. [onProgress] reports (runIndex, liveMbps) so the UI
  /// can animate a speedometer while downloading.
  Future<WifiSpeedResult> runTest({
    void Function(int run, double liveMbps)? onProgress,
  }) async {
    if (!await isOnWifi()) {
      throw const AppException(
          'You are not on Wi-Fi. Connect to the PG\'s Wi-Fi and turn off mobile data.');
    }

    final client = http.Client();
    final runs = <double>[];
    try {
      for (var i = 0; i < AppConfig.speedTestRuns; i++) {
        runs.add(await _singleRun(client, i, onProgress));
      }
    } on TimeoutException {
      throw const AppException('The Wi-Fi is too slow or unstable to finish the test.');
    } finally {
      client.close();
    }

    final sorted = [...runs]..sort();
    return WifiSpeedResult(sorted[sorted.length ~/ 2], runs);
  }

  /// Downloads one file and returns the speed in Mbps.
  Future<double> _singleRun(
    http.Client client,
    int index,
    void Function(int run, double liveMbps)? onProgress,
  ) async {
    // A random query value stops any cache from serving the file instantly.
    final uri = Uri.parse(
        '${AppConfig.speedTestUrl}?bytes=${AppConfig.speedTestBytes}&r=${DateTime.now().microsecondsSinceEpoch}');
    final stopwatch = Stopwatch()..start();
    final response = await client.send(http.Request('GET', uri)).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw AppException('Speed-test server error (${response.statusCode}). Try again.');
    }

    var received = 0;
    await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
      received += chunk.length;
      final secs = stopwatch.elapsedMicroseconds / 1e6;
      if (secs > 0.2) onProgress?.call(index, received * 8 / secs / 1e6);
    }
    stopwatch.stop();

    final seconds = stopwatch.elapsedMicroseconds / 1e6;
    return received * 8 / seconds / 1e6; // bits → megabits per second
  }
}
