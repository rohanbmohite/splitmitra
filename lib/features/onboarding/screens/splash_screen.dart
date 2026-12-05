import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/router/app_routes.dart';
import 'package:splitmitra/core/security/biometric_guard.dart';
import 'package:splitmitra/core/theme/app_theme.dart';
import 'package:splitmitra/features/auth/bloc/auth_bloc.dart';
import 'package:splitmitra/features/auth/bloc/auth_event.dart';
import 'package:splitmitra/features/auth/bloc/auth_state.dart';
import 'package:splitmitra/widgets/animated_dots.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthBloc>.value(
      value: getIt<AuthBloc>()..add(const AuthCheckRequested()),
      child: const _SplashView(),
    );
  }
}

class _SplashView extends StatefulWidget {
  const _SplashView();

  @override
  State<_SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<_SplashView> {
  AuthState? _pendingState;
  bool _minimumTimeElapsed = false;
  bool _isAuthenticating = false;
  bool _biometricFailed = false;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    Future.delayed(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      setState(() => _minimumTimeElapsed = true);
      _navigateIfReady();
    });
  }

  Future<void> _navigateIfReady() async {
    if (!_minimumTimeElapsed ||
        _pendingState == null ||
        _isAuthenticating ||
        _hasNavigated) {
      return;
    }

    final state = _pendingState!;

    if (state.status == AuthStatus.authenticated) {
      _isAuthenticating = true;

      final allowed = await BiometricGuard.checkAccess(
        reason: 'Authenticate to access SplitMitra',
      );

      if (!mounted) return;

      _isAuthenticating = false;

      // Make sure the authentication state has not changed
      // while the biometric dialog was displayed.
      if (getIt<AuthBloc>().state.status != AuthStatus.authenticated) {
        return;
      }

      if (!allowed) {
        setState(() => _biometricFailed = true);
        return;
      }

      _hasNavigated = true;
      context.goNamed(AppRoutes.homeName);
    } else if (state.status == AuthStatus.emailVerificationRequired) {
      _hasNavigated = true;
      context.goNamed(AppRoutes.emailVerificationName);
    } else if (state.status == AuthStatus.unauthenticated ||
        state.status == AuthStatus.error) {
      _hasNavigated = true;
      context.goNamed(AppRoutes.loginName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appColors = Theme.of(context).extension<AppColors>()!;
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        _pendingState = state;
        _navigateIfReady();
      },
      child: Scaffold(
        backgroundColor: appColors.cardGradientStart,
        body: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [appColors.cardGradientStart, appColors.cardGradientEnd],
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: DefaultTextStyle(
              style: const TextStyle(
                fontSize: 14,
                color: Colors.white,
                decoration: TextDecoration.none,
                fontFamily: 'Roboto',
              ),
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 32,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: appColors.cardGradientStart
                                          .withValues(alpha: 0.35),
                                      blurRadius: 35,
                                      spreadRadius: 6,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(24),
                                  child: Image.asset(
                                    'assets/images/app_icon.png',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              )
                              .animate()
                              .fadeIn(duration: 400.ms)
                              .scale(
                                begin: const Offset(0.8, 0.8),
                                end: const Offset(1, 1),
                                curve: Curves.easeOutBack,
                              )
                              .then()
                              .shimmer(duration: 1200.ms),
                          const SizedBox(height: 24),
                          Text(
                                'app_name'.tr(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.8,
                                  decoration: TextDecoration.none,
                                ),
                              )
                              .animate()
                              .fadeIn(delay: 300.ms, duration: 500.ms)
                              .slideY(
                                begin: 0.3,
                                end: 0,
                                curve: Curves.easeOut,
                              ),

                          const SizedBox(height: 8),
                          Text(
                            'tagline'.tr(),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withValues(alpha: 0.85),
                              decoration: TextDecoration.none,
                            ),
                          ).animate().fadeIn(delay: 500.ms, duration: 500.ms),

                          if (!_biometricFailed) ...[
                            const SizedBox(height: 60),

                            const AnimatedDots().animate().fadeIn(
                              delay: 700.ms,
                            ),
                          ],

                          // Authentication in progress
                          if (_isAuthenticating) ...[
                            const SizedBox(height: 24),
                            const CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          ],

                          // Biometric authentication failed/cancelled
                          if (_biometricFailed) ...[
                            const SizedBox(height: 48),

                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.lock_outline_rounded,
                                      color: Colors.white,
                                      size: 34,
                                    ),
                                  ),

                                  const SizedBox(height: 20),

                                  const Text(
                                    'Authentication required',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),

                                  const SizedBox(height: 10),

                                  const Text(
                                    'Authenticate to access your SplitMitra account.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.5,
                                      color: Colors.white70,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),

                                  const SizedBox(height: 24),

                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      onPressed: _isAuthenticating
                                          ? null
                                          : () {
                                              setState(() {
                                                _biometricFailed = false;
                                              });
                                              _navigateIfReady();
                                            },
                                      icon: const Icon(Icons.fingerprint),
                                      label: const Text(
                                        'Try Again',
                                        style: TextStyle(
                                          fontSize: 15,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor:
                                            appColors.cardGradientStart,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
