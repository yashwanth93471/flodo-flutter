import 'package:flutter/material.dart';

import '../models/task.dart';

/// A single task card used in the task list.
///
/// When the task is blocked by an incomplete blocker, the card
/// is visually greyed out and interactions are disabled.
class TaskCard extends StatelessWidget {
  final Task task;
  final String? searchQuery;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const TaskCard({
    super.key,
    required this.task,
    this.searchQuery,
    this.onTap,
    this.onDelete,
  });

  /// A task is effectively blocked when it has a blocker that is NOT done.
  bool get _isBlocked =>
      task.blocker != null && task.blocker!.status != TaskStatus.done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: _isBlocked ? 0.55 : 1.0,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: _isBlocked
                ? colorScheme.outlineVariant.withValues(alpha: 0.3)
                : colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isBlocked ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Top row: title + status chip ──
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Leading status indicator dot
                    Padding(
                      padding: const EdgeInsets.only(top: 5, right: 10),
                      child: _StatusDot(status: task.status),
                    ),
                    Expanded(
                      child: _buildHighlightedTitle(theme, colorScheme),
                    ),
                    const SizedBox(width: 10),
                    _StatusChip(status: task.status),
                  ],
                ),

                // ── Description ──
                if (task.description != null &&
                    task.description!.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 22),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        task.description!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // ── Bottom row: metadata ──
                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: Row(
                    children: [
                      // Due date
                      if (task.dueDate != null) ...[
                        _MetadataPill(
                          icon: Icons.schedule_rounded,
                          label: task.dueDate!,
                          color: colorScheme.onSurfaceVariant,
                          bgColor: colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.4),
                        ),
                        const SizedBox(width: 8),
                      ],

                      // Blocked badge
                      if (_isBlocked)
                        _MetadataPill(
                          icon: Icons.lock_rounded,
                          label: task.blocker!.title,
                          color: colorScheme.error,
                          bgColor: colorScheme.errorContainer.withValues(alpha: 0.3),
                        ),

                      const Spacer(),

                      // Delete button
                      if (!_isBlocked && onDelete != null)
                        SizedBox(
                          height: 30,
                          width: 30,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: Icon(Icons.delete_outline_rounded,
                                size: 18,
                                color: colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.6)),
                            onPressed: onDelete,
                            tooltip: 'Delete task',
                            style: IconButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Highlighted Title ──────────────────────────────────────────

  Widget _buildHighlightedTitle(ThemeData theme, ColorScheme colorScheme) {
    final baseStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      decoration: task.status == TaskStatus.done
          ? TextDecoration.lineThrough
          : null,
      decorationColor: colorScheme.onSurfaceVariant,
    );

    final query = searchQuery?.trim();
    if (query == null || query.isEmpty) {
      return Text(
        task.title,
        style: baseStyle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    final spans = <TextSpan>[];
    final lowerTitle = task.title.toLowerCase();
    final lowerQuery = query.toLowerCase();
    int start = 0;

    while (start < task.title.length) {
      final matchIndex = lowerTitle.indexOf(lowerQuery, start);
      if (matchIndex == -1) {
        spans.add(TextSpan(text: task.title.substring(start)));
        break;
      }
      if (matchIndex > start) {
        spans.add(TextSpan(text: task.title.substring(start, matchIndex)));
      }
      spans.add(TextSpan(
        text: task.title.substring(matchIndex, matchIndex + query.length),
        style: TextStyle(
          backgroundColor: colorScheme.primaryContainer,
          color: colorScheme.onPrimaryContainer,
        ),
      ));
      start = matchIndex + query.length;
    }

    return RichText(
      text: TextSpan(style: baseStyle, children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

// ── Status Dot (leading indicator) ───────────────────────────────

class _StatusDot extends StatelessWidget {
  final TaskStatus status;
  const _StatusDot({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      TaskStatus.todo => Colors.grey.shade400,
      TaskStatus.inProgress => const Color(0xFFF59E0B),
      TaskStatus.done => const Color(0xFF10B981),
    };

    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

// ── Status Chip ──────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  final TaskStatus status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (status) {
      TaskStatus.todo => (
          Colors.grey.shade100,
          Colors.grey.shade600,
          Icons.radio_button_unchecked_rounded,
        ),
      TaskStatus.inProgress => (
          const Color(0xFFFEF3C7),
          const Color(0xFFB45309),
          Icons.timelapse_rounded,
        ),
      TaskStatus.done => (
          const Color(0xFFD1FAE5),
          const Color(0xFF065F46),
          Icons.check_circle_outline_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            status.value,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Metadata Pill ────────────────────────────────────────────────

class _MetadataPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;

  const _MetadataPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
