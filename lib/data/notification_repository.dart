// =====================================================================
// NotificationRepository – in-app notifications created by database
// triggers and delivered live through Supabase Realtime.
// =====================================================================
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_notification.dart';

class NotificationRepository {
  final SupabaseClient _db;
  NotificationRepository(this._db);

  /// Latest 50 notifications of the user, newest first.
  Stream<List<AppNotification>> stream(String userId) => _db
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', userId)
      .order('created_at')
      .limit(50)
      .map((rows) => rows.map(AppNotification.fromMap).toList());

  Future<void> markRead(String id) async {
    await _db.from('notifications').update({'is_read': true}).eq('id', id);
  }

  Future<void> markAllRead(String userId) async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  Future<void> clearAll(String userId) async {
    await _db.from('notifications').delete().eq('user_id', userId);
  }
}
