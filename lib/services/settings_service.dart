import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_settings.dart';

/// Reads and saves each user's [AppSettings]. Screens depend on this
/// interface so widget tests and sample mode can use
/// [InMemorySettingsService] instead of Firestore.
abstract class SettingsService {
  /// Emits the user's settings, and again whenever they change (for example
  /// from another device). Emits [AppSettings.defaults] when none are saved.
  Stream<AppSettings> watchSettings(String uid);

  /// Saves [settings] for [uid]. Completes once saved; throws when the
  /// save is refused (e.g. offline for too long or not signed in).
  Future<void> saveSettings(String uid, AppSettings settings);
}

/// Settings in Firestore at `users/{uid}/settings/app`. Only the user can
/// read or write their own (firestore.rules).
class FirestoreSettingsService implements SettingsService {
  FirestoreSettingsService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid).collection('settings').doc('app');

  @override
  Stream<AppSettings> watchSettings(String uid) =>
      _doc(uid)
          .snapshots()
          .map((snapshot) => AppSettings.fromMap(snapshot.data()))
          .distinct();

  @override
  Future<void> saveSettings(String uid, AppSettings settings) => _doc(uid)
      .set({...settings.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
}

/// Settings kept in memory while the app runs: sample mode
/// (`USE_FIRESTORE` off) and tests.
class InMemorySettingsService implements SettingsService {
  InMemorySettingsService({Map<String, AppSettings>? initial})
    : _settings = {...?initial};

  final Map<String, AppSettings> _settings;
  final _changes = StreamController<String>.broadcast();

  /// When set, every save fails with this error (for tests).
  Object? saveError;

  /// The saved settings of [uid].
  AppSettings settingsOf(String uid) => _settings[uid] ?? AppSettings.defaults;

  @override
  Stream<AppSettings> watchSettings(String uid) async* {
    yield settingsOf(uid);
    yield* _changes.stream.where((id) => id == uid).map((_) => settingsOf(uid));
  }

  @override
  Future<void> saveSettings(String uid, AppSettings settings) async {
    final error = saveError;
    if (error != null) throw error;
    _settings[uid] = settings;
    _changes.add(uid);
  }
}
