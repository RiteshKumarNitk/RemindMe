import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/dose_status.dart';

/// Icon + colour used for a dose status.
(IconData, Color) statusVisual(ThemeData theme, DoseStatus status) {
  final (icon, color, _) = statusPalette(theme, status);
  return (icon, color);
}

/// Icon, foreground and soft background for a dose status.
(IconData, Color, Color) statusPalette(ThemeData theme, DoseStatus status) {
  switch (status) {
    case DoseStatus.taken:
      return (
        Icons.check_circle_rounded,
        theme.successColor,
        theme.successContainer,
      );
    case DoseStatus.skipped:
      return (
        Icons.remove_circle_rounded,
        theme.skippedColor,
        theme.skippedContainer,
      );
    case DoseStatus.missed:
      return (Icons.cancel_rounded, theme.missedColor, theme.missedContainer);
    case DoseStatus.pending:
      return (
        Icons.schedule_rounded,
        theme.pendingColor,
        theme.pendingContainer,
      );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, required this.label});

  final DoseStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color, bg) = statusPalette(theme, status);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
