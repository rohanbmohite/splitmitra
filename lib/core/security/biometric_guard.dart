import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/security/biometric_service.dart';

class BiometricGuard {
  BiometricGuard._();

  static bool _isAuthenticating = false;

  static bool get isAuthenticating => _isAuthenticating;

  static Future<bool> checkAccess({String? reason}) async {
    final biometricService = getIt<BiometricService>();
    final isEnabled = await biometricService.isBiometricEnabled();

    if (!isEnabled) return true;

    if (_isAuthenticating || BiometricService.isAuthenticationInProgress) {
      return false;
    }

    _isAuthenticating = true;

    try {
      // Only enrolled biometrics can authenticate.
      return await biometricService.authenticateBiometric(
        reason: reason ?? 'Authenticate to continue',
      );
    } finally {
      _isAuthenticating = false;
    }
  }
}
