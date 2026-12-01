import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:splitmitra/core/constants/legal_links.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/privacy/consent_service.dart';
import 'package:splitmitra/core/router/app_routes.dart';
import 'package:splitmitra/core/security/biometric_guard.dart';
import 'package:splitmitra/core/theme/app_theme.dart';
import 'package:splitmitra/core/theme/theme_cubit.dart';
import 'package:splitmitra/features/auth/bloc/auth_bloc.dart';
import 'package:splitmitra/features/auth/bloc/auth_event.dart';
import 'package:splitmitra/features/auth/repository/auth_repository.dart';
import 'package:splitmitra/features/profile/cubit/settings_cubit.dart';
import 'package:splitmitra/features/profile/repository/account_data_repository.dart';
import 'package:splitmitra/services/analytics_service.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SettingsCubit>(
      create: (_) => getIt<SettingsCubit>(),
      child: const _SettingsView(),
    );
  }
}

class _SettingsView extends StatelessWidget {
  const _SettingsView();

  @override
  Widget build(BuildContext context) {
    final appColors = Theme.of(context).extension<AppColors>()!;
    final user = getIt<FirebaseAuth>().currentUser;

    return Scaffold(
      appBar: AppBar(title: Text('settings'.tr())),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // ---------- Appearance ----------
            Text(
              'appearance'.tr(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            BlocBuilder<ThemeCubit, ThemeMode>(
              bloc: getIt<ThemeCubit>(),
              builder: (context, themeMode) {
                return SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('light'.tr()),
                      icon: const Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('dark'.tr()),
                      icon: const Icon(Icons.dark_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('system'.tr()),
                      icon: const Icon(Icons.settings_suggest_outlined),
                    ),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (selection) {
                    getIt<ThemeCubit>().setTheme(selection.first);
                    getIt<AnalyticsService>().logThemeChanged(
                      mode: selection.first.name,
                    );
                  },
                );
              },
            ),

            // ---------- Language ----------
            const SizedBox(height: 28),
            Text(
              'language'.tr(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'hi', label: Text('हिंदी')),
                ButtonSegment(value: 'mr', label: Text('मराठी')),
              ],
              selected: {context.locale.languageCode},
              onSelectionChanged: (selection) {
                context.setLocale(Locale(selection.first));
                getIt<AnalyticsService>().logLanguageChanged(
                  language: selection.first,
                );
              },
            ),

            // ---------- Security ----------
            const SizedBox(height: 28),
            Text(
              'security'.tr(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            BlocBuilder<SettingsCubit, SettingsState>(
              builder: (context, state) {
                if (!state.biometricSupported) {
                  return Text(
                    'biometric_not_supported'.tr(),
                    style: Theme.of(context).textTheme.bodySmall,
                  );
                }
                return SwitchListTile(
                  value: state.biometricEnabled,
                  onChanged: state.biometricLoading
                      ? null
                      : (value) async {
                          await context.read<SettingsCubit>().toggleBiometric(
                            value,
                          );

                          final currentState = context
                              .read<SettingsCubit>()
                              .state;

                          // Log only if the requested setting was actually applied.
                          if (currentState.biometricEnabled == value) {
                            getIt<AnalyticsService>().logBiometricToggled(
                              enabled: value,
                            );
                          }
                        },
                  title: Text('enable_biometric'.tr()),
                  subtitle: Text('biometric_hint'.tr()),
                  contentPadding: EdgeInsets.zero,
                );
              },
            ),

            if (user != null && !user.emailVerified)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.mark_email_unread_outlined),
                title: Text('verify_email'.tr()),
                subtitle: Text('verify_email_hint'.tr()),
                trailing: TextButton(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await getIt<AuthRepository>().sendEmailVerification();
                      messenger.showSnackBar(
                        SnackBar(content: Text('verification_email_sent'.tr())),
                      );
                    } catch (_) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('something_went_wrong'.tr())),
                      );
                    }
                  },
                  child: Text('resend'.tr()),
                ),
              ),

            // ---------- Privacy & Data ----------
            const SizedBox(height: 28),
            Text(
              'privacy_and_data'.tr(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            BlocBuilder<SettingsCubit, SettingsState>(
              builder: (context, state) {
                return SwitchListTile(
                  value: state.analyticsEnabled,
                  onChanged: (value) =>
                      context.read<SettingsCubit>().toggleAnalytics(
                        value,
                        uid: getIt<AuthBloc>().state.user?.uid,
                      ),
                  title: Text('consent_analytics_title'.tr()),
                  subtitle: Text('consent_analytics_hint'.tr()),
                  contentPadding: EdgeInsets.zero,
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text('privacy_policy'.tr()),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => launchUrl(
                Uri.parse(LegalLinks.privacyPolicyUrl),
                mode: LaunchMode.externalApplication,
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.download_outlined),
              title: Text('download_my_data'.tr()),
              subtitle: Text('download_my_data_hint'.tr()),
              onTap: () => _exportData(context),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.support_agent_outlined),
              title: Text('grievance_contact'.tr()),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => launchUrl(
                Uri.parse(
                  'mailto:${LegalLinks.grievanceEmail}'
                  '?subject=${Uri.encodeComponent('SplitMitra grievance')}',
                ),
              ),
            ),

            // ---------- Danger zone ----------
            const SizedBox(height: 28),
            Text(
              'danger_zone'.tr(),
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(color: appColors.negative),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: appColors.negative,
                side: BorderSide(color: appColors.negative),
              ),
              onPressed: () => _showDeleteAccountFlow(context),
              icon: const Icon(Icons.delete_forever_outlined),
              label: Text('delete_account'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportData(BuildContext context) async {
    final uid = getIt<AuthBloc>().state.user?.uid;
    if (uid == null) return;
    final messenger = ScaffoldMessenger.of(context);

    final allowed = await BiometricGuard.checkAccess(
      reason: 'Authenticate to export your data',
    );
    if (!allowed) return;

    try {
      final data = await getIt<AccountDataRepository>().exportUserData(uid);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/splitmitra-data-export.json');
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(data),
      );
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'application/json'),
      ], subject: 'SplitMitra data export');
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text('data_export_failed'.tr())),
      );
    }
  }

  void _showDeleteAccountFlow(BuildContext context) {
    final appColors = Theme.of(context).extension<AppColors>()!;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('delete_account'.tr()),
        content: Text('delete_account_warning'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _promptPasswordAndDelete(context);
            },
            child: Text(
              'continue_word'.tr(),
              style: TextStyle(color: appColors.negative),
            ),
          ),
        ],
      ),
    );
  }

  void _promptPasswordAndDelete(BuildContext context) {
    final appColors = Theme.of(context).extension<AppColors>()!;
    final passwordController = TextEditingController();
    String? error;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: Text('confirm_password'.tr()),
            content: TextField(
              controller: passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'password'.tr(),
                errorText: error,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('cancel'.tr()),
              ),
              TextButton(
                onPressed: () async {
                  // Step 1: confirm identity. Only this step can mean "wrong password".
                  try {
                    await getIt<AuthRepository>().reauthenticate(
                      passwordController.text,
                    );
                  } catch (_) {
                    setDialogState(() => error = 'incorrect_password'.tr());
                    return;
                  }

                  // Step 2: delete data + account. A failure here is not a password problem.
                  try {
                    getIt<AnalyticsService>().logAccountDeleted();
                    await getIt<AuthRepository>().deleteAccount();
                    await getIt<ConsentService>().clearIdentity();
                    getIt<AuthBloc>().add(const AuthLogoutRequested());
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                    if (context.mounted) context.goNamed(AppRoutes.loginName);
                  } catch (_) {
                    setDialogState(() => error = 'deletion_failed'.tr());
                  }
                },
                child: Text(
                  'delete'.tr(),
                  style: TextStyle(color: appColors.negative),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
