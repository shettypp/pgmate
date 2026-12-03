// =====================================================================
// StudentVisitsScreen (Student tab 3) – my visit requests, live.
// Actions change with the status: cancel, chat, verify PG, deposit report.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../models/visit_request.dart';
import '../../widgets/common.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/visit_card.dart';

class StudentVisitsScreen extends ConsumerWidget {
  const StudentVisitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visits = ref.watch(myVisitsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My visits'), actions: const [NotificationBell()]),
      body: AsyncView(
        value: visits,
        onRetry: () => ref.invalidate(myVisitsProvider),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyView(
              icon: Icons.event_available_outlined,
              title: 'No visit requests yet',
              message: 'Open a PG and tap “Request visit”. The owner will be notified instantly.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (c, i) => _StudentVisitCard(visit: list[i]),
          );
        },
      ),
    );
  }
}

class _StudentVisitCard extends ConsumerWidget {
  final VisitRequest visit;
  const _StudentVisitCard({required this.visit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Helpful hint text for each status.
    final subtitle = switch (visit.status) {
      'pending' => 'The owner has been notified. You will get an update here.',
      'accepted' => 'Go on the visit day. At the PG you can add live photos and run Truth Meter tests.',
      'visited' => 'Hope you liked it! Help others: add photos or run a Wi-Fi / noise test.',
      'moved_in' => 'You live here. When you leave, report your deposit refund.',
      'declined' => 'The owner declined this request.',
      _ => 'You cancelled this request.',
    };

    return VisitCard(
      visit: visit,
      title: visit.pgName,
      subtitle: subtitle,
      onTap: () => context.push('/pg/${visit.pgId}'),
      // Buttons appear only when the status allows them (see VisitRequest getters).
      actions: [
        if (visit.canChat)
          FilledButton.tonalIcon(
            onPressed: () => context.push('/chat/${visit.id}'),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Chat'),
          ),
        if (visit.canVerify)
          OutlinedButton.icon(
            onPressed: () => context.push('/pg/${visit.pgId}'),
            icon: const Icon(Icons.verified_outlined),
            label: const Text('Verify PG'),
          ),
        if (visit.canReportDeposit)
          OutlinedButton.icon(
            onPressed: () => context.push('/pg/${visit.pgId}/deposit'),
            icon: const Icon(Icons.savings_outlined),
            label: const Text('Deposit report'),
          ),
        if (visit.canCancel)
          TextButton(
            onPressed: () async {
              if (await confirm(context, 'Cancel visit?', 'The owner will be notified.',
                      yes: 'Cancel visit', danger: true) &&
                  context.mounted) {
                await runWithSnack(context, () => ref.read(visitRepoProvider).setStatus(visit.id, 'cancelled'),
                    success: 'Visit cancelled');
              }
            },
            child: const Text('Cancel'),
          ),
      ],
    );
  }
}
