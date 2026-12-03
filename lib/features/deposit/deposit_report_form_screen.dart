// =====================================================================
// DepositReportFormScreen – Novelty feature 3: tenant reports how much
// deposit came back and how long it took. Only allowed for students whose
// visit request is "moved_in" (checked again by RLS on the server).
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/utils/format.dart';
import '../../models/pg_listing.dart';
import '../../widgets/common.dart';

class DepositReportFormScreen extends ConsumerWidget {
  final String pgId;
  const DepositReportFormScreen({super.key, required this.pgId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visit = ref.watch(myVisitForPgProvider(pgId));
    return Scaffold(
      appBar: AppBar(title: const Text('Deposit refund report')),
      body: AsyncView(
        value: ref.watch(pgProvider(pgId)),
        data: (pg) {
          if (pg == null) return const EmptyView(icon: Icons.error_outline, title: 'PG not found');
          if (visit == null || !visit.canReportDeposit) {
            return const EmptyView(
              icon: Icons.lock_outline,
              title: 'Only tenants can report',
              message: 'The owner must mark your visit as “Moved in” before you can submit a deposit report.',
            );
          }
          return _DepositForm(pg: pg);
        },
      ),
    );
  }
}

class _DepositForm extends ConsumerStatefulWidget {
  final PgListing pg;
  const _DepositForm({required this.pg});
  @override
  ConsumerState<_DepositForm> createState() => _DepositFormState();
}

class _DepositFormState extends ConsumerState<_DepositForm> {
  final _form = GlobalKey<FormState>();
  late final _paid = TextEditingController(text: '${widget.pg.deposit}');
  final _returned = TextEditingController();
  final _days = TextEditingController();
  final _reason = TextEditingController();
  final _comment = TextEditingController();
  DateTime? _from;
  DateTime? _to;
  bool _stillWaiting = false;
  bool _explained = true;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_paid, _returned, _days, _reason, _comment]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(bool from) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: (from ? _from : _to) ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
    );
    if (d != null) setState(() => from ? _from = d : _to = d);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_from == null || _to == null) {
      showSnack(context, 'Select your stay dates.', error: true);
      return;
    }
    if (_to!.isBefore(_from!)) {
      showSnack(context, '“Moved out” must be after “Moved in”.', error: true);
      return;
    }
    setState(() => _saving = true);
    final ok = await runWithSnack(
      context,
      () => ref.read(depositRepoProvider).submit(
            pgId: widget.pg.id,
            depositPaid: int.parse(_paid.text),
            amountReturned: _stillWaiting ? 0 : int.parse(_returned.text),
            daysToRefund: _stillWaiting ? null : int.parse(_days.text),
            stayedFrom: _from!,
            stayedTo: _to!,
            deductionsExplained: _explained,
            deductionsReason: _reason.text,
            comment: _comment.text,
          ),
      success: 'Thank you! Your report helps the next student.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final digitsOnly = [FilteringTextInputFormatter.digitsOnly];
    return Form(
      key: _form,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.pg.name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        const Text('Your name is never shown – reports appear as “Verified tenant”.'),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => _pickDate(true),
              child: Text(_from == null ? 'Moved in' : Fmt.date(_from!)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              onPressed: () => _pickDate(false),
              child: Text(_to == null ? 'Moved out' : Fmt.date(_to!)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        TextFormField(
          controller: _paid,
          keyboardType: TextInputType.number,
          inputFormatters: digitsOnly,
          decoration: const InputDecoration(labelText: 'Deposit paid (₹)'),
          validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Enter the deposit you paid' : null,
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Still waiting for the refund'),
          value: _stillWaiting,
          onChanged: (v) => setState(() => _stillWaiting = v),
        ),
        if (!_stillWaiting) ...[
          TextFormField(
            controller: _returned,
            keyboardType: TextInputType.number,
            inputFormatters: digitsOnly,
            decoration: const InputDecoration(labelText: 'Amount returned (₹)'),
            validator: (v) {
              final r = int.tryParse(v ?? '');
              final p = int.tryParse(_paid.text) ?? 0;
              if (r == null) return 'Enter the amount you got back';
              if (r > p) return 'Cannot be more than the deposit';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _days,
            keyboardType: TextInputType.number,
            inputFormatters: digitsOnly,
            decoration: const InputDecoration(labelText: 'Days taken to refund after moving out'),
            validator: (v) => int.tryParse(v ?? '') == null ? 'Enter number of days' : null,
          ),
        ],
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Deductions were explained to me'),
          value: _explained,
          onChanged: (v) => setState(() => _explained = v),
        ),
        TextFormField(
          controller: _reason,
          decoration: const InputDecoration(labelText: 'Reason for deductions (optional)'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _comment,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'Advice for the next student (optional)'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Submit report'),
        ),
      ]),
    );
  }
}
