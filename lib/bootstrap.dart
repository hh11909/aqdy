// PROTECTED shared file. Change only via PR proposal (see AGENTS.md).
//
// bootstrap.dart has ONE job: everything that must happen BEFORE the first frame,
// then call runApp. No widgets, no routes, no themes here.

import 'dart:developer';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';
import 'package:aqdy/core/di/injection.dart';

Future<void> bootstrap(Widget Function() builder) async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Global error handling. Log the error only: never log contract contents.
  FlutterError.onError = (details) {
    log(details.exceptionAsString(), stackTrace: details.stack, name: 'FlutterError');
    // TODO: report to your crash service
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    log('$error', stackTrace: stack, name: 'PlatformError');
    return true; // handled
  };

  // 2. Bloc observer: logs transitions/errors for every Bloc and Cubit.
  //    Keep it free of state payloads (they can contain contract text).
  // Bloc.observer = AppBlocObserver();

  // 3. SDKs that must be ready before the UI (uncomment what you use).
  // await Firebase.initializeApp();
  // await LocalNotificationService.init(); // reminders + "analysis complete" alerts

  // 4. Dependency injection (make setupDI return Future<void>).
  // await setupDI();
  await configureCoreDependencies();

  runApp(builder());
}
