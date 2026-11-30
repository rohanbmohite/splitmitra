import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:splitmitra/core/security/biometric_guard.dart';
import 'package:splitmitra/core/security/biometric_service.dart';
import 'package:splitmitra/core/security/developer_mode_guard.dart';
import 'package:splitmitra/features/auth/bloc/auth_bloc.dart';
import 'package:splitmitra/features/auth/bloc/auth_state.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'core/router/app_router.dart';
import 'core/di/service_locator.dart';
import 'core/utils/connectivity_cubit.dart';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class SplitSathiApp extends StatelessWidget {
  const SplitSathiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [BlocProvider<ThemeCubit>(create: (_) => getIt<ThemeCubit>())],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, themeMode) {
          return MaterialApp.router(
            title: 'SplitMitra',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: scaffoldMessengerKey,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            localizationsDelegates: context.localizationDelegates,
            supportedLocales: context.supportedLocales,
            locale: context.locale,
            routerConfig: AppRouter.router,

            // IMPORTANT:
            // Biometric guard is now inside MaterialApp.
            builder: (context, child) {
              return _ConnectivityListener(
                child: DeveloperModeGuard(
                  child: _BiometricLifecycleGuard(
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------
// CONNECTIVITY LISTENER
// ------------------------------------------------------------

class _ConnectivityListener extends StatefulWidget {
  final Widget child;

  const _ConnectivityListener({required this.child});

  @override
  State<_ConnectivityListener> createState() => _ConnectivityListenerState();
}

class _ConnectivityListenerState extends State<_ConnectivityListener> {
  bool _isShowingOfflineSnackbar = false;

  @override
  void initState() {
    super.initState();

    getIt<ConnectivityCubit>().stream.listen(_handleConnectivityChange);
  }

  void _handleConnectivityChange(bool isOnline) {
    final messenger = scaffoldMessengerKey.currentState;

    if (messenger == null) return;

    if (!isOnline && !_isShowingOfflineSnackbar) {
      _isShowingOfflineSnackbar = true;

      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 16,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text('offline_message'.tr())),
            ],
          ),
          backgroundColor: Colors.orange.shade700,
          duration: const Duration(days: 1),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } else if (isOnline && _isShowingOfflineSnackbar) {
      _isShowingOfflineSnackbar = false;
      messenger.hideCurrentSnackBar();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ------------------------------------------------------------
// BIOMETRIC LIFECYCLE GUARD
// ------------------------------------------------------------

class _BiometricLifecycleGuard extends StatefulWidget {
  final Widget child;

  const _BiometricLifecycleGuard({required this.child});

  @override
  State<_BiometricLifecycleGuard> createState() =>
      _BiometricLifecycleGuardState();
}

class _BiometricLifecycleGuardState extends State<_BiometricLifecycleGuard>
    with WidgetsBindingObserver {
  bool _wasBackgrounded = false;
  bool _isLocked = false;
  bool _isChecking = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final authBloc = getIt<AuthBloc>();

    // Native biometric dialog can itself cause lifecycle
    // transitions. These must not be treated as the user
    // backgrounding the application.
    if (BiometricService.isAuthenticationInProgress) {
      _wasBackgrounded = false;
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (authBloc.state.status == AuthStatus.authenticated) {
        _wasBackgrounded = true;
      }
    }

    if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;

      _authenticateOnResume();
    }
  }

  Future<void> _authenticateOnResume() async {
    // Extra safety: don't trigger authentication while
    // another biometric operation is running.
    if (BiometricService.isAuthenticationInProgress || _isChecking) {
      return;
    }

    final biometricService = getIt<BiometricService>();

    final enabled = await biometricService.isBiometricEnabled();

    if (!enabled || !mounted) return;

    setState(() {
      _isLocked = true;
      _isChecking = true;
    });

    final authenticated = await BiometricGuard.checkAccess(
      reason: 'Authenticate to access SplitMitra',
    );

    if (!mounted) return;

    setState(() {
      _isChecking = false;
      _isLocked = !authenticated;
    });
  }

  Future<void> _retryAuthentication() async {
    if (_isChecking || BiometricService.isAuthenticationInProgress) {
      return;
    }

    setState(() {
      _isChecking = true;
    });

    final authenticated = await BiometricGuard.checkAccess(
      reason: 'Authenticate to access SplitMitra',
    );

    if (!mounted) return;

    setState(() {
      _isChecking = false;
      _isLocked = !authenticated;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenSize = MediaQuery.sizeOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,

        if (_isLocked)
          Positioned.fill(
            child: DefaultTextStyle(
              style:
                  theme.textTheme.bodyMedium ?? const TextStyle(fontSize: 16),
              child: Material(
                color: theme.scaffoldBackgroundColor,
                child: SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 32,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 420,
                          minHeight: screenSize.height * 0.5,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // App icon
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 64,
                              color: theme.colorScheme.primary,
                            ),

                            const SizedBox(height: 24),

                            // App name
                            Text(
                              'SplitMitra',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.none,
                              ),
                            ),

                            const SizedBox(height: 12),

                            Text(
                              'Authentication required to access SplitMitra',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                decoration: TextDecoration.none,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),

                            const SizedBox(height: 32),

                            // Retry button
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _isChecking
                                    ? null
                                    : _retryAuthentication,
                                icon: _isChecking
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.fingerprint),
                                label: Text(
                                  _isChecking
                                      ? 'Authenticating...'
                                      : 'Try Again',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
