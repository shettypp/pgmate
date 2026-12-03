// =====================================================================
// Riverpod providers – the "glue" between screens and repositories.
//
//   Screen  ──ref.watch()──▶  Provider  ──calls──▶  Repository ──▶ Supabase
//
// • Provider        : creates an object once (repositories, services)
// • StreamProvider  : live data; the screen rebuilds on every change
// • FutureProvider  : one-time load (profile, reference data)
// • .family         : the same provider with a parameter (e.g. a PG id)
// • .autoDispose    : stops listening when no screen uses it any more
// =====================================================================
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/auth_repository.dart';
import '../data/chat_repository.dart';
import '../data/deposit_repository.dart';
import '../data/favourites_repository.dart';
import '../data/notification_repository.dart';
import '../data/pg_repository.dart';
import '../data/photo_repository.dart';
import '../data/reference_repository.dart';
import '../data/truth_repository.dart';
import '../data/visit_repository.dart';
import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/chat_message.dart';
import '../models/deposit_report.dart';
import '../models/pg_listing.dart';
import '../models/reference_data.dart';
import '../models/truth_test.dart';
import '../models/verified_photo.dart';
import '../models/visit_request.dart';
import '../services/location_service.dart';
import '../services/noise_service.dart';
import '../services/wifi_speed_service.dart';

// ------------------------------------------------------------ singletons

/// The Supabase client created in main.dart.
final supabaseProvider = Provider<SupabaseClient>((ref) => Supabase.instance.client);

final authRepoProvider = Provider((ref) => AuthRepository(ref.watch(supabaseProvider)));
final referenceRepoProvider = Provider((ref) => ReferenceRepository(ref.watch(supabaseProvider)));
final pgRepoProvider = Provider((ref) => PgRepository(ref.watch(supabaseProvider)));
final photoRepoProvider = Provider((ref) => PhotoRepository(ref.watch(supabaseProvider)));
final truthRepoProvider = Provider((ref) => TruthRepository(ref.watch(supabaseProvider)));
final visitRepoProvider = Provider((ref) => VisitRepository(ref.watch(supabaseProvider)));
final chatRepoProvider = Provider((ref) => ChatRepository(ref.watch(supabaseProvider)));
final depositRepoProvider = Provider((ref) => DepositRepository(ref.watch(supabaseProvider)));
final favouritesRepoProvider = Provider((ref) => FavouritesRepository(ref.watch(supabaseProvider)));
final notificationRepoProvider =
    Provider((ref) => NotificationRepository(ref.watch(supabaseProvider)));

final locationServiceProvider = Provider((ref) => LocationService());
final wifiServiceProvider = Provider((ref) => WifiSpeedService());
final noiseServiceProvider = Provider((ref) => NoiseService());

// ------------------------------------------------------------ auth & user

/// Logged-in Supabase user (null = logged out). Drives the router.
final authUserProvider = StreamProvider<User?>((ref) => ref.watch(authRepoProvider).authChanges());

/// Id of the logged-in user, or '' when logged out.
final uidProvider = Provider<String>(
    (ref) => ref.watch(authUserProvider.select((a) => a.value?.id ?? '')));
/// The logged-in user's profile row. Call `ref.invalidate(profileProvider)`
/// after editing the profile to reload it.
final profileProvider = FutureProvider<AppUser?>((ref) async {
  final uid = ref.watch(uidProvider);
  if (uid.isEmpty) return null;
  return ref.watch(authRepoProvider).fetchProfile(uid);
});

/// Any user's public profile (e.g. the owner's phone number for "Call").
final userProfileProvider = FutureProvider.autoDispose.family<AppUser?, String>(
    (ref, id) => ref.watch(authRepoProvider).fetchProfile(id));

// ------------------------------------------------------------ reference data

final localitiesProvider =
    FutureProvider<List<Locality>>((ref) => ref.watch(referenceRepoProvider).localities());
final collegesProvider =
    FutureProvider<List<College>>((ref) => ref.watch(referenceRepoProvider).colleges());

// ------------------------------------------------------------ PG listings

/// All active PGs (live). Search + Map filter this list on the phone.
final activePgsProvider =
    StreamProvider<List<PgListing>>((ref) => ref.watch(pgRepoProvider).streamActive());

/// One PG (live) – PG detail screen.
final pgProvider = StreamProvider.autoDispose
    .family<PgListing?, String>((ref, id) => ref.watch(pgRepoProvider).streamPg(id));

/// The owner's own PGs (live) – Owner dashboard.
final myPgsProvider = StreamProvider<List<PgListing>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid.isEmpty) return Stream.value(const []);
  return ref.watch(pgRepoProvider).streamOwnerPgs(uid);
});

final photosProvider = StreamProvider.autoDispose
    .family<List<VerifiedPhoto>, String>((ref, pgId) => ref.watch(photoRepoProvider).streamPhotos(pgId));
final wifiTestsProvider = StreamProvider.autoDispose
    .family<List<WifiTest>, String>((ref, pgId) => ref.watch(truthRepoProvider).streamWifi(pgId));
final noiseTestsProvider = StreamProvider.autoDispose
    .family<List<NoiseTest>, String>((ref, pgId) => ref.watch(truthRepoProvider).streamNoise(pgId));
final depositReportsProvider = StreamProvider.autoDispose.family<List<DepositReport>, String>(
    (ref, pgId) => ref.watch(depositRepoProvider).streamForPg(pgId));

// ------------------------------------------------------------ visits & chat

/// Student: all my visit requests (live).
final myVisitsProvider = StreamProvider<List<VisitRequest>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid.isEmpty) return Stream.value(const []);
  return ref.watch(visitRepoProvider).streamForStudent(uid);
});

/// Owner: all requests for my PGs (live).
final ownerRequestsProvider = StreamProvider<List<VisitRequest>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid.isEmpty) return Stream.value(const []);
  return ref.watch(visitRepoProvider).streamForOwner(uid);
});

/// Student: my active (not declined/cancelled) request for a given PG.
final myVisitForPgProvider = Provider.family<VisitRequest?, String>((ref, pgId) {
  final visits = ref.watch(myVisitsProvider).value ?? const [];
  for (final v in visits) {
    if (v.pgId == pgId && v.isActive) return v;
  }
  return null;
});

final requestProvider = StreamProvider.autoDispose
    .family<VisitRequest?, String>((ref, id) => ref.watch(visitRepoProvider).streamRequest(id));

final messagesProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, String>((ref, id) => ref.watch(chatRepoProvider).streamMessages(id));

// ------------------------------------------------------------ favourites & notifications

final favouriteIdsProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid.isEmpty) return Stream.value(const {});
  return ref.watch(favouritesRepoProvider).streamIds(uid);
});

final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid.isEmpty) return Stream.value(const []);
  return ref.watch(notificationRepoProvider).stream(uid);
});

/// Number shown on the bell icon.
final unreadCountProvider = Provider<int>((ref) =>
    (ref.watch(notificationsProvider).value ?? const []).where((n) => !n.isRead).length);
