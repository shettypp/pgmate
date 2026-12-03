// =====================================================================
// AppNotification – one row of `notifications`.
// Rows are created by database triggers (new request, accepted, new
// message, deposit report …) and pushed to the phone in real time.
// =====================================================================
import '../core/utils/format.dart';

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String? link; // e.g. 'chat:<id>', 'pg:<id>', 'owner_requests'
  final bool isRead;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.link,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromMap(Map<String, dynamic> m) => AppNotification(
        id: m['id'] as String,
        title: m['title'] as String,
        body: m['body'] as String,
        link: m['link'] as String?,
        isRead: (m['is_read'] as bool?) ?? false,
        createdAt: parseTs(m['created_at']),
      );
}
