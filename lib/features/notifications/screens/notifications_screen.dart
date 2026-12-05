import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:splitmitra/widgets/ui_kit.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/router/app_routes.dart';
import 'package:splitmitra/services/analytics_service.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:splitmitra/features/auth/bloc/auth_bloc.dart';
import 'package:splitmitra/features/notifications/bloc/notification_bloc.dart';
import 'package:splitmitra/features/notifications/bloc/notification_event.dart';
import 'package:splitmitra/features/notifications/bloc/notification_state.dart';
import 'package:splitmitra/features/notifications/models/notification_model.dart';
import 'package:splitmitra/features/notifications/repository/notification_repository.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<NotificationBloc>.value(
      value: getIt<NotificationBloc>(),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  @override
  Widget build(BuildContext context) {
    final userId = getIt<AuthBloc>().state.user?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text('notifications'.tr()),
        actions: [
          TextButton(
            onPressed: () => context.read<NotificationBloc>().add(
              NotificationMarkAllReadRequested(userId),
            ),
            child: Text('mark_all_read'.tr()),
          ),
        ],
      ),
      body: BlocBuilder<NotificationBloc, NotificationState>(
        builder: (context, state) {
          if (state.notifications.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsetsGeometry.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SoftIcon(
                      icon: Icons.notifications_none_rounded,
                      size: 80,
                      radius: 40,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'no_notifications'.tr(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            itemCount: state.notifications.length,
            itemBuilder: (context, index) {
              final notification = state.notifications[index];
              return _NotificationTile(
                notification: notification,
                userId: userId,
              ).animate().fadeIn(delay: (index * 40).ms);
            },
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationModel notification;
  final String userId;

  const _NotificationTile({required this.notification, required this.userId});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: notification.isRead
            ? colorScheme.surface
            : colorScheme.primary.withValues(alpha: 0.07),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: notification.isRead
                ? colorScheme.outlineVariant
                : colorScheme.primary.withValues(alpha: 0.25),
          ),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
          leading: Badge(
            isLabelVisible: !notification.isRead,
            smallSize: 10,
            backgroundColor: colorScheme.primary,
            child: const SoftIcon(
              icon: Icons.receipt_long_rounded,
              size: 42,
              radius: 13,
            ),
          ),
          title: Text(
            notification.title,
            style: TextStyle(
              fontWeight: notification.isRead
                  ? FontWeight.w600
                  : FontWeight.w800,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              notification.body,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
          trailing: notification.createdAt != null
              ? Text(
                  timeago.format(notification.createdAt!),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              : null,
          onTap: () {
            if (!notification.isRead) {
              getIt<NotificationRepository>().markAsRead(
                userId,
                notification.id,
              );
            }
            context.pushNamed(
              AppRoutes.groupDetailName,
              pathParameters: {'groupId': notification.groupId},
            );
            getIt<AnalyticsService>().logNotificationTapped();
          },
        ),
      ),
    );
  }
}
