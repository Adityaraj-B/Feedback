import 'package:local_auth/local_auth.dart';

enum BiometricResult { success, cancelled, notAvailable, failed }

class BiometricOutcome {
  const BiometricOutcome(this.result, [this.message]);
  final BiometricResult result;
  final String? message;
  bool get isSuccess => result == BiometricResult.success;
}

abstract class BiometricService {
  /// Prompts for fingerprint / face, falling back to the device PIN,
  /// pattern or password.
  Future<BiometricOutcome> authenticate(String reason);
}

class LocalAuthBiometricService implements BiometricService {
  LocalAuthBiometricService([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<BiometricOutcome> authenticate(String reason) async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) {
        return const BiometricOutcome(
          BiometricResult.notAvailable,
          'Set up a screen lock (fingerprint, PIN or password) to export data.',
        );
      }
      final ok = await _auth.authenticate(
        localizedReason: reason,
        // Device credential (PIN / password) is an accepted fallback.
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return ok
          ? const BiometricOutcome(BiometricResult.success)
          : const BiometricOutcome(BiometricResult.failed, 'Authentication failed.');
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.userCanceled:
        case LocalAuthExceptionCode.systemCanceled:
          return const BiometricOutcome(BiometricResult.cancelled, 'Authentication cancelled.');
        case LocalAuthExceptionCode.noCredentialsSet:
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.noBiometricsEnrolled:
          return const BiometricOutcome(
            BiometricResult.notAvailable,
            'Set up a screen lock (fingerprint, PIN or password) to export data.',
          );
        default:
          return BiometricOutcome(
            BiometricResult.failed,
            e.description ?? 'Authentication error (${e.code.name}).',
          );
      }
    }
  }
}
