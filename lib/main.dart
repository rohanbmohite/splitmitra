import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:splitmitra/app.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/privacy/consent_service.dart';
import 'package:splitmitra/firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await EasyLocalization.ensureInitialized();
  await setupServiceLocator();
  await getIt<ConsentService>().applyStoredConsent();
  runApp(
    EasyLocalization(
      supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      child: const SplitSathiApp(),
    ),
  );
}
