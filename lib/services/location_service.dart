// =====================================================================
// LocationService – wraps the GPS plugin (geolocator).
// Used to answer one question: "Is this phone physically at the PG?"
// All sensor code lives in /services so screens stay simple.
// =====================================================================
import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../core/config.dart';
import '../core/errors.dart';
import '../core/utils/geo.dart';

/// A single GPS reading.
class GpsFix {
  final double lat;
  final double lng;
  final double accuracyM; // radius of uncertainty in metres
  const GpsFix(this.lat, this.lng, this.accuracyM);
}

/// Result of checking the phone's distance to a PG.
class AtPgCheck {
  final GpsFix fix;
  final double distanceM;
  const AtPgCheck(this.fix, this.distanceM);

  /// Inside the 100 m radius with a usable GPS accuracy?
  bool get ok =>
      distanceM <= AppConfig.maxEvidenceDistanceM &&
      fix.accuracyM <= AppConfig.maxGpsAccuracyM;

  /// Explains why the check failed (shown on screen).
  String get problem {
    if (fix.accuracyM > AppConfig.maxGpsAccuracyM) {
      return 'GPS accuracy is ${fix.accuracyM.round()} m. Move near a window or outside and retry.';
    }
    return 'You are ${distanceM.round()} m away. Go within '
        '${AppConfig.maxEvidenceDistanceM.round()} m of the PG to continue.';
  }
}

class LocationService {
  /// Asks for permission (if needed) and returns a fresh, high-accuracy fix.
  /// Throws [AppException] with a readable message on any problem.
  Future<GpsFix> currentFix() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const AppException('Location is turned off. Please switch on GPS.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const AppException('Location permission is needed to verify you are at the PG.');
    }
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      throw const AppException('Location permission is blocked. Enable it in Settings → Apps → PGMate.');
    }

    final Position pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } on TimeoutException {
      throw const AppException('Could not get a GPS fix in 20 s. Move near a window or outside and retry.');
    }

    // Fake-GPS apps are a common way to cheat location checks → block them.
    if (pos.isMocked && !AppConfig.allowMockLocation) {
      throw const AppException('A fake/mock GPS location was detected. Turn off mock location apps.');
    }
    return GpsFix(pos.latitude, pos.longitude, pos.accuracy);
  }

  /// Gets a fix and measures the distance to the PG at (pgLat, pgLng).
  Future<AtPgCheck> checkAtPg(double pgLat, double pgLng) async {
    final fix = await currentFix();
    return AtPgCheck(fix, distanceMeters(fix.lat, fix.lng, pgLat, pgLng));
  }
}
