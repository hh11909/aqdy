enum AppEnvironment { dev, staging, prod }

class AppConfig {
  const AppConfig({
    required this.environment,
    required this.baseUrl,
    required this.enableLogging,
  });

  final AppEnvironment environment;
  final String baseUrl;
  final bool enableLogging;

  bool get isProduction => environment == AppEnvironment.prod;

  factory AppConfig.fromEnvironment() {
    const envName = String.fromEnvironment('ENV', defaultValue: 'dev');
    const customUrl = String.fromEnvironment('BASE_URL');

    final environment = switch (envName) {
      'prod' => AppEnvironment.prod,
      'staging' => AppEnvironment.staging,
      _ => AppEnvironment.dev,
    };

    final baseUrl = customUrl.isNotEmpty
        ? customUrl
        : switch (environment) {
      AppEnvironment.dev => 'https://dev-api.example.com',
      AppEnvironment.staging => 'https://staging-api.example.com',
      AppEnvironment.prod => 'https://api.example.com',
    };

    return AppConfig(
      environment: environment,
      baseUrl: baseUrl,
      enableLogging: environment != AppEnvironment.prod,
    );
  }
}
