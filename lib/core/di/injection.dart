import 'package:aqdy/core/config/app_config.dart';
import 'package:aqdy/core/network/api_client.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:aqdy/core/network/dio_factory.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:aqdy/core/services/storage/flutter_secure_store.dart';
import 'package:aqdy/core/services/storage/preferences_store.dart';
import 'package:aqdy/core/services/storage/secure_store.dart';
import 'package:aqdy/core/services/storage/shared_preferences_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

final getIt = GetIt.instance;

/// Registers dependencies owned by core.
///
/// Feature dependencies are registered separately by each feature's own
/// registration function and composed in bootstrap.dart.
Future<void> configureCoreDependencies() async {
  // Read configuration eagerly so invalid production configuration fails
  // during application startup.
  final appConfig = AppConfig.fromEnvironment();

  getIt.registerSingleton<AppConfig>(appConfig);

  getIt.registerSingleton<DioExceptionMapper>(const DioExceptionMapper());

  // Dio is not created until real networking is first requested.
  // Therefore, frontend-only development works without BASE_URL.
  getIt.registerLazySingleton<Dio>(
    () => DioFactory(getIt<AppConfig>()).create(),
  );

  getIt.registerLazySingleton<ApiClient>(
    () => ApiClient(getIt<Dio>(), getIt<DioExceptionMapper>()),
  );

  getIt.registerLazySingleton<PreferencesStore>(
    () => SharedPreferencesStore(SharedPreferencesAsync()),
  );
  getIt.registerSingleton<SecureStore>(
    const FlutterSecureStore(FlutterSecureStorage()),
  );
  // Register storage, logging, notification, and preference services here
  // after their implementations are added.
}
