// =====================================================================
// RoleSetupScreen – shown once after sign-up.
//   Student → picks college (for distance), gender, monthly budget.
//   Owner   → gives a phone number students can call.
// The role cannot be changed later (enforced by a database trigger).
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../models/reference_data.dart';
import '../../widgets/common.dart';

class RoleSetupScreen extends ConsumerStatefulWidget {
  const RoleSetupScreen({super.key});
  @override
  ConsumerState<RoleSetupScreen> createState() => _RoleSetupScreenState();
}

class _RoleSetupScreenState extends ConsumerState<RoleSetupScreen> {
  final _form = GlobalKey<FormState>();
  String _role = 'student';
  College? _college;
  String _gender = 'male';
  double _budget = 10000;
  final _phone = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final uid = ref.read(uidProvider);
    final ok = await runWithSnack(context, () async {
      await ref.read(authRepoProvider).updateProfile(uid, {
        'role': _role,
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        if (_role == 'student') ...{
          'college': _college!.name,
          'college_lat': _college!.lat,
          'college_lng': _college!.lng,
          'gender': _gender,
          'budget': _budget.round(),
        },
      });
    });
    if (ok) ref.invalidate(profileProvider); // router then opens /home
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colleges = ref.watch(collegesProvider);
    final name = ref.watch(profileProvider).value?.firstName ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Set up your profile'),
        actions: [
          TextButton(onPressed: () => ref.read(authRepoProvider).signOut(), child: const Text('Sign out')),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text('Hi $name 👋  How will you use PGMate?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 16),
          // ---- role choice cards
          Row(children: [
            Expanded(
              child: _RoleCard(
                icon: Icons.school_outlined,
                title: 'Student',
                subtitle: 'Find a verified PG',
                selected: _role == 'student',
                onTap: () => setState(() => _role = 'student'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _RoleCard(
                icon: Icons.apartment_outlined,
                title: 'PG Owner',
                subtitle: 'List & manage PGs',
                selected: _role == 'owner',
                onTap: () => setState(() => _role = 'owner'),
              ),
            ),
          ]),
          const SizedBox(height: 24),

          if (_role == 'student') ...[
            // ---- college (real list from the database)
            colleges.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(collegesProvider)),
              data: (list) => DropdownButtonFormField<College>(
                initialValue: _college,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Your college', prefixIcon: Icon(Icons.school)),
                items: [for (final c in list) DropdownMenuItem(value: c, child: Text(c.name))],
                onChanged: (c) => setState(() => _college = c),
                validator: (c) => c == null ? 'Select your college' : null,
              ),
            ),
            const SizedBox(height: 16),
            Text('Gender (to show suitable PGs)', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'male', label: Text('Male')),
                ButtonSegment(value: 'female', label: Text('Female')),
                ButtonSegment(value: 'other', label: Text('Other')),
              ],
              selected: {_gender},
              onSelectionChanged: (s) => setState(() => _gender = s.first),
            ),
            const SizedBox(height: 20),
            Text('Monthly budget: ₹${_budget.round()}', style: theme.textTheme.labelLarge),
            Slider(
              value: _budget,
              min: 4000,
              max: 30000,
              divisions: 52,
              label: '₹${_budget.round()}',
              onChanged: (v) => setState(() => _budget = v),
            ),
          ],

          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            decoration: InputDecoration(
              labelText: _role == 'owner' ? 'Phone number (students will call this)' : 'Phone number (optional)',
              prefixIcon: const Icon(Icons.phone_outlined),
              prefixText: '+91 ',
            ),
            validator: (v) {
              final t = v?.trim() ?? '';
              if (_role == 'owner' && t.isEmpty) return 'Owners must add a phone number';
              if (t.isNotEmpty && !RegExp(r'^[6-9]\d{9}$').hasMatch(t)) return 'Enter a valid 10-digit mobile number';
              return null;
            },
          ),
          const SizedBox(height: 8),
          Text('Note: your role cannot be changed later.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Continue'),
          ),
        ]),
      ),
    );
  }
}

/// Big tappable card for choosing Student / Owner.
class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: selected ? scheme.primaryContainer : scheme.surfaceContainerHighest,
          border: Border.all(color: selected ? scheme.primary : Colors.transparent, width: 2),
        ),
        child: Column(children: [
          Icon(icon, size: 36, color: selected ? scheme.primary : scheme.outline),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          Text(subtitle, style: TextStyle(color: scheme.outline, fontSize: 12), textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}
