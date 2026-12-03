// =====================================================================
// ProfileScreen (last tab for both roles) – view / edit profile, sign out.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/utils/format.dart';
import '../../models/app_user.dart';
import '../../models/reference_data.dart';
import '../../widgets/common.dart';
import '../../widgets/notification_bell.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), actions: const [NotificationBell()]),
      body: AsyncView(
        value: profile,
        onRetry: () => ref.invalidate(profileProvider),
        data: (user) {
          if (user == null) return const LoadingView();
          final theme = Theme.of(context);
          return ListView(padding: const EdgeInsets.all(16), children: [
            // ---- avatar with the first letter of the name
            Center(
              child: CircleAvatar(
                radius: 40,
                child: Text(user.name.isEmpty ? '?' : user.name[0].toUpperCase(),
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 12),
            Center(child: Text(user.name, style: theme.textTheme.titleLarge)),
            Center(child: Text(user.email, style: theme.textTheme.bodyMedium)),
            const SizedBox(height: 8),
            Center(child: Pill(user.isOwner ? 'PG Owner' : 'Student', color: theme.colorScheme.primary)),
            const SizedBox(height: 20),
            // ---- details card (students also see college + budget)
            Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: const Text('Phone'),
                  subtitle: Text(user.phone == null ? 'Not added' : '+91 ${user.phone}'),
                ),
                if (user.isStudent) ...[
                  ListTile(
                    leading: const Icon(Icons.school_outlined),
                    title: const Text('College'),
                    subtitle: Text(user.college ?? 'Not set'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: const Text('Monthly budget'),
                    subtitle: Text(user.budget == null ? 'Not set' : Fmt.rupees(user.budget!)),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _EditProfileSheet(user: user),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit profile'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/notifications'),
              icon: const Icon(Icons.notifications_outlined),
              label: const Text('Notifications'),
            ),
            const SizedBox(height: 8),
            // Signing out makes the router redirect to /login automatically.
            FilledButton.tonalIcon(
              onPressed: () async {
                if (await confirm(context, 'Sign out?', 'You can log in again any time.', yes: 'Sign out')) {
                  await ref.read(authRepoProvider).signOut();
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
            const SizedBox(height: 24),
            Text('PGMate v2 • Supabase backend • data is live',
                textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
          ]);
        },
      ),
    );
  }
}

/// Bottom sheet to edit name, phone and (students) college & budget.
class _EditProfileSheet extends ConsumerStatefulWidget {
  final AppUser user;
  const _EditProfileSheet({required this.user});
  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late final _phone = TextEditingController(text: widget.user.phone ?? '');
  late String? _college = widget.user.college;
  late double _budget = (widget.user.budget ?? 10000).toDouble();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save(List<College> colleges) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    College? c;
    for (final x in colleges) {
      if (x.name == _college) c = x;
    }
    final ok = await runWithSnack(
      context,
      () => ref.read(authRepoProvider).updateProfile(widget.user.id, {
        'name': _name.text.trim(),
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        if (widget.user.isStudent && c != null) ...{
          'college': c.name,
          'college_lat': c.lat,
          'college_lng': c.lng,
          'budget': _budget.round(),
        },
      }),
      success: 'Profile updated',
    );
    if (ok) ref.invalidate(profileProvider); // reload profile everywhere
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final colleges = ref.watch(collegesProvider).value ?? const <College>[];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Form(
          key: _form,
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
            Text('Edit profile', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              decoration: const InputDecoration(labelText: 'Phone', prefixText: '+91 '),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (widget.user.isOwner && t.isEmpty) return 'Owners need a phone number';
                if (t.isNotEmpty && !RegExp(r'^[6-9]\d{9}$').hasMatch(t)) return 'Enter a valid 10-digit number';
                return null;
              },
            ),
            if (widget.user.isStudent) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: colleges.any((c) => c.name == _college) ? _college : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'College'),
                items: [for (final c in colleges) DropdownMenuItem(value: c.name, child: Text(c.name))],
                onChanged: (v) => setState(() => _college = v),
              ),
              const SizedBox(height: 12),
              Text('Budget: ${Fmt.rupees(_budget)}'),
              Slider(
                value: _budget,
                min: 4000,
                max: 30000,
                divisions: 52,
                onChanged: (v) => setState(() => _budget = v),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : () => _save(colleges),
              child: const Text('Save'),
            ),
          ]),
        ),
      ),
    );
  }
}
