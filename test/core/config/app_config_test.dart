import 'package:aqdy/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig.resolve', () {
    test('allows development without a backend', () {
      final config = AppConfig.resolve(environmentName: 'dev');

      expect(config.environment, AppEnvironment.dev);
      expect(config.baseUrl, isNull);
      expect(config.hasBackend, isFalse);
      expect(config.isProduction, isFalse);
      expect(config.enableLogging, isTrue);
    });

    test('normalizes the environment and accepts an HTTPS URL', () {
      final config = AppConfig.resolve(
        environmentName: ' StAgInG ',
        rawBaseUrl: ' https://staging.example.test ',
      );

      expect(config.environment, AppEnvironment.staging);
      expect(config.baseUrl, Uri.parse('https://staging.example.test'));
      expect(config.hasBackend, isTrue);
      expect(config.requiredBaseUrl, config.baseUrl);
    });

    test('allows HTTP during development', () {
      final config = AppConfig.resolve(
        environmentName: 'dev',
        rawBaseUrl: 'http://10.0.2.2:8000',
      );

      expect(config.baseUrl, Uri.parse('http://10.0.2.2:8000'));
    });

    test('disables logging for production', () {
      final config = AppConfig.resolve(
        environmentName: 'prod',
        rawBaseUrl: 'https://api.example.test',
      );

      expect(config.isProduction, isTrue);
      expect(config.enableLogging, isFalse);
    });

    test('requires a production base URL', () {
      expect(
            () => AppConfig.resolve(environmentName: 'prod'),
        throwsFormatException,
      );
    });

    test('rejects HTTP outside development', () {
      for (final environment in ['staging', 'prod']) {
        expect(
              () => AppConfig.resolve(
            environmentName: environment,
            rawBaseUrl: 'http://api.example.test',
          ),
          throwsFormatException,
        );
      }
    });

    test('rejects an unknown environment', () {
      expect(
            () => AppConfig.resolve(environmentName: 'production'),
        throwsFormatException,
      );
    });

    final invalidUrls = [
      'not-a-url',
      'ftp://example.com',
      'https://user@example.com',
      'https://example.com?debug=true',
      'https://example.com#fragment',
    ];

    for (final url in invalidUrls) {
      test('rejects invalid BASE_URL: $url', () {
        expect(
              () => AppConfig.resolve(
            environmentName: 'dev',
            rawBaseUrl: url,
          ),
          throwsFormatException,
        );
      });
    }
  });

  test('requiredBaseUrl throws when no backend is configured', () {
    final config = AppConfig.resolve(environmentName: 'dev');

    expect(() => config.requiredBaseUrl, throwsStateError);
  });
}
