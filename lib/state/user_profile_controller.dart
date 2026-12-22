import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import '../services/profile_service.dart';

enum ProfileStatus {
  /// Waiting for the first read of `users/{uid}`.
  loading,

  /// The document exists; see [UserProfileController.profile].
  loaded,

  /// There is no `users/{uid}` document.
  missing,

  /// The document could not be read (e.g. offline or permission denied),
  /// or did not arrive within [UserProfileController.loadTimeout].
  error,
}

/// The signed-in user's profile, kept up to date from [ProfileService] and
/// shared with the screens through Provider.
class UserProfileController extends ChangeNotifier {
  UserProfileController({
    required this.service,
    required this.uid,
    this.loadTimeout = defaultLoadTimeout,
  }) {
    _listen();
  }

  /// How long the first read may take before it counts as an error, e.g.
  /// offline on a phone that has never loaded this profile. Generous, as
  /// the error signs a user who has just logged in back out.
  static const defaultLoadTimeout = Duration(seconds: 10);

  final ProfileService service;
  final String uid;
  final Duration loadTimeout;
  StreamSubscription<UserProfile?>? _subscription;
  Timer? _timeout;

  ProfileStatus _status = ProfileStatus.loading;
  ProfileStatus get status => _status;

  UserProfile? _profile;

  /// The latest profile; null unless [status] is [ProfileStatus.loaded].
  UserProfile? get profile => _profile;

  Object? _error;
  Object? get error => _error;

  void _listen() {
    _subscription?.cancel();
    _timeout?.cancel();
    // A profile that arrives later still replaces the error.
    _timeout = Timer(loadTimeout, () {
      if (_status != ProfileStatus.loading) return;
      debugPrint('Profile for $uid did not load within $loadTimeout');
      _error = TimeoutException('Profile did not load', loadTimeout);
      _status = ProfileStatus.error;
      notifyListeners();
    });
    _subscription = service
        .watchProfile(uid)
        .listen(
          (profile) {
            _timeout?.cancel();
            _profile = profile;
            _error = null;
            _status = profile == null
                ? ProfileStatus.missing
                : ProfileStatus.loaded;
            notifyListeners();
          },
          onError: (Object error) {
            _timeout?.cancel();
            debugPrint('Could not load profile for $uid: $error');
            _error = error;
            _status = ProfileStatus.error;
            notifyListeners();
          },
        );
  }

  /// Reads the profile again after an error.
  void retry() {
    _status = ProfileStatus.loading;
    _error = null;
    notifyListeners();
    _listen();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _timeout?.cancel();
    super.dispose();
  }
}
