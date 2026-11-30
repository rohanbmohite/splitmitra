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

    // Prevent multiple biometric prompts at the same time.
    if (_isAuthenticating) return false;

    _isAuthenticating = true;

    try {
      return await biometricService.authenticate(
        reason: reason ?? 'Authenticate to continue',
      );
    } finally {
      _isAuthenticating = false;
    }
  }
}
