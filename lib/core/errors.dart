// =====================================================================
// Turns technical exceptions into short messages a user can understand.
// Database triggers raise readable messages (e.g. "You are 230 m away
// from this PG…"), so for those we simply show the message as-is.
// =====================================================================
import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// An error with a message that is safe to show in the UI.
class AppException implements Exception {
  final String message;
  const AppException(this.message);
  @override
  String toString() => message;
}

/// Converts any error into a friendly sentence for SnackBars / error views.
String friendlyError(Object error) {
  if (error is AppException) return error.message;
  if (error is AuthException) {
    final m = error.message.toLowerCase();
    if (m.contains('invalid login')) return 'Wrong email or password.';
    if (m.contains('email not confirmed')) {
      return 'Please confirm your email first (check your inbox), then log in.';
    }
    if (m.contains('already registered')) return 'This email already has an account. Please log in.';
    return error.message;
  }
  if (error is PostgrestException) {
    // 23505 = unique violation (e.g. a second active visit request)
    if (error.code == '23505') {
      if (error.message.contains('visit_one_active')) {
        return 'You already have an active visit request for this PG.';
      }
      if (error.message.contains('deposit_reports')) {
        return 'You have already submitted a deposit report for this PG.';
      }
      return 'This already exists.';
    }
    // 42501 = row-level-security / permission denied
    if (error.code == '42501') return 'You are not allowed to do this.';
    // P0001 = a message raised by one of our triggers → already readable
    return error.message;
  }
  if (error is StorageException) return 'Photo upload failed: ${error.message}';
  if (error is SocketException) {
    return 'No internet connection. Please check your network and retry.';
  }
  if (error is TimeoutException) return 'The request timed out. Check your connection and retry.';
  final text = error.toString();
  if (text.contains('SocketException') || text.contains('Failed host lookup')) {
    return 'No internet connection. Please check your network and retry.';
  }
  return text.replaceFirst('Exception: ', '');
}
