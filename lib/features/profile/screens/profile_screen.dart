import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:splitmitra/core/constants/avatar_options.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/router/app_routes.dart';
import 'package:splitmitra/core/theme/app_theme.dart';
import 'package:splitmitra/widgets/ui_kit.dart';
import 'package:splitmitra/features/auth/bloc/auth_bloc.dart';
import 'package:splitmitra/features/auth/bloc/auth_event.dart';
import 'package:splitmitra/features/profile/repository/profile_repository.dart';
import 'package:splitmitra/services/analytics_service.dart';
import 'package:url_launcher/url_launcher.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = getIt<AuthBloc>().state.user;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text('profile'.tr())),
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: getIt<ProfileRepository>().watchProfile(user?.uid ?? ''),
        builder: (context, snapshot) {
          final avatarId = snapshot.data?['avatarId'] as String?;
          final name =
              snapshot.data?['name'] as String? ?? user?.displayName ?? '';
          final email = snapshot.data?['email'] as String? ?? user?.email ?? '';
          final appColors = Theme.of(context).extension<AppColors>()!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () =>
                          _showAvatarPicker(context, user?.uid ?? '', avatarId),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  appColors.cardGradientStart,
                                  appColors.cardGradientEnd,
                                ],
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: colorScheme.surface,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  AvatarOptions.emojiFor(avatarId),
                                  style: const TextStyle(fontSize: 42),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colorScheme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colorScheme.surface,
                                  width: 3,
                                ),
                              ),
                              child: Icon(
                                Icons.edit_rounded,
                                size: 14,
                                color: colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ).animate().scale(
                      duration: 300.ms,
                      curve: Curves.easeOutBack,
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () =>
                          _showEditNameDialog(context, user?.uid ?? '', name),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _TileGroup(
                children: [
                  _SettingsTile(
                    icon: Icons.settings_rounded,
                    title: 'settings'.tr(),
                    onTap: () => context.pushNamed(AppRoutes.settingsName),
                  ),
                  _SettingsTile(
                    icon: Icons.star_rounded,
                    title: 'rate_us'.tr(),
                    color: appColors.warning,
                    onTap: _launchPlayStoreReview,
                  ),
                  _SettingsTile(
                    icon: Icons.ios_share_rounded,
                    title: 'share_app'.tr(),
                    color: colorScheme.secondary,
                    onTap: _shareApp,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _TileGroup(
                children: [
                  _SettingsTile(
                    icon: Icons.logout_rounded,
                    title: 'logout'.tr(),
                    color: colorScheme.error,
                    destructive: true,
                    onTap: () => _confirmLogout(context),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAvatarPicker(
    BuildContext context,
    String userId,
    String? currentAvatarId,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'choose_avatar'.tr(),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                alignment: WrapAlignment.center,
                children: AvatarOptions.options.map((id) {
                  final isSelected = id == currentAvatarId;
                  return GestureDetector(
                    onTap: () async {
                      await getIt<ProfileRepository>().updateAvatar(userId, id);
                      getIt<AnalyticsService>().logAvatarChanged();
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? colorScheme.primary.withValues(alpha: 0.2)
                            : colorScheme.surfaceContainerHighest,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? colorScheme.primary
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          AvatarOptions.emojiMap[id]!,
                          style: const TextStyle(fontSize: 26),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  void _showEditNameDialog(
    BuildContext context,
    String userId,
    String currentName,
  ) {
    final controller = TextEditingController(text: currentName);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('edit_name'.tr()),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: 'full_name'.tr()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                await getIt<ProfileRepository>().updateName(userId, newName);
              }
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: Text('save'.tr()),
          ),
        ],
      ),
    );
  }

  Future<void> _launchPlayStoreReview() async {
    const packageName = 'com.rohan.splitmitra';
    final marketUri = Uri.parse('market://details?id=$packageName');
    final webUri = Uri.parse(
      'https://play.google.com/store/apps/details?id=$packageName',
    );

    if (await canLaunchUrl(marketUri)) {
      await launchUrl(marketUri);
      getIt<AnalyticsService>().logAppRated();
    } else {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
      getIt<AnalyticsService>().logAppRated();
    }
  }

  Future<void> _shareApp() async {
    const packageName = 'com.rohan.splitmitra';
    await Share.share(
      'Check out SplitMitra — split expenses with friends easily!\nhttps://play.google.com/store/apps/details?id=$packageName',
    );
    getIt<AnalyticsService>().logAppShared();
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('logout'.tr()),
        content: Text('logout_confirm'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              getIt<AuthBloc>().add(const AuthLogoutRequested());
            },
            child: Text(
              'logout'.tr(),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _TileGroup extends StatelessWidget {
  final List<Widget> children;
  const _TileGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 64),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Color? color;
  final bool destructive;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.color,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final c = color ?? colorScheme.primary;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            SoftIcon(icon: icon, color: c, size: 36, radius: 11),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: destructive ? colorScheme.error : null,
                ),
              ),
            ),
            if (!destructive)
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}
