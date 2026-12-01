import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class BiometricService {
  final LocalAuthentication _localAuth = LocalAuthentication();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  static const String _biometricEnabledKey = 'biometric_enabled';

  // Prevent overlapping authentication prompts.
  static bool _authenticationInProgress = false;

  static bool get isAuthenticationInProgress => _authenticationInProgress;

  /// Checks whether biometric hardware is supported
  /// AND the user has enrolled at least one biometric.
  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();

      if (!canCheck || !isDeviceSupported) {
        return false;
      }

      final availableBiometrics = await _localAuth.getAvailableBiometrics();

      return availableBiometrics.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Authentication specifically using biometrics.
  ///
  /// Device PIN/pattern/password must NOT be accepted.
  Future<bool> authenticateBiometric({
    String reason = 'Please authenticate to continue',
  }) async {
    if (_authenticationInProgress) {
      return false;
    }

    _authenticationInProgress = true;

    try {
      final isAvailable = await isBiometricAvailable();

      if (!isAvailable) {
        return false;
      }

      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    } finally {
      _authenticationInProgress = false;
    }
  }

  Future<bool> isBiometricEnabled() async {
    final value = await _secureStorage.read(key: _biometricEnabledKey);

    return value == 'true';
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _secureStorage.write(
      key: _biometricEnabledKey,
      value: enabled.toString(),
    );
  }
}
