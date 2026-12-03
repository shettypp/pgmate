// =====================================================================
// AppUser – one row of the `profiles` table.
// Every model in /models follows the same pattern:
//   • fromMap(): database JSON → Dart object (UI never touches raw maps)
//   • small getters that hold display / business logic
// =====================================================================

/// A signed-up user: either a student looking for a PG or a PG owner.
class AppUser {
  final String id;
  final String name;
  final String email;
  final String? role; // 'student' | 'owner' | null (not chosen yet)
  final String? phone;
  // Student-only fields
  final String? college;
  final double? collegeLat;
  final double? collegeLng;
  final String? gender;
  final int? budget;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.role,
    this.phone,
    this.college,
    this.collegeLat,
    this.collegeLng,
    this.gender,
    this.budget,
  });

  /// Builds an [AppUser] from a `profiles` row.
  factory AppUser.fromMap(Map<String, dynamic> m) => AppUser(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? '',
        email: (m['email'] as String?) ?? '',
        role: m['role'] as String?,
        phone: m['phone'] as String?,
        college: m['college'] as String?,
        collegeLat: (m['college_lat'] as num?)?.toDouble(),
        collegeLng: (m['college_lng'] as num?)?.toDouble(),
        gender: m['gender'] as String?,
        budget: (m['budget'] as num?)?.toInt(),
      );

  bool get isStudent => role == 'student';
  bool get isOwner => role == 'owner';

  /// The router sends users without a role to the role-setup screen.
  bool get hasRole => role != null;

  /// True when we can show "distance from your college" on PG cards.
  bool get hasCollegeLocation => collegeLat != null && collegeLng != null;

  /// First name for friendly greetings ("Hi Asha").
  String get firstName => name.trim().isEmpty ? 'there' : name.trim().split(' ').first;
}
