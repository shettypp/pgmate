// =====================================================================
// Small formatting helpers (money, dates, "2 hours ago", distances).
// Kept dependency-free so they are easy to explain and unit-test.
// =====================================================================

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Formatting helpers used by many screens.
class Fmt {
  Fmt._();

  /// 12500 → "₹12,500" (Indian digit grouping: 1,25,000).
  static String rupees(num amount) {
    final digits = amount.round().abs().toString();
    String out;
    if (digits.length <= 3) {
      out = digits;
    } else {
      // last 3 digits, then groups of 2 (Indian numbering system)
      final last3 = digits.substring(digits.length - 3);
      var rest = digits.substring(0, digits.length - 3);
      final parts = <String>[];
      while (rest.length > 2) {
        parts.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) parts.insert(0, rest);
      out = '${parts.join(',')},$last3';
    }
    return '${amount < 0 ? '-' : ''}₹$out';
  }

  /// 2026-11-05 → "5 Nov 2026"
  static String date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  /// 2026-11-05 → "5 Nov"
  static String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  /// 2026-11 → "Nov 2026"
  static String monthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';

  /// 14:05 → "2:05 PM"
  static String time(DateTime d) {
    final local = d.toLocal();
    final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m ${local.hour >= 12 ? 'PM' : 'AM'}';
  }

  /// Human friendly age: "Just now", "5 min ago", "3 days ago", "2 months ago".
  static String ago(DateTime d, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(d);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} day${diff.inDays == 1 ? '' : 's'} ago';
    if (diff.inDays < 30) return '${diff.inDays ~/ 7} week${diff.inDays < 14 ? '' : 's'} ago';
    final months = diff.inDays ~/ 30;
    if (months < 12) return '$months month${months == 1 ? '' : 's'} ago';
    return '${diff.inDays ~/ 365} year${diff.inDays < 730 ? '' : 's'} ago';
  }

  /// 850 → "850 m", 2300 → "2.3 km"
  static String distance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  /// "sharing 2" → "2 sharing" / "Single room"
  static String sharing(int n) => n == 1 ? 'Single room' : '$n sharing';

  /// 'male' → "Boys", 'female' → "Girls", 'any' → "Co-living"
  static String pgGender(String g) => switch (g) {
        'male' => 'Boys',
        'female' => 'Girls',
        _ => 'Co-living',
      };
}

/// Parses a timestamp string from Supabase (ISO-8601) into local time.
DateTime parseTs(dynamic value) =>
    value == null ? DateTime.now() : DateTime.parse(value as String).toLocal();

/// Parses a `date` column ("2026-11-05") without time-zone shifting.
DateTime parseDate(dynamic value) {
  final p = (value as String).split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// DateTime → "2026-11-05" for `date` columns.
String toDateString(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Safe number → double conversion for JSON values (int, double or null).
double? toDouble(dynamic v) => v == null ? null : (v as num).toDouble();
