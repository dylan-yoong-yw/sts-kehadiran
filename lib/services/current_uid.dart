import 'package:firebase_auth/firebase_auth.dart';

/// Gives the signed-in user's uid. The teacher services ask for it each
/// time they read or write, so they always act for whoever is signed in.
typedef CurrentUid = String Function();

/// Thrown when a teacher service is used with nobody signed in.
class NotSignedInException implements Exception {
  const NotSignedInException();

  @override
  String toString() => 'NotSignedInException: nobody is signed in.';
}

/// The uid of the user signed in to Firebase.
String firebaseCurrentUid() =>
    FirebaseAuth.instance.currentUser?.uid ??
    (throw const NotSignedInException());
