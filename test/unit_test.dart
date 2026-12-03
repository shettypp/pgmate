// =====================================================================
// Unit tests for the pure logic (no phone or internet needed).
// Run with:  flutter test
// =====================================================================
import 'package:flutter_test/flutter_test.dart';
import 'package:pgmate/core/utils/format.dart';
import 'package:pgmate/core/utils/geo.dart';
import 'package:pgmate/features/student/search_logic.dart';
import 'package:pgmate/models/app_user.dart';
import 'package:pgmate/models/deposit_report.dart';
import 'package:pgmate/models/pg_listing.dart';
import 'package:pgmate/models/reference_data.dart';
import 'package:pgmate/models/visit_request.dart';

/// Builds a PG row the same way Supabase would return it.
PgListing pg({
  String id = 'p1',
  String name = 'Sri Sai PG',
  int rent = 9000,
  int sharing = 2,
  String gender = 'any',
  bool food = false,
  double lat = 12.9077,
  double lng = 77.4826,
  int photoCount = 0,
  double? claimedWifi,
  double? avgWifi,
  int wifiTests = 0,
  double? avgReturn,
  int reports = 0,
}) =>
    PgListing.fromMap({
      'id': id,
      'owner_id': 'o1',
      'name': name,
      'address': '2nd Cross',
      'locality': 'Kengeri',
      'lat': lat,
      'lng': lng,
      'rent': rent,
      'deposit': rent * 2,
      'sharing': sharing,
      'gender': gender,
      'food_included': food,
      'amenities': ['Wi-Fi'],
      'is_active': true,
      'claimed_wifi_mbps': claimedWifi,
      'claimed_quiet': false,
      'photo_count': photoCount,
      'avg_wifi_mbps': avgWifi,
      'wifi_test_count': wifiTests,
      'noise_test_count': 0,
      'avg_return_percent': avgReturn,
      'still_waiting': 0,
      'deposit_report_count': reports,
      'created_at': '2026-11-01T10:00:00Z',
    });

void main() {
  group('Fmt', () {
    test('rupees uses Indian digit grouping', () {
      expect(Fmt.rupees(950), '₹950');
      expect(Fmt.rupees(12500), '₹12,500');
      expect(Fmt.rupees(125000), '₹1,25,000');
      expect(Fmt.rupees(12345678), '₹1,23,45,678');
    });
    test('distance shows m below 1 km, km above', () {
      expect(Fmt.distance(850), '850 m');
      expect(Fmt.distance(2300), '2.3 km');
    });
    test('ago gives friendly text', () {
      final now = DateTime(2026, 11, 5, 12);
      expect(Fmt.ago(now.subtract(const Duration(seconds: 10)), now: now), 'Just now');
      expect(Fmt.ago(now.subtract(const Duration(minutes: 5)), now: now), '5 min ago');
      expect(Fmt.ago(now.subtract(const Duration(days: 3)), now: now), '3 days ago');
      expect(Fmt.ago(now.subtract(const Duration(days: 65)), now: now), '2 months ago');
    });
    test('date helpers round-trip a date column', () {
      final d = parseDate('2026-11-05');
      expect(toDateString(d), '2026-11-05');
      expect(Fmt.date(d), '5 Nov 2026');
    });
  });

  group('distanceMeters (haversine)', () {
    test('same point is 0 m', () {
      expect(distanceMeters(12.92, 77.49, 12.92, 77.49), 0);
    });
    test('RVU → Kengeri is about 2.6 km', () {
      final d = distanceMeters(12.9237, 77.4987, 12.9077, 77.4826);
      expect(d, closeTo(2500, 300));
    });
  });

  group('PgListing logic', () {
    test('Wi-Fi verdict compares measured with claimed', () {
      expect(pg(claimedWifi: 100, avgWifi: 90).wifiVerdict, 'match');
      expect(pg(claimedWifi: 100, avgWifi: 60).wifiVerdict, 'below');
      expect(pg(claimedWifi: 100, avgWifi: 20).wifiVerdict, 'false');
      expect(pg(claimedWifi: 100).wifiVerdict, 'untested');
    });
    test('deposit badge colours', () {
      expect(pg(avgReturn: 95).depositBadge, 'green');
      expect(pg(avgReturn: 60).depositBadge, 'amber');
      expect(pg(avgReturn: 30).depositBadge, 'red');
      expect(pg().depositBadge, 'none');
    });
    test('verification level counts trust signals', () {
      expect(pg().verificationLevel, 0);
      expect(pg(photoCount: 3, wifiTests: 1, reports: 2).verificationLevel, 3);
    });
  });

  group('Locality rent verdict', () {
    const kengeri = Locality(name: 'Kengeri', lat: 0, lng: 0, rentMin: 7000, rentMax: 16000);
    test('below / fair / above', () {
      expect(kengeri.rentVerdict(6000), 'below');
      expect(kengeri.rentVerdict(9000), 'fair');
      expect(kengeri.rentVerdict(20000), 'above');
    });
  });

  group('VisitRequest permissions', () {
    VisitRequest visit(String status) => VisitRequest.fromMap({
          'id': 'v1',
          'pg_id': 'p1',
          'student_id': 's1',
          'owner_id': 'o1',
          'visit_date': '2026-11-06',
          'time_slot': 'Morning (10 AM - 12 PM)',
          'status': status,
          'created_at': '2026-11-05T10:00:00Z',
          'updated_at': '2026-11-05T10:00:00Z',
        });
    test('chat only after accepted', () {
      expect(visit('pending').canChat, false);
      expect(visit('accepted').canChat, true);
      expect(visit('declined').canChat, false);
    });
    test('deposit report only when moved in', () {
      expect(visit('visited').canReportDeposit, false);
      expect(visit('moved_in').canReportDeposit, true);
    });
  });

  group('DepositReport', () {
    test('return percent and waiting flag', () {
      final r = DepositReport.fromMap({
        'id': 'd1',
        'pg_id': 'p1',
        'user_id': 's1',
        'deposit_paid': 20000,
        'amount_returned': 15000,
        'days_to_refund': null,
        'stayed_from': '2025-06-01',
        'stayed_to': '2026-05-31',
        'created_at': '2026-06-10T10:00:00Z',
      });
      expect(r.returnPercent, 75);
      expect(r.stillWaiting, true);
    });
  });

  group('applyFilters', () {
    const student = AppUser(
      id: 's1',
      name: 'Asha',
      email: 'a@x.com',
      role: 'student',
      gender: 'female',
      collegeLat: 12.9237,
      collegeLng: 77.4987,
    );
    final all = [
      pg(id: 'near', name: 'Near PG', rent: 12000, lat: 12.9240, lng: 77.4990),
      pg(id: 'far', name: 'Far PG', rent: 7000, lat: 12.9400, lng: 77.5700),
      pg(id: 'boys', name: 'Boys PG', rent: 8000, gender: 'male'),
      pg(id: 'food', name: 'Food PG', rent: 10000, food: true, photoCount: 2),
    ];

    test('hides PGs not suitable for the student\'s gender', () {
      final ids = applyFilters(all, const SearchFilters(), student).map((r) => r.pg.id);
      expect(ids.contains('boys'), false);
    });
    test('sorts by distance from college by default', () {
      final r = applyFilters(all, const SearchFilters(), student);
      expect(r.first.pg.id, 'near');
      expect(r.last.pg.id, 'far');
    });
    test('max rent, food and verified filters', () {
      expect(applyFilters(all, const SearchFilters(maxRent: 9000), student).map((r) => r.pg.id), ['far']);
      expect(applyFilters(all, const SearchFilters(foodOnly: true), student).single.pg.id, 'food');
      expect(applyFilters(all, const SearchFilters(verifiedOnly: true), student).single.pg.id, 'food');
    });
    test('search text matches name or locality', () {
      expect(applyFilters(all, const SearchFilters(query: 'far'), student).single.pg.id, 'far');
      expect(applyFilters(all, const SearchFilters(query: 'kengeri'), student).length, 3);
    });
    test('sort by lowest rent', () {
      final r = applyFilters(all, const SearchFilters(sort: SortBy.rentLow), student);
      expect(r.first.pg.rent, 7000);
    });
  });
}
