import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:splitmitra/core/privacy/consent_service.dart';
import 'package:splitmitra/core/security/biometric_service.dart';
import 'package:splitmitra/core/theme/theme_cubit.dart';
import 'package:splitmitra/core/utils/app_info_service.dart';
import 'package:splitmitra/core/utils/connectivity_cubit.dart';
import 'package:splitmitra/features/auth/bloc/auth_bloc.dart';
import 'package:splitmitra/features/auth/repository/auth_repository.dart';
import 'package:splitmitra/features/expenses/bloc/expense_bloc.dart';
import 'package:splitmitra/features/expenses/cubit/add_expense_form_cubit.dart';
import 'package:splitmitra/features/expenses/repository/expense_repository.dart';
import 'package:splitmitra/features/groups/bloc/group_bloc.dart';
import 'package:splitmitra/features/groups/cubit/create_group_form_cubit.dart';
import 'package:splitmitra/features/groups/cubit/group_detail_cubit.dart';
import 'package:splitmitra/features/groups/repository/group_repository.dart';
import 'package:splitmitra/features/home/cubit/home_summary_cubit.dart';
import 'package:splitmitra/features/insights/cubit/insights_cubit.dart';
import 'package:splitmitra/features/notifications/bloc/notification_bloc.dart';
import 'package:splitmitra/features/notifications/repository/notification_repository.dart';
import 'package:splitmitra/features/profile/cubit/settings_cubit.dart';
import 'package:splitmitra/features/profile/repository/account_data_repository.dart';
import 'package:splitmitra/features/profile/repository/profile_repository.dart';
import 'package:splitmitra/services/analytics_service.dart';

final getIt = GetIt.instance;
Future<void> setupServiceLocator() async {
  // Firebase instances
  getIt.registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance);
  getIt.registerLazySingleton<FirebaseFirestore>(
    () => FirebaseFirestore.instance,
  );

  // Cubits/Blocs
  getIt.registerLazySingleton<ThemeCubit>(() => ThemeCubit());

  // Repositories
  getIt.registerLazySingleton<AuthRepository>(
    () => AuthRepository(
      firebaseAuth: getIt<FirebaseAuth>(),
      firestore: getIt<FirebaseFirestore>(),
    ),
  );

  getIt.registerLazySingleton<AuthBloc>(
    () => AuthBloc(authRepository: getIt<AuthRepository>()),
  );

  getIt.registerLazySingleton<GroupRepository>(
    () => GroupRepository(firestore: getIt<FirebaseFirestore>()),
  );

  getIt.registerLazySingleton<GroupBloc>(
    () => GroupBloc(groupRepository: getIt<GroupRepository>()),
  );

  getIt.registerFactory<CreateGroupFormCubit>(
    () => CreateGroupFormCubit(groupRepository: getIt<GroupRepository>()),
  );

  getIt.registerFactory<GroupDetailCubit>(
    () => GroupDetailCubit(
      groupRepository: getIt<GroupRepository>(),
      expenseRepository: getIt<ExpenseRepository>(),
    ),
  );

  getIt.registerLazySingleton<ExpenseRepository>(
    () => ExpenseRepository(firestore: getIt<FirebaseFirestore>()),
  );

  getIt.registerFactory<ExpenseBloc>(
    () => ExpenseBloc(expenseRepository: getIt<ExpenseRepository>()),
  );

  getIt.registerFactory<AddExpenseFormCubit>(
    () => AddExpenseFormCubit(
      expenseRepository: getIt<ExpenseRepository>(),
      notificationRepository: getIt<NotificationRepository>(),
    ),
  );

  getIt.registerLazySingleton<NotificationRepository>(
    () => NotificationRepository(firestore: getIt<FirebaseFirestore>()),
  );

  getIt.registerLazySingleton<NotificationBloc>(
    () => NotificationBloc(
      notificationRepository: getIt<NotificationRepository>(),
    ),
  );

  getIt.registerFactory<InsightsCubit>(
    () => InsightsCubit(expenseRepository: getIt<ExpenseRepository>()),
  );

  getIt.registerLazySingleton<ProfileRepository>(
    () => ProfileRepository(firestore: getIt<FirebaseFirestore>()),
  );

  getIt.registerLazySingleton<BiometricService>(() => BiometricService());

  getIt.registerFactory<SettingsCubit>(
    () => SettingsCubit(
      biometricService: getIt<BiometricService>(),
      consentService: getIt<ConsentService>(),
    ),
  );

  getIt.registerLazySingleton<ConnectivityCubit>(() => ConnectivityCubit());

  getIt.registerLazySingleton<HomeSummaryCubit>(
    () => HomeSummaryCubit(expenseRepository: getIt<ExpenseRepository>()),
  );

  getIt.registerLazySingleton<AppInfoService>(() => AppInfoService());

  getIt.registerLazySingleton<AnalyticsService>(() => AnalyticsService());

  getIt.registerLazySingleton<ConsentService>(() => ConsentService());

  getIt.registerLazySingleton<AccountDataRepository>(
    () => AccountDataRepository(firestore: getIt<FirebaseFirestore>()),
  );
}
