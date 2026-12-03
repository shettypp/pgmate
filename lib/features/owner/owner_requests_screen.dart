// =====================================================================
// OwnerRequestsScreen (Owner tab 2) – visit requests from students.
// Tabs: New · Upcoming · Past. Each status change notifies the student.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../models/visit_request.dart';
import '../../widgets/common.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/visit_card.dart';

class OwnerRequestsScreen extends ConsumerWidget {
  const OwnerRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(ownerRequestsProvider);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Visit requests'),
          actions: const [NotificationBell()],
          bottom: const TabBar(tabs: [Tab(text: 'New'), Tab(text: 'Upcoming'), Tab(text: 'Past')]),
        ),
        body: AsyncView(
          value: requests,
          onRetry: () => ref.invalidate(ownerRequestsProvider),
          data: (all) => TabBarView(children: [
            _RequestList(list: all.where((r) => r.isPending).toList(), empty: 'No new requests'),
            _RequestList(list: all.where((r) => r.isAccepted).toList(), empty: 'No upcoming visits'),
            _RequestList(
                list: all.where((r) => r.isVisited || r.isMovedIn || r.isClosed).toList(),
                empty: 'No past visits'),
          ]),
        ),
      ),
    );
  }
}

class _RequestList extends ConsumerWidget {
  final List<VisitRequest> list;
  final String empty;
  const _RequestList({required this.list, required this.empty});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (list.isEmpty) {
      return EmptyView(
        icon: Icons.inbox_outlined,
        title: empty,
        message: 'Requests appear here instantly when a student books a visit.',
      );
    }

    // Changes status; the database trigger notifies the student.
    Future<void> set(VisitRequest r, String status, String msg) =>
        runWithSnack(context, () => ref.read(visitRepoProvider).setStatus(r.id, status), success: msg);

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (c, i) {
        final r = list[i];
        return VisitCard(
          visit: r,
          title: r.studentName,
          subtitle: 'For ${r.pgName}',
          onTap: () => context.push('/pg/${r.pgId}'),
          actions: [
            if (r.isPending) ...[
              FilledButton(onPressed: () => set(r, 'accepted', 'Visit accepted – student notified'), child: const Text('Accept')),
              OutlinedButton(onPressed: () => set(r, 'declined', 'Request declined'), child: const Text('Decline')),
            ],
            if (r.isAccepted)
              FilledButton.tonal(onPressed: () => set(r, 'visited', 'Marked as visited'), child: const Text('Mark visited')),
            if (r.isAccepted || r.isVisited)
              OutlinedButton(
                onPressed: () async {
                  if (await confirm(context, 'Mark as moved in?',
                          '${r.studentName} becomes a tenant and can later submit a deposit report.',
                          yes: 'Moved in') &&
                      context.mounted) {
                    await set(r, 'moved_in', '${r.studentName} is now a tenant');
                  }
                },
                child: const Text('Moved in'),
              ),
            if (r.canChat)
              IconButton.filledTonal(
                tooltip: 'Chat',
                onPressed: () => context.push('/chat/${r.id}'),
                icon: const Icon(Icons.chat_bubble_outline),
              ),
          ],
        );
      },
    );
  }
}
