import 'package:aqdy/core/config/app_config.dart';
import 'package:aqdy/core/di/injection.dart';
import 'package:aqdy/core/network/api_client.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() async {
    await getIt.reset();
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('registers core dependencies without initializing networking', () async {
    await configureCoreDependencies();

    expect(getIt.isRegistered<AppConfig>(), isTrue);
    expect(getIt.isRegistered<DioExceptionMapper>(), isTrue);
    expect(getIt.isRegistered<Dio>(), isTrue);
    expect(getIt.isRegistered<ApiClient>(), isTrue);

    // Reaching this point without BASE_URL proves Dio was not created.
    expect(getIt<AppConfig>().hasBackend, isFalse);
    expect(getIt<AppConfig>(), same(getIt<AppConfig>()));
    expect(
      getIt<DioExceptionMapper>(),
      same(getIt<DioExceptionMapper>()),
    );
  });

  test('resolving ApiClient without BASE_URL throws a clear error', () async {
    await configureCoreDependencies();

    expect(
          () => getIt<ApiClient>(),
      throwsStateError,
    );
  });
}
