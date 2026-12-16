import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Displays a phone number that copies itself when tapped.
class CopyablePhoneText extends StatelessWidget {
  const CopyablePhoneText({super.key, required this.phone, this.onCopied});

  final String phone;
  final VoidCallback? onCopied;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$phone, tap to copy phone number',
    child: ExcludeSemantics(
      child: InkWell(
        key: const Key('copyable-phone-number'),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: phone));
          if (!context.mounted) return;
          if (onCopied case final onCopied?) {
            onCopied();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Emergency phone copied.')),
            );
          }
        },
        child: Text(
          phone,
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    ),
  );
}
