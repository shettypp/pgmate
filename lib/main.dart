// =====================================================================
// PGMate – entry point.
// 1. Connects to Supabase (database + login + storage + realtime).
// 2. Starts the app inside a Riverpod ProviderScope (state management).
// 3. MaterialApp.router uses go_router for navigation (core/router.dart).
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config.dart';
import 'core/router.dart';
import 'core/theme.dart';

Future<void> main() async {
  // Needed before using plugins (Supabase stores the session on the phone).
  WidgetsFlutterBinding.ensureInitialized();

  // Show a clear setup message instead of crashing if keys are missing.
  if (!AppConfig.isConfigured) {
    runApp(const _SetupNeededApp());
    return;
  }

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseKey,
  );

  runApp(const ProviderScope(child: PgMateApp()));
}

/// Root widget of the app.
class PgMateApp extends ConsumerWidget {
  const PgMateApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'PGMate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system, // follows the phone's dark mode setting
      routerConfig: ref.watch(routerProvider),
    );
  }
}

/// Shown only when lib/core/config.dart still has placeholder keys.
class _SetupNeededApp extends StatelessWidget {
  const _SetupNeededApp();

  @override
  Widget build(BuildContext context) => const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Supabase is not configured.\n\n'
                'Open lib/core/config.dart and paste your Supabase Project URL '
                'and publishable key (see README → "Set up Supabase").',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
            ),
          ),
        ),
      );
}
