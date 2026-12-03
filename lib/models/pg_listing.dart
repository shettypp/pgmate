// =====================================================================
// PgListing – one row of the `pgs` table.
// The "measured" fields (avgWifiMbps, avgNoiseDb, avgReturnPercent …) are
// calculated by database triggers from real tests/reports, so the owner
// can never type them in. The app only displays them.
// =====================================================================
import '../core/config.dart';
import '../core/utils/format.dart';

class PgListing {
  final String id;
  final String ownerId;
  final String name;
  final String address;
  final String? locality;
  final double lat;
  final double lng;
  final int rent; // ₹ per month
  final int deposit; // ₹
  final int sharing; // 1, 2 or 3 people per room
  final String gender; // 'male' | 'female' | 'any'
  final bool foodIncluded;
  final List<String> amenities;
  final String? description;
  final bool isActive;

  // What the OWNER claims
  final double? claimedWifiMbps;
  final bool claimedQuiet;

  // What PHONES measured (computed by the server)
  final String? coverPhotoUrl;
  final int photoCount;
  final double? avgWifiMbps;
  final int wifiTestCount;
  final double? avgNoiseDb;
  final int noiseTestCount;
  final double? avgReturnPercent;
  final int? avgRefundDays;
  final int stillWaiting;
  final int depositReportCount;

  final DateTime createdAt;

  const PgListing({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.address,
    this.locality,
    required this.lat,
    required this.lng,
    required this.rent,
    required this.deposit,
    required this.sharing,
    required this.gender,
    required this.foodIncluded,
    required this.amenities,
    this.description,
    required this.isActive,
    this.claimedWifiMbps,
    required this.claimedQuiet,
    this.coverPhotoUrl,
    required this.photoCount,
    this.avgWifiMbps,
    required this.wifiTestCount,
    this.avgNoiseDb,
    required this.noiseTestCount,
    this.avgReturnPercent,
    this.avgRefundDays,
    required this.stillWaiting,
    required this.depositReportCount,
    required this.createdAt,
  });

  factory PgListing.fromMap(Map<String, dynamic> m) => PgListing(
        id: m['id'] as String,
        ownerId: m['owner_id'] as String,
        name: m['name'] as String,
        address: m['address'] as String,
        locality: m['locality'] as String?,
        lat: (m['lat'] as num).toDouble(),
        lng: (m['lng'] as num).toDouble(),
        rent: (m['rent'] as num).toInt(),
        deposit: (m['deposit'] as num).toInt(),
        sharing: (m['sharing'] as num).toInt(),
        gender: m['gender'] as String,
        foodIncluded: (m['food_included'] as bool?) ?? false,
        amenities: List<String>.from((m['amenities'] as List?) ?? const []),
        description: m['description'] as String?,
        isActive: (m['is_active'] as bool?) ?? true,
        claimedWifiMbps: toDouble(m['claimed_wifi_mbps']),
        claimedQuiet: (m['claimed_quiet'] as bool?) ?? false,
        coverPhotoUrl: m['cover_photo_url'] as String?,
        photoCount: (m['photo_count'] as num?)?.toInt() ?? 0,
        avgWifiMbps: toDouble(m['avg_wifi_mbps']),
        wifiTestCount: (m['wifi_test_count'] as num?)?.toInt() ?? 0,
        avgNoiseDb: toDouble(m['avg_noise_db']),
        noiseTestCount: (m['noise_test_count'] as num?)?.toInt() ?? 0,
        avgReturnPercent: toDouble(m['avg_return_percent']),
        avgRefundDays: (m['avg_refund_days'] as num?)?.toInt(),
        stillWaiting: (m['still_waiting'] as num?)?.toInt() ?? 0,
        depositReportCount: (m['deposit_report_count'] as num?)?.toInt() ?? 0,
        createdAt: parseTs(m['created_at']),
      );

  /// Columns the owner is allowed to write (see column grants in schema.sql).
  static Map<String, dynamic> toWriteMap({
    required String name,
    required String address,
    required String? locality,
    required double lat,
    required double lng,
    required int rent,
    required int deposit,
    required int sharing,
    required String gender,
    required bool foodIncluded,
    required List<String> amenities,
    required String? description,
    required double? claimedWifiMbps,
    required bool claimedQuiet,
  }) =>
      {
        'name': name,
        'address': address,
        'locality': locality,
        'lat': lat,
        'lng': lng,
        'rent': rent,
        'deposit': deposit,
        'sharing': sharing,
        'gender': gender,
        'food_included': foodIncluded,
        'amenities': amenities,
        'description': description,
        'claimed_wifi_mbps': claimedWifiMbps,
        'claimed_quiet': claimedQuiet,
      };

  // ---------------------------------------------------------------- logic

  /// Enough Wi-Fi tests to trust the average?
  bool get wifiConfident => wifiTestCount >= AppConfig.minEntriesForConfidence;
  bool get noiseConfident => noiseTestCount >= AppConfig.minEntriesForConfidence;
  bool get depositConfident =>
      depositReportCount - stillWaiting >= AppConfig.minEntriesForConfidence;

  /// Deposit Refund Score colour: green ≥ 80 %, amber 50–79 %, red < 50 %.
  String get depositBadge {
    final p = avgReturnPercent;
    if (p == null) return 'none';
    if (p >= 80) return 'green';
    if (p >= 50) return 'amber';
    return 'red';
  }

  /// Measured Wi-Fi compared with the owner's claim.
  /// 'match' ≥ 80 % of claim, 'below' 50–79 %, 'false' < 50 %.
  String get wifiVerdict {
    final measured = avgWifiMbps;
    final claimed = claimedWifiMbps;
    if (measured == null) return 'untested';
    if (claimed == null || claimed <= 0) return 'measured';
    final ratio = measured / claimed;
    if (ratio >= 0.8) return 'match';
    if (ratio >= 0.5) return 'below';
    return 'false';
  }

  /// Noise label from the average decibels.
  String get noiseLabel {
    final db = avgNoiseDb;
    if (db == null) return 'Not tested yet';
    if (db <= 45) return 'Quiet – good for study';
    if (db <= 60) return 'Moderate – normal residential';
    return 'Noisy – traffic / busy area';
  }

  /// How many of the 4 verification signals this PG has (0–4):
  /// live photos, Wi-Fi tests, noise tests, deposit reports.
  int get verificationLevel =>
      (photoCount > 0 ? 1 : 0) +
      (wifiTestCount > 0 ? 1 : 0) +
      (noiseTestCount > 0 ? 1 : 0) +
      (depositReportCount > 0 ? 1 : 0);

  String get genderLabel => Fmt.pgGender(gender);
  String get sharingLabel => Fmt.sharing(sharing);
}
