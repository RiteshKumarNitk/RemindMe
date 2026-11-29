import 'package:flutter/material.dart';

import 'ui.dart';

/// Full-width banner asking the user to grant a permission. Only rendered
/// when [show] is true.
class PermissionBanner extends StatelessWidget {
  const PermissionBanner({
    super.key,
    required this.show,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onPressed,
    this.icon = Icons.notifications_active_rounded,
  });

  final bool show;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    if (!show) return const SizedBox.shrink();
    return InfoBanner(
      icon: icon,
      title: title,
      body: subtitle,
      tone: BannerTone.warning,
      actionLabel: buttonLabel,
      onAction: onPressed,
    );
  }
}
