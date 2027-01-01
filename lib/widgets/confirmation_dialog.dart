import 'package:flutter/material.dart';

const Color kYesBlue = Color(0xFF1565C0); // Rich blue
const Color kNoRed = Color(0xFFD50000); // Striking red

Future<bool> showConfirmationDialog({
  required BuildContext context,
  required String title,
  required String message,
  String yesLabel = 'Yes',
  String noLabel = 'No',
  String? requiredConfirmationText,
  Widget? extraContent,
}) async {
  final controller = TextEditingController();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          final isInputValid =
              requiredConfirmationText == null ||
              controller.text.trim() == requiredConfirmationText;

          return AlertDialog(
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message),
                  if (extraContent != null) ...[
                    const SizedBox(height: 12),
                    extraContent,
                  ],
                  if (requiredConfirmationText != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Type "$requiredConfirmationText" to confirm:',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              // Striking red "No" button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kNoRed,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(noLabel),
              ),
              // Blue background / white text "Yes" button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kYesBlue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: kYesBlue.withValues(alpha: 0.4),
                  disabledForegroundColor: Colors.white70,
                ),
                onPressed: isInputValid
                    ? () => Navigator.of(ctx).pop(true)
                    : null,
                child: Text(yesLabel),
              ),
            ],
          );
        },
      );
    },
  );
  controller.dispose();
  return result ?? false;
}
