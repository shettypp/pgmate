// =====================================================================
// ChatScreen – real-time chat between a student and an owner for one
// visit request. New messages arrive instantly via Supabase Realtime.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/utils/format.dart';
import '../../models/chat_message.dart';
import '../../widgets/common.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String requestId;
  const ChatScreen({super.key, required this.requestId});
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final ok = await runWithSnack(context, () => ref.read(chatRepoProvider).send(widget.requestId, text));
    if (ok) _text.clear();
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final request = ref.watch(requestProvider(widget.requestId)).value;
    final messages = ref.watch(messagesProvider(widget.requestId));
    final myId = ref.watch(uidProvider);
    final iAmStudent = request?.studentId == myId;
    final otherName = request == null ? 'Chat' : (iAmStudent ? '${request.pgName} (owner)' : request.studentName);
    final canSend = request?.canChat ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(otherName, style: const TextStyle(fontSize: 17)),
          if (request != null)
            Text('Visit: ${request.whenLabel}', style: Theme.of(context).textTheme.bodySmall),
        ]),
        actions: [
          if (request != null)
            IconButton(
              tooltip: 'Open PG',
              icon: const Icon(Icons.home_outlined),
              onPressed: () => context.push('/pg/${request.pgId}'),
            ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: AsyncView(
            value: messages,
            data: (list) {
              if (list.isEmpty) {
                return const EmptyView(
                  icon: Icons.chat_bubble_outline,
                  title: 'Say hello 👋',
                  message: 'Ask about timings, directions or anything about the PG.',
                );
              }
              // reverse: true → newest message at the bottom, auto-scrolls.
              final reversed = list.reversed.toList();
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: reversed.length,
                itemBuilder: (c, i) => _Bubble(message: reversed[i], mine: reversed[i].senderId == myId),
              );
            },
          ),
        ),
        // ---- input bar
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
            child: canSend
                ? Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(hintText: 'Type a message'),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
                  ])
                : const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Chat is closed for this request.', textAlign: TextAlign.center),
                  ),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  final bool mine;
  const _Bubble({required this.message, required this.mine});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: mine ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(message.body, style: TextStyle(color: mine ? scheme.onPrimary : scheme.onSurface)),
          const SizedBox(height: 2),
          Text(Fmt.time(message.createdAt),
              style: TextStyle(fontSize: 10, color: (mine ? scheme.onPrimary : scheme.onSurface).withValues(alpha: 0.7))),
        ]),
      ),
    );
  }
}
