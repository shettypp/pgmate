// =====================================================================
// NotificationsScreen – list of in-app notifications (live).
// Tapping one marks it read and opens the related screen.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/router.dart';
import '../../core/utils/format.dart';
import '../../widgets/common.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(notificationsProvider);
    final uid = ref.watch(uidProvider);
    final repo = ref.read(notificationRepoProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          // mark every notification as read (clears the bell badge)
          IconButton(
            tooltip: 'Mark all read',
            icon: const Icon(Icons.done_all),
            onPressed: () => runWithSnack(context, () => repo.markAllRead(uid)),
          ),
          IconButton(
            tooltip: 'Clear all',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              if (await confirm(context, 'Clear all notifications?', 'This cannot be undone.', yes: 'Clear') &&
                  context.mounted) {
                await runWithSnack(context, () => repo.clearAll(uid));
              }
            },
          ),
        ],
      ),
      body: AsyncView(
        value: list,
        onRetry: () => ref.invalidate(notificationsProvider),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyView(
              icon: Icons.notifications_none,
              title: 'You\'re all caught up',
              message: 'Visit updates, messages and deposit reports appear here instantly.',
            );
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (c, i) {
              final n = items[i];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: n.isRead
                      ? Theme.of(context).colorScheme.surfaceContainerHighest
                      : Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(_iconFor(n.link)),
                ),
                title: Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.normal : FontWeight.w700)),
                subtitle: Text('${n.body}\n${Fmt.ago(n.createdAt)}'),
                isThreeLine: true,
                // tap → mark read + open the related screen (chat / PG / visits)
                onTap: () {
                  if (!n.isRead) repo.markRead(n.id);
                  openNotificationLink(context, n.link);
                },
              );
            },
          );
        },
      ),
    );
  }

  /// Picks an icon from the notification's link type.
  IconData _iconFor(String? link) {
    if (link == null) return Icons.notifications;
    if (link.startsWith('chat:')) return Icons.chat_bubble_outline;
    if (link.startsWith('pg:')) return Icons.savings_outlined;
    return Icons.event_available;
  }
}
