import 'package:aqdy/core/config/app_config.dart';
import 'package:dio/dio.dart';

class DioFactory {
  const DioFactory(this._config);

  final AppConfig _config;

  Dio create() {
    return Dio(
      BaseOptions(
        baseUrl: _config.requiredBaseUrl.toString(),
        connectTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );

    // Add authentication and safely redacted logging interceptors later.
    // Never log request/response bodies containing contracts or credentials.
  }
}
