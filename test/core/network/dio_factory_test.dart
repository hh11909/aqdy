import 'package:aqdy/core/config/app_config.dart';
import 'package:aqdy/core/network/dio_factory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('creates Dio with the configured URL and timeouts', () {
    final config = AppConfig.resolve(
      environmentName: 'dev',
      rawBaseUrl: 'https://dev.example.test',
    );

    final dio = DioFactory(config).create();
    addTearDown(() => dio.close());

    expect(dio.options.baseUrl, 'https://dev.example.test');
    expect(dio.options.connectTimeout, const Duration(seconds: 15));
    expect(dio.options.sendTimeout, const Duration(seconds: 30));
    expect(dio.options.receiveTimeout, const Duration(seconds: 60));
  });

  test('throws when networking is used without a backend', () {
    final config = AppConfig.resolve(environmentName: 'dev');

    expect(
          () => DioFactory(config).create(),
      throwsStateError,
    );
  });
}
