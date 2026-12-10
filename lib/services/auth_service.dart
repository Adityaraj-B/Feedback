import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/models/models.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.cancelled = false});
  final String message;
  final bool cancelled;
  @override
  String toString() => message;
}

abstract class AuthService {
  /// Whether Firebase was configured and initialised successfully.
  bool get isAvailable;

  AppUser? get currentUser;

  Future<AppUser> signInWithGoogle();

  Future<void> signOut();
}

/// Google Sign-In (google_sign_in 7.x) exchanged for a Firebase credential.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({required this.isAvailable});

  @override
  final bool isAvailable;

  bool _googleInitialised = false;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  Future<void> _ensureGoogleInitialised() async {
    if (_googleInitialised) return;
    // On Android the serverClientId is read from `default_web_client_id`,
    // which the google-services Gradle plugin generates.
    await GoogleSignIn.instance.initialize();
    _googleInitialised = true;
  }

  @override
  AppUser? get currentUser {
    if (!isAvailable) return null;
    final u = _auth.currentUser;
    return u == null ? null : _map(u);
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    if (!isAvailable) {
      throw const AuthFailure(
        'Firebase is not configured. Add google-services.json (see README).',
      );
    }
    try {
      await _ensureGoogleInitialised();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailure('Google did not return an ID token.');
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final result = await _auth.signInWithCredential(credential);
      final user = result.user;
      if (user == null) throw const AuthFailure('Sign-in failed. Please try again.');
      return _map(user);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailure('Sign-in cancelled.', cancelled: true);
      }
      throw AuthFailure(e.description ?? 'Google sign-in failed (${e.code.name}).');
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(e.message ?? 'Firebase sign-in failed (${e.code}).');
    } on FirebaseException catch (e) {
      throw AuthFailure(e.message ?? 'Firebase error (${e.code}).');
    }
  }

  @override
  Future<void> signOut() async {
    if (!isAvailable) return;
    await _auth.signOut();
    try {
      await _ensureGoogleInitialised();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Google session may already be gone; Firebase sign-out is what matters.
    }
  }

  AppUser _map(User u) => AppUser(
        uid: u.uid,
        email: u.email ?? '',
        displayName: (u.displayName?.trim().isNotEmpty ?? false)
            ? u.displayName!.trim()
            : (u.email ?? 'Device owner'),
        photoUrl: u.photoURL,
      );
}
