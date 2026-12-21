import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../models/app_settings.dart';

/// Applies [settings] below `MaterialApp` (its `builder`):
///
/// * the text size, on top of the phone's own text size, so every screen
///   grows or shrinks together;
/// * a light or dark mode change reaches every screen at once, including
///   widgets that use `AppColors` without the theme, and pages opened on
///   top (e.g. this Accessibility page itself). In System mode that
///   happens when the phone itself switches between light and dark;
/// * the phone's status and navigation bars follow the palette.
class AppSettingsScope extends StatefulWidget {
  const AppSettingsScope({
    super.key,
    required this.settings,
    required this.child,
  });

  final AppSettings settings;
  final Widget child;

  @override
  State<AppSettingsScope> createState() => _AppSettingsScopeState();
}

class _AppSettingsScopeState extends State<AppSettingsScope> {
  Brightness? _brightness;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The palette in use changed without a new setting: System mode, and
    // the phone switched between light and dark.
    final brightness = Theme.of(context).brightness;
    if (_brightness != null && brightness != _brightness) {
      _rebuildEverything();
    }
    _brightness = brightness;
  }

  @override
  void didUpdateWidget(AppSettingsScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.themeMode != widget.settings.themeMode) {
      _rebuildEverything();
    }
  }

  /// Rebuilds every widget below, so each reads the new palette.
  void _rebuildEverything() {
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The phone's own size, e.g. 1.3, times the app's setting.
    final system = media.textScaler.scale(100) / 100;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: MediaQuery(
        data: media.copyWith(
          textScaler: TextScaler.linear(system * widget.settings.textScale),
        ),
        child: widget.child,
      ),
    );
  }
}
