// =====================================================================
// VerifiedPhoto – one row of the `photos` table (Novelty feature 1).
// Every photo was taken in the in-app camera; the server stored how far
// from the PG it was taken (distanceM) and when (createdAt).
// =====================================================================
import '../core/utils/format.dart';

class VerifiedPhoto {
  final String id;
  final String pgId;
  final String userId;
  final String userRole; // 'owner' | 'student' (resident)
  final String url;
  final String storagePath;
  final String room; // bedroom | bathroom | kitchen | common
  final double distanceM;
  final double accuracyM;
  final DateTime createdAt;

  const VerifiedPhoto({
    required this.id,
    required this.pgId,
    required this.userId,
    required this.userRole,
    required this.url,
    required this.storagePath,
    required this.room,
    required this.distanceM,
    required this.accuracyM,
    required this.createdAt,
  });

  factory VerifiedPhoto.fromMap(Map<String, dynamic> m) => VerifiedPhoto(
        id: m['id'] as String,
        pgId: m['pg_id'] as String,
        userId: m['user_id'] as String,
        userRole: (m['user_role'] as String?) ?? 'student',
        url: m['url'] as String,
        storagePath: m['storage_path'] as String,
        room: m['room'] as String,
        distanceM: toDouble(m['distance_m']) ?? 0,
        accuracyM: toDouble(m['accuracy_m']) ?? 0,
        createdAt: parseTs(m['created_at']),
      );

  bool get byOwner => userRole == 'owner';

  /// Photos older than 6 months are flagged so students know they may be stale.
  bool get isOld => DateTime.now().difference(createdAt).inDays > 180;

  /// Room names shown on the camera chips and photo captions.
  static const rooms = {
    'bedroom': 'Bedroom',
    'bathroom': 'Bathroom',
    'kitchen': 'Kitchen',
    'common': 'Common area',
  };

  String get roomLabel => rooms[room] ?? 'Room';
}
