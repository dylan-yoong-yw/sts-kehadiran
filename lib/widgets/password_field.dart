import 'package:flutter/material.dart';

/// A password field with a lock icon and its own show/hide toggle, styled
/// by the surrounding input decoration theme.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.enabled = true,
    this.textInputAction,
    this.autofillHints,
    this.onFieldSubmitted,
    this.validator,
    this.helper,
    this.toggleKey,
    this.showTooltip = 'Show password',
    this.hideTooltip = 'Hide password',
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onFieldSubmitted;
  final FormFieldValidator<String>? validator;

  /// Shown under the field until a validation error replaces it.
  final Widget? helper;

  /// Key for the show/hide button (used by tests).
  final Key? toggleKey;

  /// Tooltips (and screen reader labels) of the show/hide button. Name the
  /// field when a form has more than one password field.
  final String showTooltip;
  final String hideTooltip;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  /// The show/hide button stays tappable but is skipped by "next" and Tab,
  /// so the keyboard's next key moves on to the following field instead of
  /// parking focus on this button (where typing and backspace do nothing).
  final _toggleFocus = FocusNode(
    skipTraversal: true,
    debugLabel: 'Password visibility toggle',
  );

  @override
  void dispose() {
    _toggleFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    enabled: widget.enabled,
    style: Theme.of(context).textTheme.bodyLarge,
    obscureText: _obscure,
    textInputAction: widget.textInputAction,
    autofillHints: widget.autofillHints,
    onFieldSubmitted: widget.onFieldSubmitted,
    decoration: InputDecoration(
      labelText: widget.label,
      helper: widget.helper,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: IconButton(
          key: widget.toggleKey,
          focusNode: _toggleFocus,
          tooltip: _obscure ? widget.showTooltip : widget.hideTooltip,
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        ),
      ),
    ),
    validator: widget.validator,
  );
}
