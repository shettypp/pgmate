// =====================================================================
// DepositReport – one row of `deposit_reports` (Novelty feature 3).
// A tenant who moved in reports how much of the deposit came back and
// how long it took. Reports are shown anonymously ("Verified tenant") so
// students are not afraid of the owner.
// =====================================================================
import '../core/utils/format.dart';

class DepositReport {
  final String id;
  final String pgId;
  final String userId;
  final int depositPaid;
  final int amountReturned;
  final int? daysToRefund; // null → still waiting for the refund
  final DateTime stayedFrom;
  final DateTime stayedTo;
  final bool deductionsExplained;
  final String? deductionsReason;
  final String? comment;
  final String? ownerReply;
  final DateTime createdAt;

  const DepositReport({
    required this.id,
    required this.pgId,
    required this.userId,
    required this.depositPaid,
    required this.amountReturned,
    this.daysToRefund,
    required this.stayedFrom,
    required this.stayedTo,
    required this.deductionsExplained,
    this.deductionsReason,
    this.comment,
    this.ownerReply,
    required this.createdAt,
  });

  factory DepositReport.fromMap(Map<String, dynamic> m) => DepositReport(
        id: m['id'] as String,
        pgId: m['pg_id'] as String,
        userId: m['user_id'] as String,
        depositPaid: (m['deposit_paid'] as num).toInt(),
        amountReturned: (m['amount_returned'] as num).toInt(),
        daysToRefund: (m['days_to_refund'] as num?)?.toInt(),
        stayedFrom: parseDate(m['stayed_from']),
        stayedTo: parseDate(m['stayed_to']),
        deductionsExplained: (m['deductions_explained'] as bool?) ?? false,
        deductionsReason: m['deductions_reason'] as String?,
        comment: m['comment'] as String?,
        ownerReply: m['owner_reply'] as String?,
        createdAt: parseTs(m['created_at']),
      );

  bool get stillWaiting => daysToRefund == null;

  /// % of deposit returned (0–100).
  double get returnPercent => depositPaid == 0 ? 0 : amountReturned * 100 / depositPaid;

  String get stayPeriod => '${Fmt.monthYear(stayedFrom)} – ${Fmt.monthYear(stayedTo)}';
}
