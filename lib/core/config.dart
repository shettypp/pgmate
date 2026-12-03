// =====================================================================
// App configuration – the ONLY file you must edit before running.
// ---------------------------------------------------------------------
// 1. Open your Supabase project → Project Settings → API.
// 2. Copy "Project URL" into [supabaseUrl].
// 3. Copy the "Publishable key" (starts with sb_publishable_…) – or the
//    legacy "anon public" key, both work – into [supabaseKey].
//
// You can also pass them at run time instead of editing this file:
//   flutter run --dart-define=SUPABASE_URL=https://xyz.supabase.co \
//               --dart-define=SUPABASE_KEY=sb_publishable_...
// =====================================================================

/// Central place for constants used across the app.
class AppConfig {
  AppConfig._(); // no instances – only static values

  /// Supabase project URL, e.g. https://abcdxyz.supabase.co
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://YOUR-PROJECT-ID.supabase.co',
  );

  /// Supabase publishable (public) API key. Safe to ship inside an app
  /// because every table is protected by the Row Level Security rules in
  /// supabase/schema.sql. NEVER put the secret / service_role key here.
  static const String supabaseKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'YOUR-PUBLISHABLE-KEY',
  );

  /// True once the two values above have been filled in.
  static bool get isConfigured =>
      !supabaseUrl.contains('YOUR-PROJECT-ID') &&
      !supabaseKey.contains('YOUR-PUBLISHABLE-KEY');

  /// Storage bucket that holds live-captured PG photos.
  static const String photoBucket = 'pg-photos';

  /// A photo / test only counts if taken within this distance of the PG.
  /// (The database re-checks this too, so the app cannot cheat.)
  static const double maxEvidenceDistanceM = 100;

  /// GPS readings worse than this are rejected as unreliable.
  static const double maxGpsAccuracyM = 50;

  /// Android emulators often report "mock" locations. Keep this `false` on a
  /// real phone (fake-GPS apps are blocked). Set to `true` ONLY when you demo
  /// on an emulator.
  static const bool allowMockLocation = false;

  /// Public file used for the Wi-Fi speed test (Cloudflare speed-test server).
  static const String speedTestUrl = 'https://speed.cloudflare.com/__down';

  /// Bytes downloaded per Wi-Fi test run (5 MB) and number of runs.
  static const int speedTestBytes = 5 * 1000 * 1000;
  static const int speedTestRuns = 3;

  /// How long the noise test listens through the microphone.
  static const Duration noiseTestDuration = Duration(seconds: 15);

  /// Truth Meter / deposit averages are "reliable" from this many entries.
  static const int minEntriesForConfidence = 3;

  /// Visit time slots a student can choose from.
  static const List<String> timeSlots = [
    'Morning (10 AM - 12 PM)',
    'Afternoon (2 PM - 4 PM)',
    'Evening (5 PM - 7 PM)',
  ];

  /// Amenities an owner can tick on the listing form.
  static const List<String> amenities = [
    'Wi-Fi',
    'AC',
    'Attached bathroom',
    'Hot water',
    'Laundry',
    'Housekeeping',
    'Power backup',
    'Parking',
    'CCTV',
    'Gym',
    'Study table',
    'Fridge',
  ];
}
