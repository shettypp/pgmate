// =====================================================================
// SplashScreen – shown while the saved login and profile are loading.
// If the profile cannot be loaded it explains why and offers Retry.
//
// Cold-start fix: instead of relying only on the router being notified,
// the splash checks every 400 ms whether login + profile are ready and
// navigates by itself. If the profile is still "loading" after 8 s, it
// re-requests it once.
// =====================================================================
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../core/providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _timer;
  int _ticks = 0;
  bool _retried = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 400), (_) => _check());
  }

  void _check() {
    if (!mounted || _left) return;
    _ticks++;

    final auth = ref.read(authUserProvider);
    final profile = ref.read(profileProvider);
    final user = profile.value;

    debugPrint('[PGMate] splash tick=$_ticks authLoading=${auth.isLoading} '
        'user=${auth.value?.id} profileLoading=${profile.isLoading} hasProfile=${user != null}');

    // Logged in and profile ready → leave the splash.
    if (auth.value != null && user != null) {
      _left = true;
      _timer?.cancel();
      context.go(user.hasRole ? '/home' : '/role');
      return;
    }

    // Logged out → login screen.
    if (!auth.isLoading && auth.value == null) {
      _left = true;
      _timer?.cancel();
      context.go('/login');
      return;
    }

    // Profile stuck in "loading" for ~8 s → ask for it again once.
    if (!_retried && _ticks >= 3 && profile.isLoading) {
      _retried = true;
      debugPrint('[PGMate] splash: profile still loading, re-requesting');
      ref.invalidate(profileProvider);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final loggedIn = ref.watch(authUserProvider).value != null;

    // Problem: logged in, but the profile failed or does not exist.
    final problem = loggedIn && !profile.isLoading && (profile.hasError || profile.value == null);

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.home_work_rounded, size: 72, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text('PGMate',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('PGs verified by real residents\' phones'),
            const SizedBox(height: 32),
            if (!problem) ...[
              const CircularProgressIndicator(),
              if (loggedIn) ...[
                const SizedBox(height: 24),
                TextButton(
                  onPressed: () => ref.read(authRepoProvider).signOut(),
                  child: const Text('Stuck? Sign out'),
                ),
              ],
            ] else ...[
              Text(
                profile.hasError
                    ? friendlyError(profile.error!)
                    : 'Your profile was not found. Make sure supabase/schema.sql was run, '
                        'then sign up again.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => ref.invalidate(profileProvider),
                child: const Text('Retry'),
              ),
              TextButton(
                onPressed: () => ref.read(authRepoProvider).signOut(),
                child: const Text('Sign out'),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}