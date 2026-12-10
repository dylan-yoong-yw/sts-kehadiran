import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../services/auth_service.dart';
import '../services/settings_service.dart';

/// The signed-in user's [AppSettings], applied to the whole app by
/// `MyApp`. Follows sign-in and sign-out itself: a signed-out app (the
/// login screen) always uses [AppSettings.defaults], and each account gets
/// its own settings back on sign-in.
class AppSettingsController extends ChangeNotifier {
  AppSettingsController({required this.auth, required this.service}) {
    _follow(auth.currentUser?.uid);
    _authSubscription = auth.authStateChanges().listen(
      (user) => _follow(user?.uid),
    );
  }

  final AuthService auth;
  final SettingsService service;

  StreamSubscription<Object?>? _authSubscription;
  StreamSubscription<AppSettings>? _settingsSubscription;
  String? _uid;

  AppSettings _saved = AppSettings.defaults;
  AppSettings? _preview;

  /// The settings in use: a preview while the text size slider is dragged,
  /// else the saved settings.
  AppSettings get settings => _preview ?? _saved;

  void _follow(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _settingsSubscription?.cancel();
    _settingsSubscription = null;
    _preview = null;
    _saved = AppSettings.defaults;
    notifyListeners();
    if (uid == null) return;
    _settingsSubscription = service.watchSettings(uid).listen(
      (settings) {
        if (settings == _saved) return;
        _saved = settings;
        notifyListeners();
      },
      // Settings that cannot be read keep the defaults; the app still
      // works.
      onError: (Object error) =>
          debugPrint('Could not load settings for $uid: $error'),
    );
  }

  /// Shows [settings] without saving them, e.g. while a slider is dragged.
  void preview(AppSettings settings) {
    _preview = settings;
    notifyListeners();
  }

  /// Applies and saves [settings]. Returns false, with the previous
  /// settings back in use, when they could not be saved.
  Future<bool> save(AppSettings settings) async {
    final uid = _uid;
    final before = _saved;
    _preview = null;
    _saved = settings;
    notifyListeners();
    if (uid == null) return true;
    try {
      await service.saveSettings(uid, settings);
      return true;
    } catch (error) {
      debugPrint('Could not save settings for $uid: $error');
      if (_uid == uid) {
        _saved = before;
        notifyListeners();
      }
      return false;
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _settingsSubscription?.cancel();
    super.dispose();
  }
}
