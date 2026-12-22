import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/app_settings_controller.dart';

/// Wraps the app's own screens (the teacher and admin shells): while
/// [child] is shown, the app follows the user's light or dark choice.
/// Everything before it (login, sign-up, the account status screens) stays
/// light; see [AppSettingsController.themeMode].
class UserThemeScope extends StatefulWidget {
  const UserThemeScope({super.key, required this.child});

  final Widget child;

  @override
  State<UserThemeScope> createState() => _UserThemeScopeState();
}

class _UserThemeScopeState extends State<UserThemeScope> {
  AppSettingsController? _controller;
  ModalRoute<Object?>? _route;

  /// Runs while a page above this one opens or closes.
  Animation<double>? _covering;
  bool _entering = false;
  bool _entered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Null in tests that show a shell without the app's settings.
    _controller ??= Provider.of<AppSettingsController?>(context, listen: false);
    _route = ModalRoute.of(context);
    final covering = _route?.secondaryAnimation;
    if (covering != _covering) {
      _covering?.removeStatusListener(_onCoveringChanged);
      _covering = covering;
      covering?.addStatusListener(_onCoveringChanged);
    }
    _maybeEnter();
  }

  void _onCoveringChanged(AnimationStatus _) => _maybeEnter();

  /// Enters the app once nothing covers it, not even a page still sliding
  /// away: sign-up signs the new teacher in, and so builds the shell
  /// beneath it, before it closes.
  void _maybeEnter() {
    if (_entered || _entering) return;
    final route = _route;
    final uncovered =
        route == null ||
        (route.isCurrent && (route.secondaryAnimation?.isDismissed ?? true));
    if (!uncovered) return;
    _entering = true;
    // After this frame: a new theme rebuilds MaterialApp, which cannot
    // happen while the frame is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _entering = false;
      if (!mounted || _entered) return;
      _entered = true;
      _covering?.removeStatusListener(_onCoveringChanged);
      _controller?.enterApp();
    });
    // A frame may not be on its way, e.g. when a closing page has just
    // finished sliding away.
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _covering?.removeStatusListener(_onCoveringChanged);
    if (_entered) {
      final controller = _controller;
      // After this frame, for the same reason as entering.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => controller?.leaveApp(),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
