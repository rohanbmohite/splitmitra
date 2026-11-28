import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/auth/bloc/auth_event.dart';
import '../constants/legal_links.dart';
import '../di/service_locator.dart';
import 'consent_service.dart';

/// Shown once to users who have not accepted the current privacy policy
/// (accounts created before this release, or after a policy update).
/// Declining logs the user out; the app cannot be used without accepting.
class ConsentDialog {
  ConsentDialog._();

  static bool _showing = false;

  static Future<void> showIfNeeded(BuildContext context, String uid) async {
    if (_showing) return;
    final service = getIt<ConsentService>();
    if (!await service.needsConsent(uid)) return;
    if (!context.mounted) return;

    _showing = true;
    final accepted = ValueNotifier<bool>(false);
    final analytics = ValueNotifier<bool>(false);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return PopScope(
          canPop: false,
          child: AlertDialog(
            title: Text('consent_dialog_title'.tr()),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('consent_dialog_body'.tr()),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<bool>(
                    valueListenable: accepted,
                    builder: (_, value, __) => CheckboxListTile(
                      value: value,
                      onChanged: (v) => accepted.value = v ?? false,
                      title: Text('consent_age_policy'.tr()),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.parse(LegalLinks.privacyPolicyUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Text('read_privacy_policy'.tr()),
                  ),
                  const Divider(),
                  ValueListenableBuilder<bool>(
                    valueListenable: analytics,
                    builder: (_, value, __) => SwitchListTile(
                      value: value,
                      onChanged: (v) => analytics.value = v,
                      title: Text('consent_analytics_title'.tr()),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  Text(
                    'consent_analytics_hint'.tr(),
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  getIt<AuthBloc>().add(const AuthLogoutRequested());
                  Navigator.pop(dialogContext);
                },
                child: Text('decline_logout'.tr()),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: accepted,
                builder: (_, ok, __) => ElevatedButton(
                  onPressed: ok
                      ? () async {
                          await service.recordConsent(
                            uid,
                            analytics: analytics.value,
                          );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                        }
                      : null,
                  child: Text('accept_continue'.tr()),
                ),
              ),
            ],
          ),
        );
      },
    );

    _showing = false;
  }
}
