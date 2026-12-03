// =====================================================================
// DepositSection – Novelty feature 3 on the PG page.
// Big score = average % of deposit returned (from real tenant reports),
// plus average days to refund and how many are still waiting.
// Owners can reply publicly; tenants stay anonymous.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../models/deposit_report.dart';
import '../../models/pg_listing.dart';
import '../../models/visit_request.dart';
import '../../widgets/common.dart';

class DepositSection extends ConsumerWidget {
  final PgListing pg;
  final bool isOwner;
  final VisitRequest? myVisit;
  const DepositSection({super.key, required this.pg, required this.isOwner, this.myVisit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final reports = ref.watch(depositReportsProvider(pg.id));
    final myId = ref.watch(uidProvider);
    final color = AppTheme.badge(pg.depositBadge);
    final alreadyReported = (reports.value ?? const []).any((r) => r.userId == myId);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('Deposit Refund Score'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            // ---- circular score
            SizedBox(
              width: 76,
              height: 76,
              child: Stack(alignment: Alignment.center, children: [
                CircularProgressIndicator(
                  value: (pg.avgReturnPercent ?? 0) / 100,
                  strokeWidth: 8,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
                Text(pg.avgReturnPercent == null ? '—' : '${pg.avgReturnPercent!.round()}%',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: color)),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  pg.depositReportCount == 0
                      ? 'No tenant reports yet'
                      : 'Average deposit returned',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                if (pg.avgRefundDays != null) Text('Refund takes ~${pg.avgRefundDays} days'),
                if (pg.stillWaiting > 0) Text('${pg.stillWaiting} tenant(s) still waiting for refund'),
                Text('${pg.depositReportCount} report${pg.depositReportCount == 1 ? '' : 's'} from verified tenants',
                    style: theme.textTheme.bodySmall),
                if (pg.depositReportCount > 0 && !pg.depositConfident)
                  Text('Fewer than 3 refunds reported – early estimate', style: theme.textTheme.bodySmall),
              ]),
            ),
          ]),
        ),
      ),
      // ---- tenant can add their report
      if (myVisit != null && myVisit!.canReportDeposit && !alreadyReported)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => context.push('/pg/${pg.id}/deposit'),
              icon: const Icon(Icons.savings_outlined),
              label: const Text('Report your deposit refund'),
            ),
          ),
        ),
      const SizedBox(height: 10),
      // ---- individual reports
      reports.when(
        loading: () => const LinearProgressIndicator(),
        error: (e, _) => Text(e.toString()),
        data: (list) => Column(children: [
          for (final r in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ReportCard(report: r, isOwner: isOwner, isMine: r.userId == myId),
            ),
        ]),
      ),
    ]);
  }
}

class _ReportCard extends ConsumerWidget {
  final DepositReport report;
  final bool isOwner;
  final bool isMine;
  const _ReportCard({required this.report, required this.isOwner, required this.isMine});

  /// Owner types a public reply in a dialog.
  Future<void> _reply(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: report.ownerReply);
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Reply publicly'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 500,
          decoration: const InputDecoration(hintText: 'Explain any deductions…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, controller.text), child: const Text('Post reply')),
        ],
      ),
    );
    if (text != null && text.trim().isNotEmpty && context.mounted) {
      await runWithSnack(context, () => ref.read(depositRepoProvider).reply(report.id, text), success: 'Reply posted');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pct = report.returnPercent;
    final color = report.stillWaiting
        ? AppTheme.grey
        : (pct >= 80 ? AppTheme.green : (pct >= 50 ? AppTheme.amber : AppTheme.red));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.verified_user, size: 16, color: AppTheme.green),
            const SizedBox(width: 6),
            Expanded(child: Text(isMine ? 'Your report' : 'Verified tenant', style: const TextStyle(fontWeight: FontWeight.w700))),
            Pill(report.stillWaiting ? 'Still waiting' : '${pct.round()}% back', color: color),
          ]),
          const SizedBox(height: 6),
          Text('Stayed ${report.stayPeriod}', style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Text('Paid ${Fmt.rupees(report.depositPaid)} • Got back ${Fmt.rupees(report.amountReturned)}'
              '${report.daysToRefund != null ? ' in ${report.daysToRefund} days' : ''}'),
          Text(report.deductionsExplained ? 'Deductions were explained' : 'Deductions were NOT explained',
              style: theme.textTheme.bodySmall),
          if (report.deductionsReason != null) Text('Reason: ${report.deductionsReason}', style: theme.textTheme.bodySmall),
          if (report.comment != null) ...[
            const SizedBox(height: 6),
            Text('“${report.comment}”', style: const TextStyle(fontStyle: FontStyle.italic)),
          ],
          if (report.ownerReply != null)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              width: double.infinity,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('Owner’s reply: ${report.ownerReply}'),
            ),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (isOwner)
              TextButton(
                onPressed: () => _reply(context, ref),
                child: Text(report.ownerReply == null ? 'Reply' : 'Edit reply'),
              ),
            if (isMine)
              TextButton(
                onPressed: () async {
                  if (await confirm(context, 'Delete your report?', 'The score will be recalculated.',
                          yes: 'Delete', danger: true) &&
                      context.mounted) {
                    await runWithSnack(context, () => ref.read(depositRepoProvider).delete(report.id));
                  }
                },
                child: const Text('Delete'),
              ),
          ]),
          Text(Fmt.ago(report.createdAt), style: theme.textTheme.labelSmall),
        ]),
      ),
    );
  }
}
