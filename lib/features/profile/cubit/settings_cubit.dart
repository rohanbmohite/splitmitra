import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:splitmitra/core/privacy/consent_service.dart';
import 'package:splitmitra/core/security/biometric_service.dart';

class SettingsState extends Equatable {
  final bool biometricSupported;
  final bool biometricEnabled;
  final bool analyticsEnabled;

  const SettingsState({
    this.biometricSupported = false,
    this.biometricEnabled = false,
    this.analyticsEnabled = false,
  });

  SettingsState copyWith({
    bool? biometricSupported,
    bool? biometricEnabled,
    bool? analyticsEnabled,
  }) {
    return SettingsState(
      biometricSupported: biometricSupported ?? this.biometricSupported,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
    );
  }

  @override
  List<Object?> get props => [
    biometricSupported,
    biometricEnabled,
    analyticsEnabled,
  ];
}

class SettingsCubit extends Cubit<SettingsState> {
  final BiometricService _biometricService;
  final ConsentService _consentService;

  SettingsCubit({
    required BiometricService biometricService,
    required ConsentService consentService,
  }) : _biometricService = biometricService,
       _consentService = consentService,
       super(const SettingsState()) {
    _init();
  }

  Future<void> _init() async {
    final supported = await _biometricService.isDeviceSupported();
    final biometric = await _biometricService.isBiometricEnabled();
    final analytics = await _consentService.isAnalyticsEnabled();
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
    if (value) {
      final authenticated = await _biometricService.authenticate(
        reason: 'Confirm to enable biometric lock',
      );
      if (!authenticated) return;
    }

    await _biometricService.setBiometricEnabled(value);
    emit(state.copyWith(biometricEnabled: value));
  }

  Future<void> toggleAnalytics(bool value, {String? uid}) async {
    await _consentService.setAnalyticsEnabled(value, uid: uid);
    emit(state.copyWith(analyticsEnabled: value));
  }
}
