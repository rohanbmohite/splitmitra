import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/router/app_routes.dart';
import 'package:splitmitra/core/router/route_transitions.dart';
import 'package:splitmitra/features/auth/bloc/auth_bloc.dart';
import 'package:splitmitra/features/auth/bloc/auth_event.dart';
import 'package:splitmitra/features/auth/bloc/auth_state.dart';
import 'package:splitmitra/features/auth/screens/email_verification_screen.dart';
import 'package:splitmitra/features/auth/screens/forgot_password_screen.dart';
import 'package:splitmitra/features/auth/screens/login_screen.dart';
import 'package:splitmitra/features/auth/screens/signup_screen.dart';
import 'package:splitmitra/features/expenses/screens/add_expense_screen.dart';
import 'package:splitmitra/features/groups/screens/create_group_screen.dart';
import 'package:splitmitra/features/groups/screens/group_detail_screen.dart';
import 'package:splitmitra/features/home/screens/home_screen.dart';
import 'package:splitmitra/features/insights/screens/insights_screen.dart';
import 'package:splitmitra/features/notifications/screens/notifications_screen.dart';
import 'package:splitmitra/features/onboarding/screens/splash_screen.dart';
import 'package:splitmitra/features/profile/screens/profile_screen.dart';
import 'package:splitmitra/features/profile/screens/settings_screen.dart';
import 'package:splitmitra/services/analytics_service.dart';

class AppRouter {
  AppRouter._();

  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>();

  static final GoRouter router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: true,
    observers: [getIt<AnalyticsService>().observer],
    refreshListenable: GoRouterRefreshStream(getIt<AuthBloc>().stream),
    redirect: (context, state) {
      final authState = getIt<AuthBloc>().state;
      final location = state.matchedLocation;

      final isAuthenticated = authState.status == AuthStatus.authenticated;

      final needsVerification =
          authState.status == AuthStatus.emailVerificationRequired;

      final isGoingToSplash = location == AppRoutes.splash;

      final isGoingToVerification = location == AppRoutes.emailVerification;

      final isGoingToPublicAuthRoute =
          location == AppRoutes.login ||
          location == AppRoutes.signup ||
          location == AppRoutes.forgotPassword;

      if (isGoingToSplash) return null;

      // Wait while Firebase authentication is being checked.
      if (authState.status == AuthStatus.initial ||
          authState.status == AuthStatus.loading) {
        return null;
      }

      // Unverified users must stay on the verification screen.
      if (needsVerification) {
        if (!isGoingToVerification) {
          return AppRoutes.emailVerification;
        }
        return null;
      }

      // Verified users should not visit auth or verification pages.
      if (isAuthenticated) {
        if (isGoingToPublicAuthRoute || isGoingToVerification) {
          return AppRoutes.home;
        }
        return null;
      }

      // Unauthenticated users cannot access protected routes.
      if (authState.status == AuthStatus.unauthenticated ||
          authState.status == AuthStatus.error) {
        if (!isGoingToPublicAuthRoute) {
          return AppRoutes.login;
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: AppRoutes.splashName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: AppRoutes.loginName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.signup,
        name: AppRoutes.signupName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const SignupScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.emailVerification,
        name: AppRoutes.emailVerificationName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const EmailVerificationScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.home,
        name: AppRoutes.homeName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const HomeScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.createGroup,
        name: AppRoutes.createGroupName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const CreateGroupScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.groups,
        name: AppRoutes.groupsName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const _PlaceholderScreen(title: 'Groups'),
        ),
      ),
      GoRoute(
        path: AppRoutes.groupDetail,
        name: AppRoutes.groupDetailName,
        pageBuilder: (context, state) {
          final groupId = state.pathParameters['groupId']!;
          return buildPageWithTransition(
            context: context,
            state: state,
            child: GroupDetailScreen(groupId: groupId),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.profile,
        name: AppRoutes.profileName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const ProfileScreen(),
        ),
      ),

      GoRoute(
        path: AppRoutes.settings,
        name: AppRoutes.settingsName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.addExpense,
        name: AppRoutes.addExpenseName,
        pageBuilder: (context, state) {
          final groupId = state.pathParameters['groupId']!;
          final extra = state.extra as Map<String, dynamic>;
          return buildPageWithTransition(
            context: context,
            state: state,
            child: AddExpenseScreen(
              groupId: groupId,
              groupName: extra['groupName'] as String,
              members: extra['members'] as List<Map<String, dynamic>>,
              currentUserId: extra['currentUserId'] as String,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.notifications,
        name: AppRoutes.notificationsName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const NotificationsScreen(),
        ),
      ),

      GoRoute(
        path: AppRoutes.insights,
        name: AppRoutes.insightsName,
        pageBuilder: (context, state) {
          final groupId = state.pathParameters['groupId']!;
          return buildPageWithTransition(
            context: context,
            state: state,
            child: InsightsScreen(groupId: groupId),
          );
        },
      ),

      GoRoute(
        path: AppRoutes.forgotPassword,
        name: AppRoutes.forgotPasswordName,
        pageBuilder: (context, state) => buildPageWithTransition(
          context: context,
          state: state,
          child: const ForgotPasswordScreen(),
        ),
      ),
    ],
  );
}

class _PlaceholderScreen extends StatelessWidget {
  final String title;
  const _PlaceholderScreen({required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              getIt<AuthBloc>().add(const AuthLogoutRequested());
            },
          ),
        ],
      ),
      body: Center(child: Text('$title Screen — logged in!')),
    );
  }
}

/// Bridges a Bloc stream into a Listenable for GoRouter.
class GoRouterRefreshStream extends ChangeNotifier {
  late final Stream<dynamic> _stream;

  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _stream = stream.asBroadcastStream();
    _stream.listen((_) => notifyListeners());
  }
}
