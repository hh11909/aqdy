enum AppEnvironment { dev, staging, prod }

class AppConfig {
  const AppConfig._({
    required this.environment,
    this.baseUrl,
  });

  factory AppConfig.fromEnvironment() {
    const isRelease = bool.fromEnvironment('dart.vm.product');
    const defaultEnvironment = isRelease ? 'prod' : 'dev';

    const environmentName = String.fromEnvironment(
      'ENV',
      defaultValue: defaultEnvironment,
    );
    const rawBaseUrl = String.fromEnvironment('BASE_URL');

    return AppConfig.resolve(
      environmentName: environmentName,
      rawBaseUrl: rawBaseUrl,
    );
  }

  /// Separate from [fromEnvironment] so configuration parsing can be tested.
  factory AppConfig.resolve({
    required String environmentName,
    String rawBaseUrl = '',
  }) {
    final normalizedEnvironment = environmentName.trim().toLowerCase();

    final environment = switch (normalizedEnvironment) {
      'dev' => AppEnvironment.dev,
      'staging' => AppEnvironment.staging,
      'prod' => AppEnvironment.prod,
      _ => throw FormatException(
        'Invalid ENV "$environmentName". Use dev, staging, or prod.',
      ),
    };

    final rawUrl = rawBaseUrl.trim();
    final uri = rawUrl.isEmpty ? null : Uri.tryParse(rawUrl);

    if (rawUrl.isNotEmpty && (uri == null || !_isValidUrl(uri))) {
      throw FormatException('Invalid BASE_URL "$rawBaseUrl".');
    }

    if (environment == AppEnvironment.prod && uri == null) {
      throw const FormatException(
        'BASE_URL is required when ENV=prod.',
      );
    }

    if (environment != AppEnvironment.dev &&
        uri != null &&
        uri.scheme != 'https') {
      throw const FormatException(
        'BASE_URL must use HTTPS outside development.',
      );
    }

    return AppConfig._(
      environment: environment,
      baseUrl: uri,
    );
  }

  final AppEnvironment environment;

  /// Null while no backend is available.
  final Uri? baseUrl;

  bool get isProduction => environment == AppEnvironment.prod;
  bool get enableLogging => !isProduction;
  bool get hasBackend => baseUrl != null;

  /// Used by DioFactory only when real networking is requested.
  Uri get requiredBaseUrl {
    final url = baseUrl;
    if (url == null) {
      throw StateError(
        'Backend is not configured. Provide BASE_URL using --dart-define.',
      );
    }
    return url;
  }

  static bool _isValidUrl(Uri uri) {
    return (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment;
  }
}
//Later, when a backend exists, configure it without changing Dart code:
// flutter run --dart-define=ENV=dev --dart-define=BASE_URL=http://10.0.2.2:8000
