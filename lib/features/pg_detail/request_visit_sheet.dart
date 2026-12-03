// =====================================================================
// RequestVisitSheet – student picks a date + time slot to visit a PG.
// On submit a row is inserted in `visit_requests`; a database trigger
// notifies the owner instantly.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/providers.dart';
import '../../core/utils/format.dart';
import '../../models/pg_listing.dart';
import '../../widgets/common.dart';

class RequestVisitSheet extends ConsumerStatefulWidget {
  final PgListing pg;
  const RequestVisitSheet({super.key, required this.pg});

  @override
  ConsumerState<RequestVisitSheet> createState() => _RequestVisitSheetState();
}

class _RequestVisitSheetState extends ConsumerState<RequestVisitSheet> {
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String _slot = AppConfig.timeSlots.first;
  final _note = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final ok = await runWithSnack(
      context,
      () => ref.read(visitRepoProvider).create(
            pgId: widget.pg.id,
            date: _date,
            timeSlot: _slot,
            note: _note.text,
          ),
      success: 'Request sent! The owner has been notified.',
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // Push the sheet above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Visit ${widget.pg.name}', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month),
              title: Text(Fmt.date(_date)),
              subtitle: const Text('Tap to change date'),
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            Text('Time slot', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in AppConfig.timeSlots)
                ChoiceChip(label: Text(s), selected: _slot == s, onSelected: (_) => setState(() => _slot = s)),
            ]),
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Message to owner (optional)'),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _sending ? null : _send,
                child: _sending
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Send request'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
