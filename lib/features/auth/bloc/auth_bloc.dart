import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/privacy/consent_service.dart';
import 'package:splitmitra/features/auth/bloc/auth_event.dart';
import 'package:splitmitra/features/auth/bloc/auth_state.dart';
import 'package:splitmitra/features/auth/repository/auth_repository.dart';
import 'package:splitmitra/features/groups/bloc/group_bloc.dart';
import 'package:splitmitra/features/home/cubit/home_summary_cubit.dart';
import 'package:splitmitra/features/notifications/bloc/notification_bloc.dart';
import 'package:splitmitra/services/analytics_service.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;
  AuthBloc({required AuthRepository authRepository})
    : _authRepository = authRepository,
      super(const AuthState()) {
    on<AuthCheckRequested>(_onAuthCheckRequested);
    on<AuthSignUpRequested>(_onSignUpRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthEmailVerificationCheckRequested>(_onEmailVerificationCheckRequested);
    on<AuthEmailVerificationResendRequested>(
      _onEmailVerificationResendRequested,
    );
    on<AuthLogoutRequested>(_onLogoutRequested);
  }

  // ------------------------------------------------------------------
  // Initial authentication check
  // ------------------------------------------------------------------

  Future<void> _onAuthCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading));

    try {
      final user = await _authRepository.reloadCurrentUser();

      if (user == null) {
        emit(
          state.copyWith(
            status: AuthStatus.unauthenticated,
            clearUser: true,
            clearError: true,
          ),
        );
        return;
      }

      await _authRepository.ensureUserProfileExists(user);

      if (user.emailVerified) {
        emit(
          state.copyWith(
            status: AuthStatus.authenticated,
            user: user,
            clearError: true,
            clearInfo: true,
          ),
        );

        getIt<ConsentService>().syncIdentity(user.uid);
      } else {
        emit(
          state.copyWith(
            status: AuthStatus.emailVerificationRequired,
            user: user,
            clearError: true,
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.error,
          errorMessage: _mapErrorToMessage(e),
        ),
      );
    }
  }

  // ------------------------------------------------------------------
  // Sign up
  // ------------------------------------------------------------------

  Future<void> _onSignUpRequested(
    AuthSignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(
        status: AuthStatus.loading,
        clearError: true,
        clearInfo: true,
      ),
    );

    try {
      final user = await _authRepository.signUp(
        name: event.name,
        email: event.email,
        password: event.password,
      );

      if (user == null) {
        throw Exception('Unable to create account.');
      }

      await _authRepository.ensureUserProfileExists(user);

      getIt<AnalyticsService>().logSignUp();

      emit(
        state.copyWith(
          status: user.emailVerified
              ? AuthStatus.authenticated
              : AuthStatus.emailVerificationRequired,
          user: user,
          clearError: true,
        ),
      );

      if (user.emailVerified) {
        getIt<ConsentService>().syncIdentity(user.uid);
      }
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.error,
          errorMessage: _mapErrorToMessage(e),
        ),
      );
    }
  }

  // ------------------------------------------------------------------
  // Login
  // ------------------------------------------------------------------

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(
        status: AuthStatus.loading,
        clearError: true,
        clearInfo: true,
      ),
    );

    try {
      final signedInUser = await _authRepository.login(
        email: event.email,
        password: event.password,
      );

      if (signedInUser == null) {
        throw Exception('Unable to sign in.');
      }

      // Refresh the Firebase user before checking emailVerified.
      final user = await _authRepository.reloadCurrentUser();

      if (user == null) {
        throw Exception('Unable to retrieve signed-in user.');
      }

      await _authRepository.ensureUserProfileExists(user);

      if (user.emailVerified) {
        emit(
          state.copyWith(
            status: AuthStatus.authenticated,
            user: user,
            clearError: true,
          ),
        );

        getIt<AnalyticsService>().logLogin();
        getIt<ConsentService>().syncIdentity(user.uid);
      } else {
        emit(
          state.copyWith(
            status: AuthStatus.emailVerificationRequired,
            user: user,
            clearError: true,
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.error,
          errorMessage: _mapErrorToMessage(e),
        ),
      );
    }
  }

  // ------------------------------------------------------------------
  // Check email verification
  // ------------------------------------------------------------------

  Future<void> _onEmailVerificationCheckRequested(
    AuthEmailVerificationCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(
        status: AuthStatus.loading,
        clearError: true,
        clearInfo: true,
      ),
    );

    try {
      final user = await _authRepository.reloadCurrentUser();

      if (user == null) {
        emit(
          state.copyWith(status: AuthStatus.unauthenticated, clearUser: true),
        );
        return;
      }

      if (user.emailVerified) {
        await _authRepository.ensureUserProfileExists(user);

        emit(
          state.copyWith(
            status: AuthStatus.authenticated,
            user: user,
            clearError: true,
            infoMessage: 'Email verified successfully!',
          ),
        );

        getIt<ConsentService>().commitPendingConsent(user.uid);
        getIt<ConsentService>().syncIdentity(user.uid);
      } else {
        emit(
          state.copyWith(
            status: AuthStatus.emailVerificationRequired,
            user: user,
            infoMessage:
                'Your email is not verified yet. Please check your inbox.',
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.emailVerificationRequired,
          errorMessage: _mapErrorToMessage(e),
        ),
      );
    }
  }

  // ------------------------------------------------------------------
  // Resend verification email
  // ------------------------------------------------------------------

  Future<void> _onEmailVerificationResendRequested(
    AuthEmailVerificationResendRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(
        status: AuthStatus.loading,
        clearError: true,
        clearInfo: true,
      ),
    );

    try {
      await _authRepository.sendEmailVerification();

      emit(
        state.copyWith(
          status: AuthStatus.emailVerificationRequired,
          infoMessage: 'Verification email sent. Please check your inbox.',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.emailVerificationRequired,
          errorMessage: _mapErrorToMessage(e),
        ),
      );
    }
  }

  // ------------------------------------------------------------------
  // Logout
  // ------------------------------------------------------------------

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await getIt<GroupBloc>().resetSubscription();
    await getIt<NotificationBloc>().resetSubscription();
    await getIt<HomeSummaryCubit>().resetSubscriptions();

    await _authRepository.logout();

    getIt<AnalyticsService>().logLogout();
    getIt<ConsentService>().clearIdentity();

    emit(
      state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        clearError: true,
        clearInfo: true,
      ),
    );
  }

  // ------------------------------------------------------------------
  // Error mapping
  // ------------------------------------------------------------------

  String _mapErrorToMessage(Object error) {
    final message = error.toString();

    if (message.contains('email-already-in-use')) {
      return 'This email is already registered.';
    } else if (message.contains('weak-password')) {
      return 'Password is too weak (minimum 6 characters).';
    } else if (message.contains('user-not-found') ||
        message.contains('wrong-password') ||
        message.contains('invalid-credential')) {
      return 'Invalid email or password.';
    } else if (message.contains('invalid-email')) {
      return 'Please enter a valid email address.';
    } else if (message.contains('too-many-requests')) {
      return 'Too many attempts. Please try again later.';
    } else if (message.contains('network-request-failed')) {
      return 'Please check your internet connection.';
    }

    return 'Something went wrong. Please try again.';
  }
}
