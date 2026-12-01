
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:splitmitra/core/privacy/consent_service.dart';
import 'package:splitmitra/core/security/biometric_service.dart';

class SettingsState extends Equatable {
  final bool biometricSupported;
  final bool biometricEnabled;
  final bool biometricLoading;
  final bool analyticsEnabled;

  const SettingsState({
    this.biometricSupported = false,
    this.biometricEnabled = false,
    this.biometricLoading = false,
    this.analyticsEnabled = false,
  });

  SettingsState copyWith({
    bool? biometricSupported,
    bool? biometricEnabled,
    bool? biometricLoading,
    bool? analyticsEnabled,
  }) {
    return SettingsState(
      biometricSupported:
          biometricSupported ?? this.biometricSupported,
      biometricEnabled:
          biometricEnabled ?? this.biometricEnabled,
      biometricLoading:
          biometricLoading ?? this.biometricLoading,
      analyticsEnabled:
          analyticsEnabled ?? this.analyticsEnabled,
    );
  }

  @override
  List<Object?> get props => [
        biometricSupported,
        biometricEnabled,
        biometricLoading,
        analyticsEnabled,
      ];
}

class SettingsCubit extends Cubit<SettingsState> {
  final BiometricService _biometricService;
  final ConsentService _consentService;

  SettingsCubit({
    required BiometricService biometricService,
    required ConsentService consentService,
  })  : _biometricService = biometricService,
        _consentService = consentService,
        super(const SettingsState()) {
    _init();
  }

  Future<void> _init() async {
    final supported =
        await _biometricService.isBiometricAvailable();

    final biometric =
        await _biometricService.isBiometricEnabled();

    final analytics =
        await _consentService.isAnalyticsEnabled();

    if (isClosed) return;

    emit(
      state.copyWith(
        biometricSupported: supported,
        biometricEnabled: biometric,
        analyticsEnabled: analytics,
      ),
    );
  }

  Future<void> toggleBiometric(bool value) async {
    if (state.biometricLoading) return;

    if (value) {
      // Biometric enrollment must exist.
      final available =
          await _biometricService.isBiometricAvailable();

      if (!available) {
        emit(
          state.copyWith(
            biometricEnabled: false,
            biometricSupported: false,
          ),
        );
        return;
      }

      emit(state.copyWith(biometricLoading: true));

      final authenticated =
          await _biometricService.authenticateBiometric(
        reason: 'Confirm to enable biometric lock',
      );

      if (isClosed) return;

      if (!authenticated) {
        emit(
          state.copyWith(
            biometricEnabled: false,
            biometricLoading: false,
          ),
        );
        return;
      }
    }

    await _biometricService.setBiometricEnabled(value);

    if (isClosed) return;

    emit(
      state.copyWith(
        biometricEnabled: value,
        biometricLoading: false,
      ),
    );
  }

  Future<void> toggleAnalytics(
    bool value, {
    String? uid,
  }) async {
    await _consentService.setAnalyticsEnabled(
      value,
      uid: uid,
    );

    emit(state.copyWith(analyticsEnabled: value));
  }
}
