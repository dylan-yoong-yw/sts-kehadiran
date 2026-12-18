import 'package:flutter/material.dart';

import 'gradient_button.dart';

/// A large full-width button with an icon, label and chevron, for the
/// menus that open a tab's pages (the Attendance hub and the Classes
/// tab's Student Management menu). The app's primary gradient style.
class HubButton extends StatelessWidget {
  const HubButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => GradientButton(
    minimumSize: const Size.fromHeight(72),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    borderRadius: 16,
    onPressed: onPressed,
    child: Row(
      children: [
        Icon(icon, size: 28),
        const SizedBox(width: 16),
        Expanded(child: Text(label)),
        const Icon(Icons.chevron_right_rounded),
      ],
    ),
  );
}
