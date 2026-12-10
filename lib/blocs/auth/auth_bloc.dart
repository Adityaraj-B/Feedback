import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/utils/validators.dart';
import '../../data/models/models.dart';
import '../../data/repositories/owner_repository.dart';
import '../../services/auth_service.dart';

// ------------------------------------------------------------------ events

sealed class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

/// Restores a previous session on launch.
class AuthStarted extends AuthEvent {
  const AuthStarted();
}

class AuthGoogleSignInRequested extends AuthEvent {
  const AuthGoogleSignInRequested();
}

class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

// ------------------------------------------------------------------- state

enum AuthStatus { initial, unauthenticated, signingIn, authenticated }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.initial,
    this.owner,
    this.registeredOwnerHint,
    this.message,
    this.isWelcome = false,
    this.firebaseAvailable = true,
  });

  final AuthStatus status;
  final DeviceOwner? owner;

  /// Masked email of the registered owner, shown on the login screen.
  final String? registeredOwnerHint;

  /// Error / info to show on the login screen.
  final String? message;

  /// True right after this account was registered as the device owner.
  final bool isWelcome;
  final bool firebaseAvailable;

  bool get isAuthenticated => status == AuthStatus.authenticated && owner != null;

  @override
  List<Object?> get props =>
      [status, owner, registeredOwnerHint, message, isWelcome, firebaseAvailable];
}

// -------------------------------------------------------------------- bloc

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._auth, this._owners) : super(const AuthState()) {
    on<AuthStarted>(_onStarted);
    on<AuthGoogleSignInRequested>(_onSignIn);
    on<AuthSignOutRequested>(_onSignOut);
  }

  final AuthService _auth;
  final OwnerRepository _owners;

  static const notConfiguredMessage =
      'Firebase is not configured on this build. Add android/app/google-services.json '
      'and rebuild (see README).';

  Future<String?> _ownerHint() async {
    final owner = await _owners.currentOwner();
    return owner == null ? null : Validators.maskEmail(owner.email);
  }

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    if (!_auth.isAvailable) {
      emit(
        AuthState(
          status: AuthStatus.unauthenticated,
          message: notConfiguredMessage,
          firebaseAvailable: false,
          registeredOwnerHint: await _ownerHint(),
        ),
      );
      return;
    }
    final user = _auth.currentUser;
    if (user == null) {
      emit(AuthState(status: AuthStatus.unauthenticated, registeredOwnerHint: await _ownerHint()));
      return;
    }
    await _verify(user, emit, silent: true);
  }

  Future<void> _onSignIn(AuthGoogleSignInRequested event, Emitter<AuthState> emit) async {
    if (state.status == AuthStatus.signingIn) return;
    emit(
      AuthState(
        status: AuthStatus.signingIn,
        registeredOwnerHint: state.registeredOwnerHint,
        firebaseAvailable: state.firebaseAvailable,
      ),
    );
    try {
      final user = await _auth.signInWithGoogle();
      await _verify(user, emit, silent: false);
    } on AuthFailure catch (e) {
      emit(
        AuthState(
          status: AuthStatus.unauthenticated,
          message: e.cancelled ? null : e.message,
          registeredOwnerHint: await _ownerHint(),
          firebaseAvailable: state.firebaseAvailable,
        ),
      );
    } catch (e) {
      emit(
        AuthState(
          status: AuthStatus.unauthenticated,
          message: 'Something went wrong: $e',
          registeredOwnerHint: await _ownerHint(),
          firebaseAvailable: state.firebaseAvailable,
        ),
      );
    }
  }

  Future<void> _verify(AppUser user, Emitter<AuthState> emit, {required bool silent}) async {
    final result = await _owners.claimOrVerify(user);
    switch (result) {
      case OwnershipGranted(:final owner, :final newlyRegistered):
        emit(
          AuthState(
            status: AuthStatus.authenticated,
            owner: owner,
            isWelcome: newlyRegistered,
            registeredOwnerHint: Validators.maskEmail(owner.email),
          ),
        );
      case OwnershipDenied(:final owner):
        await _auth.signOut();
        final hint = Validators.maskEmail(owner.email);
        emit(
          AuthState(
            status: AuthStatus.unauthenticated,
            registeredOwnerHint: hint,
            message: silent
                ? null
                : '${user.email} is not the owner of this device. '
                    'Only $hint can use this app.',
          ),
        );
    }
  }

  Future<void> _onSignOut(AuthSignOutRequested event, Emitter<AuthState> emit) async {
    await _auth.signOut();
    emit(
      AuthState(
        status: AuthStatus.unauthenticated,
        registeredOwnerHint: await _ownerHint(),
        firebaseAvailable: _auth.isAvailable,
      ),
    );
  }
}
