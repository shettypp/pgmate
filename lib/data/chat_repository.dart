// =====================================================================
// ChatRepository – real-time chat messages for one visit request.
// RLS makes sure only the student and owner of that request can read or
// send, and only after the owner accepted the visit.
// =====================================================================
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';

class ChatRepository {
  final SupabaseClient _db;
  ChatRepository(this._db);

  /// Messages oldest → newest; new ones arrive live via Realtime.
  Stream<List<ChatMessage>> streamMessages(String requestId) => _db
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('request_id', requestId)
      .order('created_at', ascending: true)
      .map((rows) => rows.map(ChatMessage.fromMap).toList());

  Future<void> send(String requestId, String text) async {
    await _db.from('messages').insert({'request_id': requestId, 'body': text.trim()});
  }
}
