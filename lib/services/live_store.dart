import 'dart:async';

/// Live queries over data held in memory, for the in-app mocks and test
/// fakes: like a Firestore listener, each stream emits the current result
/// when listened to, and again after every [notifyChanged].
mixin LiveStore {
  final _changes = StreamController<void>.broadcast();

  /// Re-runs every open query.
  void notifyChanged() => _changes.add(null);

  /// A stream of [read]'s result, now and after each change.
  Stream<T> live<T>(T Function() read) {
    late final StreamController<T> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<T>(
      onListen: () {
        controller.add(read());
        changes = _changes.stream.listen((_) => controller.add(read()));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }
}
