// =====================================================================
// Navigation (go_router) + automatic redirects based on login state:
//   not logged in            → /login
//   logged in, no role yet   → /role   (choose Student / Owner)
//   logged in with a role    → /home   (tabs depend on the role)
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../features/auth/login_screen.dart';
import '../features/auth/role_setup_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/chat/chat_screen.dart';
import '../features/deposit/deposit_report_form_screen.dart';
import '../features/home/home_shell.dart';
import '../features/live_camera/live_camera_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/owner/listing_form_screen.dart';
import '../features/owner/location_picker_screen.dart';
import '../features/pg_detail/pg_detail_screen.dart';
import '../features/truth_meter/noise_test_screen.dart';
import '../features/truth_meter/wifi_test_screen.dart';
import 'providers.dart';

/// Tells GoRouter to re-run `redirect` whenever auth or profile changes.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(authUserProvider, (_, _) => notifyListeners());
    ref.listen(profileProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _RouterRefresh(ref),
    redirect: (context, state) {
      final auth = ref.read(authUserProvider);
      final profile = ref.read(profileProvider);
      final loc = state.matchedLocation;
            debugPrint('[PGMate] redirect loc=$loc authLoading=${auth.isLoading} user=${auth.value?.id} profileLoading=${profile.isLoading} hasProfile=${profile.value != null} profileErr=${profile.error}');
      final onAuthPage = loc == '/login' || loc == '/signup';

      // Still checking the saved session → splash
      if (auth.isLoading) return loc == '/splash' ? null : '/splash';

      // Logged out → login / signup only
      if (auth.value == null) return onAuthPage ? null : '/login';

      // Logged in but profile not loaded yet (or failed) → splash.
      // (While a profile REFRESHES, `.value` keeps the old data, so editing
      //  your profile does not bounce you back to the splash screen.)
      final user = profile.value;
      if (user == null) return loc == '/splash' ? null : '/splash';

      // Role not chosen yet → role setup
      if (!user.hasRole) return loc == '/role' ? null : '/role';

      // Fully set up but sitting on an entry page → home
      if (onAuthPage || loc == '/role' || loc == '/splash') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (c, s) => const SplashScreen()),
      GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (c, s) => const SignupScreen()),
      GoRoute(path: '/role', builder: (c, s) => const RoleSetupScreen()),

      // Main app with bottom tabs. Optional ?tab=visits|requests|… selects a tab.
      GoRoute(
        path: '/home',
        builder: (c, s) => HomeShell(initialTab: s.uri.queryParameters['tab']),
      ),
      GoRoute(path: '/notifications', builder: (c, s) => const NotificationsScreen()),

      // PG detail + its verification features
      GoRoute(
        path: '/pg/:id',
        builder: (c, s) => PgDetailScreen(pgId: s.pathParameters['id']!),
        routes: [
          GoRoute(path: 'camera', builder: (c, s) => LiveCameraScreen(pgId: s.pathParameters['id']!)),
          GoRoute(path: 'wifi', builder: (c, s) => WifiTestScreen(pgId: s.pathParameters['id']!)),
          GoRoute(path: 'noise', builder: (c, s) => NoiseTestScreen(pgId: s.pathParameters['id']!)),
          GoRoute(
              path: 'deposit', builder: (c, s) => DepositReportFormScreen(pgId: s.pathParameters['id']!)),
          GoRoute(path: 'edit', builder: (c, s) => ListingFormScreen(pgId: s.pathParameters['id'])),
        ],
      ),

      // Owner: create a listing, pick its location on a map
      GoRoute(path: '/listing/new', builder: (c, s) => const ListingFormScreen()),
      GoRoute(
        path: '/pick-location',
        builder: (c, s) => LocationPickerScreen(initial: s.extra as LatLng?),
      ),

      // Real-time chat for one visit request
      GoRoute(path: '/chat/:id', builder: (c, s) => ChatScreen(requestId: s.pathParameters['id']!)),
    ],
    errorBuilder: (c, s) => Scaffold(
      appBar: AppBar(),
      body: Center(child: Text('Page not found: ${s.uri}')),
    ),
  );
});

/// Opens the screen a notification points to (see `link` in schema.sql).
void openNotificationLink(BuildContext context, String? link) {
  if (link == null) return;
  if (link.startsWith('chat:')) {
    context.push('/chat/${link.substring(5)}');
  } else if (link.startsWith('pg:')) {
    context.push('/pg/${link.substring(3)}');
  } else if (link == 'owner_requests') {
    context.go('/home?tab=requests');
  } else if (link == 'student_visits') {
    context.go('/home?tab=visits');
  }
}
