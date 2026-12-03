// =====================================================================
// VisitRepository – visit requests between students and owners.
// Allowed status changes are enforced in the database
// (trigger `before_visit_update`), not just in the UI.
// =====================================================================
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/format.dart';
import '../models/visit_request.dart';

class VisitRepository {
  final SupabaseClient _db;
  VisitRepository(this._db);

  Stream<List<VisitRequest>> _stream(String column, String value) => _db
      .from('visit_requests')
      .stream(primaryKey: ['id'])
      .eq(column, value)
      .order('created_at')
      .map((rows) => rows.map(VisitRequest.fromMap).toList());

  /// Requests the student has made (Student → "My visits").
  Stream<List<VisitRequest>> streamForStudent(String studentId) =>
      _stream('student_id', studentId);

  /// Requests the owner has received (Owner → "Requests").
  Stream<List<VisitRequest>> streamForOwner(String ownerId) => _stream('owner_id', ownerId);

  /// A single request (used by the chat screen header).
  Stream<VisitRequest?> streamRequest(String id) => _stream('id', id)
      .map((list) => list.isEmpty ? null : list.first);

  /// Student asks to visit a PG on a date + time slot.
  Future<void> create({
    required String pgId,
    required DateTime date,
    required String timeSlot,
    String? note,
  }) async {
    await _db.from('visit_requests').insert({
      'pg_id': pgId,
      'visit_date': toDateString(date),
      'time_slot': timeSlot,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
  }

  /// accepted / declined / visited / moved_in (owner) or cancelled (student).
  Future<void> setStatus(String id, String status) async {
    await _db.from('visit_requests').update({'status': status}).eq('id', id);
  }
}
