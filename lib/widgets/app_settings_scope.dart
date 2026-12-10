import 'package:flutter/material.dart';

import '../models/app_settings.dart';

/// Applies [settings] below `MaterialApp` (its `builder`):
///
/// * the text size, on top of the phone's own text size, so every screen
///   grows or shrinks together;
/// * a light, dark or read mode change reaches every screen at once,
///   including widgets that use `AppColors` without the theme, and pages
///   opened on top (e.g. this Accessibility page itself).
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
    return MediaQuery(
      data: media.copyWith(
        textScaler: TextScaler.linear(system * widget.settings.textScale),
      ),
      child: widget.child,
    );
  }
}
