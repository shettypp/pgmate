// =====================================================================
// ChatMessage – one row of `messages` (real-time chat inside a request).
// =====================================================================
import '../core/utils/format.dart';

class ChatMessage {
  final String id;
  final String requestId;
  final String senderId;
  final String body;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.requestId,
    required this.senderId,
    required this.body,
    required this.createdAt,
  });

  factory ChatMessage.fromMap(Map<String, dynamic> m) => ChatMessage(
        id: m['id'] as String,
        requestId: m['request_id'] as String,
        senderId: m['sender_id'] as String,
        body: m['body'] as String,
        createdAt: parseTs(m['created_at']),
      );
}
