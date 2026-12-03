// =====================================================================
// VisitCard – one visit request (used by both student and owner lists).
// The caller passes the action buttons that make sense for its role.
// =====================================================================
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/utils/format.dart';
import '../models/visit_request.dart';
import 'common.dart';

class VisitCard extends StatelessWidget {
  final VisitRequest visit;
  final String title; // PG name (student) or student name (owner)
  final String subtitle;
  final List<Widget> actions;
  final VoidCallback? onTap;

  const VisitCard({
    super.key,
    required this.visit,
    required this.title,
    required this.subtitle,
    this.actions = const [],
    this.onTap,
  });

  /// Colour for each status.
  static Color statusColor(String status) => switch (status) {
        'pending' => AppTheme.amber,
        'accepted' => AppTheme.green,
        'visited' => AppTheme.primary,
        'moved_in' => AppTheme.accent,
        _ => AppTheme.grey,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(title,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              Pill(visit.statusLabel, color: statusColor(visit.status)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.event, size: 16, color: theme.colorScheme.outline),
              const SizedBox(width: 6),
              Expanded(child: Text(visit.whenLabel, style: theme.textTheme.bodyMedium)),
            ]),
            const SizedBox(height: 4),
            Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
            if (visit.note != null) ...[
              const SizedBox(height: 6),
              Text('“${visit.note}”', style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
            const SizedBox(height: 4),
            Text('Requested ${Fmt.ago(visit.createdAt)}',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
          ]),
        ),
      ),
    );
  }
}
