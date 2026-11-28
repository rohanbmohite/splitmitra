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
    on<AuthLogoutRequested>(_onLogoutRequested);
  }

  Future<void> _onAuthCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    final user = _authRepository.currentUser;
    if (user != null) {
      await _authRepository.ensureUserProfileExists(user);
      emit(state.copyWith(status: AuthStatus.authenticated, user: user));
    } else {
      emit(state.copyWith(status: AuthStatus.unauthenticated));
    }
  }

  Future<void> _onSignUpRequested(
    AuthSignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading));
    try {
      final user = await _authRepository.signUp(
        name: event.name,
        email: event.email,
        password: event.password,
      );
      emit(state.copyWith(status: AuthStatus.authenticated, user: user));
      getIt<AnalyticsService>().logSignUp();
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.error,
          errorMessage: _mapErrorToMessage(e),
        ),
      );
    }
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading));
    try {
      final user = await _authRepository.login(
        email: event.email,
        password: event.password,
      );
      if (user != null) {
        await _authRepository.ensureUserProfileExists(user);
      }
      emit(state.copyWith(status: AuthStatus.authenticated, user: user));
      getIt<AnalyticsService>().logLogin();
      getIt<ConsentService>().syncIdentity(user?.uid);
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.error,
          errorMessage: _mapErrorToMessage(e),
        ),
      );
    }
  }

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
    emit(state.copyWith(status: AuthStatus.unauthenticated, user: null));
  }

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
    }
    return 'Something went wrong. Please try again.';
  }
}
