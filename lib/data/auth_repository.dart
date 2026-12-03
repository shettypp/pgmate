// =====================================================================
// AuthRepository – sign up / log in / log out and the user's profile.
// Only repositories talk to Supabase; screens never call it directly.
// =====================================================================
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';

class AuthRepository {
  final SupabaseClient _db;
  AuthRepository(this._db);

  /// The logged-in Supabase user (null when logged out).
  User? get currentUser => _db.auth.currentUser;

  /// Emits the current user now, and again on every login / logout.
  Stream<User?> authChanges() async* {
    yield _db.auth.currentUser;
    yield* _db.auth.onAuthStateChange.map((state) => state.session?.user);
  }

  /// Logs in with email + password.
  Future<void> signIn({required String email, required String password}) async {
    await _db.auth.signInWithPassword(email: email.trim(), password: password);
  }

  /// Creates an account. The `name` is stored in user metadata and copied
  /// into the `profiles` table by the `on_auth_user_created` trigger.
  ///
  /// Returns `true` if the user is logged in straight away, or `false` if
  /// Supabase wants them to confirm their email first.
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim()},
    );
    return res.session != null;
  }

  /// Sends a password-reset email.
  Future<void> resetPassword(String email) =>
      _db.auth.resetPasswordForEmail(email.trim());

  Future<void> signOut() => _db.auth.signOut();
  /// Reads the profile row of [userId] (null if it does not exist yet).
  /// Retries once if the first request hangs (common on a cold start
  /// while the saved session is still being restored).
  Future<AppUser?> fetchProfile(String userId) async {
    // ignore: avoid_print
    print('[PGMate] fetchProfile start $userId');
    Future<Map<String, dynamic>?> query(int seconds) => _db
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle()
        .timeout(Duration(seconds: seconds));

    Map<String, dynamic>? row;
    try {
      row = await query(6);
    } on TimeoutException {
      row = await query(12); // second try; if this also times out, the splash shows Retry
    }
     // ignore: avoid_print
    print('[PGMate] fetchProfile done, found=${row != null}');
    return row == null ? null : AppUser.fromMap(row);
  }

  /// Updates columns of the logged-in user's profile.
  /// Example: `updateProfile(uid, {'phone': '98xxxxxx'})`.
  Future<void> updateProfile(String userId, Map<String, dynamic> values) async {
    await _db.from('profiles').update(values).eq('id', userId);
  }
}
