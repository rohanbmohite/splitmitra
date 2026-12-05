import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:splitmitra/core/constants/group_icons.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/privacy/consent_dialog.dart';
import 'package:splitmitra/core/router/app_routes.dart';
import 'package:splitmitra/core/theme/app_theme.dart';
import 'package:splitmitra/features/auth/bloc/auth_bloc.dart';
import 'package:splitmitra/features/auth/bloc/auth_event.dart';
import 'package:splitmitra/features/groups/bloc/group_bloc.dart';
import 'package:splitmitra/features/groups/bloc/group_event.dart';
import 'package:splitmitra/features/groups/bloc/group_state.dart';
import 'package:splitmitra/features/groups/models/group_model.dart';
import 'package:splitmitra/features/home/cubit/home_summary_cubit.dart';
import 'package:splitmitra/features/notifications/bloc/notification_bloc.dart';
import 'package:splitmitra/features/notifications/bloc/notification_event.dart';
import 'package:splitmitra/features/notifications/bloc/notification_state.dart';
import 'package:splitmitra/features/profile/repository/account_data_repository.dart';
import 'package:splitmitra/features/profile/repository/profile_repository.dart';
import 'package:splitmitra/widgets/empty_state.dart';
import 'package:splitmitra/widgets/loading_shimmer.dart';
import 'package:splitmitra/widgets/ui_kit.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: getIt<AuthBloc>()),
        BlocProvider<GroupBloc>.value(value: getIt<GroupBloc>()),
        BlocProvider<HomeSummaryCubit>.value(value: getIt<HomeSummaryCubit>()),
      ],
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  @override
  void initState() {
    super.initState();
    final userId = getIt<AuthBloc>().state.user?.uid;
    if (userId != null) {
      context.read<GroupBloc>().add(GroupsSubscriptionRequested(userId));
      getIt<NotificationBloc>().add(NotificationsSubscriptionRequested(userId));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (userId != null) {
        ConsentDialog.showIfNeeded(context, userId);
        getIt<AccountDataRepository>().purgeOldNotifications(userId);
      }
    });
  }

  @override
  Widget build(final BuildContext context) {
    final user = getIt<AuthBloc>().state.user;
    final userId = user?.uid ?? '';
    final appColors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;

    void refresh() {
      final uid = getIt<AuthBloc>().state.user?.uid;
      if (uid != null) {
        context.read<GroupBloc>().add(GroupsSubscriptionRequested(uid));
      }
    }

    return BlocListener<GroupBloc, GroupState>(
      listener: (context, groupState) {
        if (groupState.status == GroupStatus.loaded) {
          context.read<HomeSummaryCubit>().updateGroups(
            groupState.groups,
            userId,
          );
        }
      },
      child: Scaffold(
        body: StreamBuilder<Map<String, dynamic>?>(
          stream: getIt<ProfileRepository>().watchProfile(user?.uid ?? ''),
          builder: (context, asyncSnapshot) {
            final displayName =
                asyncSnapshot.data?['name'] as String? ??
                user?.displayName ??
                '';
            return RefreshIndicator(
              onRefresh: () async => refresh(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverSafeArea(
                    bottom: false,
                    sliver: SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                      sliver: SliverToBoxAdapter(
                        child: _Header(
                          displayName: displayName,
                          onLogout: () => _confirmLogout(context),
                        ).animate().fadeIn(duration: 400.ms),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: BlocBuilder<HomeSummaryCubit, HomeSummaryState>(
                        builder: (context, summaryState) =>
                            _BalanceHero(summaryState: summaryState)
                                .animate()
                                .fadeIn(delay: 100.ms, duration: 500.ms)
                                .slideY(
                                  begin: 0.06,
                                  end: 0,
                                  delay: 100.ms,
                                  duration: 500.ms,
                                  curve: Curves.easeOutCubic,
                                ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: BlocBuilder<GroupBloc, GroupState>(
                        buildWhen: (a, b) => a.groups.length != b.groups.length,
                        builder: (context, state) => SectionHeader(
                          title: 'your_groups'.tr(),
                          subtitle: 'create_group_hint'.tr(),
                          trailing: state.groups.isEmpty
                              ? null
                              : Pill(label: '${state.groups.length}'),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                    sliver: SliverToBoxAdapter(
                      child: BlocBuilder<GroupBloc, GroupState>(
                        builder: (context, state) {
                          if (state.status == GroupStatus.loading ||
                              state.status == GroupStatus.initial) {
                            return const GroupCardShimmer();
                          }

                          if (state.status == GroupStatus.error) {
                            return SurfaceCard(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  SoftIcon(
                                    icon: Icons.cloud_off_rounded,
                                    color: appColors.negative,
                                    size: 52,
                                    radius: 26,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'something_went_wrong'.tr(),
                                    textAlign: TextAlign.center,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton.tonalIcon(
                                    onPressed: refresh,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: Text('retry'.tr()),
                                  ),
                                ],
                              ),
                            );
                          }

                          if (state.groups.isEmpty) {
                            return SurfaceCard(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: EmptyStateWidget(
                                title: 'no_groups_yet'.tr(),
                                subtitle: 'create_group_hint'.tr(),
                              ),
                            );
                          }
                          return Column(
                            children: List.generate(state.groups.length, (i) {
                              return _GroupCard(group: state.groups[i])
                                  .animate()
                                  .fadeIn(
                                    delay: (200 + i * 60).ms,
                                    duration: 400.ms,
                                  )
                                  .slideY(
                                    begin: 0.08,
                                    end: 0,
                                    delay: (200 + i * 60).ms,
                                    duration: 400.ms,
                                    curve: Curves.easeOutCubic,
                                  );
                            }),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        floatingActionButton:
            FloatingActionButton.extended(
                  onPressed: () {
                    context.pushNamed(AppRoutes.createGroupName);
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: Text('new_group'.tr()),
                )
                .animate()
                .fadeIn(delay: 400.ms, duration: 350.ms)
                .scale(
                  begin: const Offset(0.85, 0.85),
                  end: const Offset(1, 1),
                  delay: 400.ms,
                  duration: 400.ms,
                  curve: Curves.easeOutBack,
                ),
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    final authBloc = context.read<AuthBloc>();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.error.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.logout_rounded,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text('logout'.tr())),
          ],
        ),
        content: Text(
          'logout_confirm'.tr(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (!authBloc.isClosed) {
                authBloc.add(const AuthLogoutRequested());
              }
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

class _Header extends StatelessWidget {
  final String displayName;
  final VoidCallback onLogout;
  const _Header({required this.displayName, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final hour = DateTime.now().hour;
    final greetingIcon = hour < 12
        ? Icons.wb_sunny_rounded
        : hour < 18
        ? Icons.wb_cloudy_rounded
        : Icons.nightlight_round;

    return Row(
      children: [
        GestureDetector(
          onTap: () => context.pushNamed(AppRoutes.profileName),
          child: InitialsAvatar(
            name: displayName.isEmpty ? 'app_name'.tr() : displayName,
            size: 46,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(greetingIcon, size: 14, color: appColors.warning),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      'app_name'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'hi_user'.tr(args: [displayName]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        BlocBuilder<NotificationBloc, NotificationState>(
          bloc: getIt<NotificationBloc>(),
          builder: (context, notifState) {
            return IconButton(
              tooltip: 'Notifications',
              onPressed: () => context.pushNamed(AppRoutes.notificationsName),
              icon: Badge(
                isLabelVisible: notifState.unreadCount > 0,
                backgroundColor: appColors.negative,
                label: Text('${notifState.unreadCount}'),
                child: const Icon(Icons.notifications_none_rounded),
              ),
            );
          },
        ),
        PopupMenuButton<String>(
          tooltip: 'Menu',
          icon: const Icon(Icons.more_vert_rounded),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onSelected: (value) {
            switch (value) {
              case 'profile':
                context.pushNamed(AppRoutes.profileName);
              case 'logout':
                onLogout();
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'profile',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline_rounded),
                title: Text('profile'.tr()),
              ),
            ),
            PopupMenuItem(
              value: 'logout',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout_rounded, color: colorScheme.error),
                title: Text(
                  'logout'.tr(),
                  style: TextStyle(color: colorScheme.error),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BalanceHero extends StatelessWidget {
  final HomeSummaryState summaryState;
  const _BalanceHero({required this.summaryState});

  @override
  Widget build(BuildContext context) {
    final appColors = Theme.of(context).extension<AppColors>()!;
    final isPositive = summaryState.totalBalance >= 0;
    final settled = summaryState.totalBalance.abs() < 0.01;
    final onCard = Colors.white;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [appColors.cardGradientStart, appColors.cardGradientEnd],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: appColors.cardGradientStart.withValues(alpha: 0.30),
            blurRadius: 30,
            spreadRadius: -8,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -50,
            child: _Glow(size: 170, opacity: 0.12),
          ),
          Positioned(
            right: 50,
            bottom: -70,
            child: _Glow(size: 140, opacity: 0.08),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'total_balance'.tr().toUpperCase(),
                  style: TextStyle(
                    color: onCard.withValues(alpha: 0.72),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                summaryState.isLoading
                    ? const SizedBox(
                        height: 46,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '₹${summaryState.totalBalance.abs().toStringAsFixed(2)}',
                          style: TextStyle(
                            color: onCard,
                            fontSize: 42,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.5,
                          ),
                        ),
                      ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: onCard.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: onCard.withValues(alpha: 0.18)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        settled
                            ? Icons.check_circle_rounded
                            : isPositive
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,
                        color: onCard,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          settled
                              ? 'settled_up'.tr()
                              : isPositive
                              ? 'you_are_owed_overall'.tr()
                              : 'you_owe_overall'.tr(),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: onCard,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final double size;
  final double opacity;
  const _Glow({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: opacity),
    ),
  );
}

class _GroupCard extends StatelessWidget {
  final GroupModel group;
  const _GroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      onTap: () => context.pushNamed(
        AppRoutes.groupDetailName,
        pathParameters: {'groupId': group.id},
      ),
      child: Row(
        children: [
          SoftIcon(
            size: 52,
            radius: 16,
            child: Text(
              group.emoji ?? GroupIcons.defaultIcon,
              style: const TextStyle(fontSize: 26),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.people_alt_rounded,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${group.memberIds.length} members',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
