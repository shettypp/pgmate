// =====================================================================
// VisitRequest – one row of `visit_requests`.
// Status flow (enforced by a database trigger):
//   pending → accepted → visited → moved_in
//         ↘ declined         ↘ cancelled (by student)
// =====================================================================
import '../core/utils/format.dart';

class VisitRequest {
  final String id;
  final String pgId;
  final String studentId;
  final String ownerId;
  final String pgName;
  final String studentName;
  final DateTime visitDate;
  final String timeSlot;
  final String? note;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VisitRequest({
    required this.id,
    required this.pgId,
    required this.studentId,
    required this.ownerId,
    required this.pgName,
    required this.studentName,
    required this.visitDate,
    required this.timeSlot,
    this.note,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory VisitRequest.fromMap(Map<String, dynamic> m) => VisitRequest(
        id: m['id'] as String,
        pgId: m['pg_id'] as String,
        studentId: m['student_id'] as String,
        ownerId: (m['owner_id'] as String?) ?? '',
        pgName: (m['pg_name'] as String?) ?? 'PG',
        studentName: (m['student_name'] as String?) ?? 'Student',
        visitDate: parseDate(m['visit_date']),
        timeSlot: m['time_slot'] as String,
        note: m['note'] as String?,
        status: m['status'] as String,
        createdAt: parseTs(m['created_at']),
        updatedAt: parseTs(m['updated_at']),
      );

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isVisited => status == 'visited';
  bool get isMovedIn => status == 'moved_in';
  bool get isClosed => status == 'declined' || status == 'cancelled';

  /// Request is still "alive" (not declined / cancelled).
  bool get isActive => !isClosed;

  /// Chat opens once the owner accepts.
  bool get canChat => isAccepted || isVisited || isMovedIn;

  /// Student may add photos / run Truth Meter tests once accepted
  /// (they will be physically at the PG on the visit day).
  bool get canVerify => canChat;

  /// Deposit report only for students who actually lived there.
  bool get canReportDeposit => isMovedIn;

  /// Student may cancel before the visit happens.
  bool get canCancel => isPending || isAccepted;

  String get statusLabel => switch (status) {
        'pending' => 'Waiting for owner',
        'accepted' => 'Visit confirmed',
        'declined' => 'Declined',
        'visited' => 'Visited',
        'moved_in' => 'Moved in',
        'cancelled' => 'Cancelled',
        _ => status,
      };

  String get whenLabel => '${Fmt.date(visitDate)} • $timeSlot';
}
