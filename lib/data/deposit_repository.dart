// =====================================================================
// DepositRepository – deposit refund reports (Novelty feature 3).
// Only a student whose request is "moved_in" can submit (checked by RLS).
// The PG's Deposit Refund Score is recalculated by a database trigger.
// =====================================================================
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/format.dart';
import '../models/deposit_report.dart';

class DepositRepository {
  final SupabaseClient _db;
  DepositRepository(this._db);

  Stream<List<DepositReport>> streamForPg(String pgId) => _db
      .from('deposit_reports')
      .stream(primaryKey: ['id'])
      .eq('pg_id', pgId)
      .order('created_at')
      .map((rows) => rows.map(DepositReport.fromMap).toList());

  /// Tenant submits a report.
  Future<void> submit({
    required String pgId,
    required int depositPaid,
    required int amountReturned,
    required int? daysToRefund,
    required DateTime stayedFrom,
    required DateTime stayedTo,
    required bool deductionsExplained,
    String? deductionsReason,
    String? comment,
  }) async {
    await _db.from('deposit_reports').insert({
      'pg_id': pgId,
      'deposit_paid': depositPaid,
      'amount_returned': amountReturned,
      'days_to_refund': daysToRefund,
      'stayed_from': toDateString(stayedFrom),
      'stayed_to': toDateString(stayedTo),
      'deductions_explained': deductionsExplained,
      'deductions_reason': _blankToNull(deductionsReason),
      'comment': _blankToNull(comment),
    });
  }

  /// Owner writes a public reply under a report (their side of the story).
  Future<void> reply(String reportId, String text) async {
    await _db.from('deposit_reports').update({'owner_reply': text.trim()}).eq('id', reportId);
  }

  /// Tenant deletes their own report.
  Future<void> delete(String reportId) async {
    await _db.from('deposit_reports').delete().eq('id', reportId);
  }

  String? _blankToNull(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
}
