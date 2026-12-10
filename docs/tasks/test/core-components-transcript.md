# Aqdy Core Foundation — Conversation Transcript

- **Saved:** 2026-12-10
- **Branch when archived:** `test/core-components`
- **Scope:** Chronological user questions and assistant answers concerning repository inspection and the core-foundation plan.
- **Note:** Internal tool activity is not reproduced. Visible answers, proposed code, and user-provided command output are preserved. No secrets or real contract documents were part of the conversation.

---

## 1. Initial repository inspection

### User

inspect the files

### Assistant

The repository was inspected read-only: root files, `AGENTS.md`, `README.md`, `pubspec.yaml`, analysis options, `lib/`, `test/`, and Git state.

### User

continue

### Assistant

No `lib/features/` exists yet; the app is a starter with the core error pattern (`Failure` sealed `Equatable` + Server/Cache/Network/ValidationFailure). Git is on `core/error` with uncommitted changes to protected `lib/core/error/*`, `pubspec.yaml`, and `pubspec.lock` that I did not make. Per AGENTS, I won’t branch or code until you specify the feature/task and how to handle those protected changes. Ready to start `docs/tasks/<branch>.md` and tests-first implementation once assigned.

---

## 2. Reviewing `lib/core/error`

### User

is there any problem in lib/core/error ?

### Assistant

No Dart issues: `flutter analyze --no-pub lib/core/error` reports **“No issues found!”** The class hierarchy is valid; missing `NetworkException`/`ValidationException` is not inherently wrong, though custom `toString()` methods would improve logging.

**Real Git issue:** both error files are staged as **empty** (`AM`), while their actual contents are unstaged. The required `equatable` dependency changes are also unstaged—committing now would record empty files and omit the dependency. No files were changed.

---

## 3. Planning core before feature development

### User

inspect the files, i need to build lib/core by my self, but i need you to make a plan helping me to make the files that will be needed before i give the tasks of each feature to the other team members

### Assistant

## Inspection findings

- `lib/core/` currently contains only `error/exceptions.dart`, `error/failures.dart`, and generated `l10n/l10n.dart`; the other core directories are empty.
- `core/config/app_config.dart` exists only on the local `core/config` branch and still uses `example.com` placeholders.
- `lib/shared/` and `lib/features/` have no implementation files. `app.dart` is still the counter demo.
- Your local branches are behind `origin/develop`, which adds CI and replaces the Material import with `material_ui`. Preserve that package and the new `equatable` dependency when integrating.
- The localization generator supports **feature ARBs only**. Avoid core user-facing strings initially or deliberately extend the generator later.
- The empty `lib/core/constansts/` directory is misspelled; use `constants/` for any genuinely global constants.

## Recommended file plan

```text
lib/core/
├── config/
│   └── app_config.dart
├── contracts/
│   ├── auth_token_provider.dart
│   ├── session_contract.dart
│   ├── contract_lookup.dart
│   └── entitlement_provider.dart
├── error/
│   ├── exceptions.dart
│   ├── failures.dart
│   ├── failure_mapper.dart
│   └── result.dart
├── network/
│   ├── api_client.dart
│   ├── dio_factory.dart
│   ├── auth_interceptor.dart
│   ├── dio_exception_mapper.dart
│   └── network_logger.dart
├── services/
│   ├── storage/
│   │   ├── preferences_store.dart
│   │   ├── shared_preferences_store.dart
│   │   ├── secure_store.dart
│   │   └── flutter_secure_store.dart
│   ├── logging/
│   │   ├── app_logger.dart
│   │   └── app_bloc_observer.dart
│   └── notifications/
│       ├── notification_payload.dart
│       ├── notification_gateway.dart
│       └── local_notification_gateway.dart
├── app_preferences/
│   ├── app_preferences_cubit.dart
│   └── app_preferences_state.dart
├── di/
│   └── injection.dart
├── router/
│   ├── app_routes.dart
│   └── app_router.dart
├── theme/
│   └── app_theme.dart
└── l10n/
    └── l10n.dart                 # generated; never hand-edit

lib/shared/models/
├── account_summary.dart
├── contract_summary.dart
├── risk_level.dart
└── entitlements.dart
```

Do not create speculative utilities or shared widgets until at least two features need them.

## Implementation order

### 1. Stabilize the base and public conventions

- Integrate the latest `origin/develop` deliberately, resolving the existing uncommitted error/pubspec work without discarding anything.
- Review `core/config/app_config.dart`; supply real environment URLs and keep secrets out of the app.
- Finalize dependencies before feature branches begin. Recommended core additions:
  - `go_router`
  - `shared_preferences`
  - `flutter_secure_storage`
  - `flutter_local_notifications` and `timezone`
  - `bloc_test` and `mocktail` as dev dependencies
- Push-provider dependencies remain undecided until you choose Firebase or another provider.

### 2. Establish error handling first

- Keep typed data exceptions in `exceptions.dart`.
- Change `Failure` from `sealed` to an extendable abstract base if features should define domain failures such as `InvalidCredentialsFailure`. The current sealed class prevents that outside its own file.
- Add a small sealed `Result<T>` with success/failure variants instead of introducing a functional-programming package.
- Preserve useful error codes/status codes; raw server messages must not automatically become UI text.
- Standardize the flow:

```text
Dio error → typed core exception → repository → Result<entity>/Failure → Cubit
```

Tests: exception mapping, status preservation, result behavior, and failure equality.

### 3. Build storage, preferences, and theme

- `PreferencesStore`: simple persisted preferences such as theme and locale.
- `SecureStore`: credentials/tokens only; no contracts, card details, or CVV.
- `AppPreferencesCubit`: core-owned app-wide `ThemeMode` and `Locale`, with sealed Equatable states. The settings feature should provide controls for this Cubit rather than creating a competing app-state Cubit.
- `AppTheme`: light/dark themes, color schemes, typography, inputs, buttons, cards, dialogs, and drawer styling using the project’s `material_ui` import.
- Configure EN/AR supported locales; let `MaterialApp` handle LTR/RTL directionality.

Tests: preference persistence, Cubit transitions, light/dark theme smoke tests, and Arabic RTL directionality.

### 4. Build safe networking and logging

- `DioFactory`: base URL, timeouts, interceptors, and JSON configuration.
- `AuthInterceptor`: obtains tokens through `AuthTokenProvider`; core must not import auth.
- Handle 401 through a callback/port rather than hardcoding logout behavior.
- `ApiClient`: JSON requests and multipart uploads; add download and streaming APIs according to the final backend contract.
- Logging must never include request/response bodies, authorization headers, tokens, contract text, uploaded files, or payment information.
- `AppBlocObserver` should log event/Cubit type names only, never state payloads.

Tests: header injection, 401 behavior, Dio error mapping, upload/download behavior, and log redaction.

### 5. Add cross-feature contracts, DI, and routing

Keep these contracts small:

| Contract/model | Producer | Consumers |
|---|---|---|
| `AuthTokenProvider`, `SessionContract` | auth | network, router, settings |
| `ContractLookup`, `ContractSummary` | history | reminders, drawer composition |
| `EntitlementProvider`, `Entitlements` | subscription | chat, reminders, settings |
| `NotificationGateway` | core infrastructure | notifications, reminders |

- Shared models must contain IDs and summaries only—never complete contract contents.
- `configureCoreDependencies()` registers core services. Each feature exposes its own registration function and binds its implementations to core ports.
- The composition root imports features; **core must never import features**.
- `AppRoutes` owns stable paths such as:
  - `/auth/login`, `/auth/signup`
  - `/chat`, `/chat/:sessionId`
  - `/notifications`, `/reminders`
  - `/settings`, `/subscription`
- `AppRouter` accepts feature routes and session-aware redirect hooks without importing feature pages.
- Notification taps resolve through route builders such as `AppRoutes.chat(sessionId)`, avoiding a notifications → chat import.
- Compose the drawer/app shell at the protected root using slots/callbacks; history owns history content, not the entire application drawer.

Tests: DI resolution, route generation, unauthenticated redirects, notification deep links, and fake contract implementations.

### 6. Wire notifications and the application root

- `NotificationGateway` should cover initialization, permissions, immediate display, scheduling, cancellation, and tapped-notification payloads.
- Use one scheduling abstraction for both analysis-completion alerts and reminders.
- Add the push adapter only after selecting a provider; device-token API registration belongs to the notifications feature.
- `bootstrap.dart`: initialize config, storage, logging, notifications, core DI, then feature DI.
- `app.dart`: replace the counter with `MaterialApp.router`, global preferences, light/dark themes, localization, and routes.
- Replace the counter widget test with an app smoke test using fake routes/session dependencies.

## Explicitly keep out of core

Attachment allow-list UI, Markdown rendering, OCR/legal analysis, PDF export orchestration, history search/filtering, payment forms, subscription screens, and feature-specific entities remain in their features.

Before assigning feature tasks, also settle the backend authentication flow, AI streaming/async contract, push provider, billing provider, flattened-PDF ownership, and the E2EE protocol. HTTPS alone does not satisfy the specification’s encryption requirement.

No files were changed.

---

## 4. Environment configuration and backend URLs

### User

Review core/config/app_config.dart; supply real environment URLs and keep secrets out of the app.

### Assistant

`core/config/app_config.dart` is a good starting point, but it is **not ready for integration**:

- All three URLs are `example.com` placeholders.
- An unknown `ENV` silently falls back to `dev`, which could make a misconfigured release use the wrong backend.
- `BASE_URL` is not validated for HTTPS or correct formatting.
- No API keys, passwords, tokens, or other secrets should be added here or passed through `--dart-define`; compiled Flutter apps can be inspected. Store only public backend URLs and runtime user tokens in secure storage.

**Planned changes:** add strict environment/URL validation, fail fast on invalid release configuration, keep production logging disabled, and test dev/staging/prod selection plus custom URL overrides.

Please provide the real **dev, staging, and production API base URLs**—or confirm which environments actually exist—before implementation.

### User

are those URLS are something that i should get from a specific place or just write it from me?

### Assistant

You should **get the URLs from the deployed backend**, not invent them.

- **Production:** provided by your backend/hosting service after deployment, often through a domain such as `https://api.yourdomain.com`.
- **Development:** if running the backend locally, use its actual address and port—for example, Android Emulator commonly uses `http://10.0.2.2:8000`, while iOS Simulator uses `http://localhost:8000`.
- **Staging:** needed only if you have a separate staging backend deployment.
- If no backend exists yet, **do not make up production URLs**. Keep networking behind interfaces, use fakes during development, and add the real URLs after deployment.

If you own the backend, you create these URLs by deploying it and configuring its domain. Do you already have a backend, and which service is it hosted on?

### User

i don't have a backend yet

### Assistant

That’s fine—**do not invent any URLs yet**. Adjust the core plan for frontend-first development:

- Make `AppConfig.baseUrl` optional (`Uri?`) with a `hasBackend` flag.
- Allow development without a URL, but require a valid HTTPS URL for production builds.
- Register Dio/`ApiClient` lazily; attempting real networking without configuration should throw a clear `BackendNotConfiguredException`.
- Build theme, localization, routing, storage, errors, and local notifications normally.
- Let feature teams implement **domain logic and UI against repository interfaces with feature-owned fake implementations**.
- Defer real authentication, AI analysis, remote history, push notifications, billing, and endpoint-specific data sources until backend contracts exist.

When a backend is eventually deployed, add its URLs and replace fakes with remote repositories gradually.

**Recommended approach:** proceed with a frontend-first demo using clearly marked fake repositories. Is that how you want the feature teams to work?

### User

what is the code of app_config.dart should be?

### Assistant

Use this as the proposed content. It supports frontend-only development while preventing an unconfigured production build from silently running. **I have not written it to the file.**

```dart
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
```

Later, when a backend exists, configure it without changing Dart code:

```powershell
flutter run --dart-define=ENV=dev --dart-define=BASE_URL=http://10.0.2.2:8000
```

Tests should cover empty development configuration, valid custom URLs, invalid environments, missing production URLs, and rejection of non-HTTPS staging/production URLs.

### User

ok, i need to commit this change app_config.dart in git, can you recommend a message?

### Assistant

Recommended Conventional Commit message:

```text
feat(core/config): add environment-based app configuration
```

This covers `ENV`/`BASE_URL` parsing, optional backend configuration for frontend-only development, and production URL validation.

---

## 5. Dio and `ApiClient`

### User

what about Dio/ApiClient? where shiuld it be? how will it be written?

### Assistant

**Dio** is the third-party HTTP package. **ApiClient** is your thin application wrapper around Dio. Both belong in `lib/core/network/`, but endpoint-specific methods such as `login()` or `analyzeContract()` must remain in feature data sources.

```text
lib/core/network/
├── dio_factory.dart
├── dio_exception_mapper.dart
└── api_client.dart
```

Proposed implementation only—no files changed.

### 1. `dio_factory.dart`

Creates Dio only when real networking is requested. Until then, no backend URL is needed.

```dart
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
```

### 2. `dio_exception_mapper.dart`

Prevents Dio exceptions and sensitive response bodies from leaking into repositories and Cubits.

Add `NetworkException` alongside your existing core exceptions:

```dart
class NetworkException implements Exception {
  const NetworkException(this.message);

  final String message;
}
```

Then create the mapper:

```dart
import 'package:aqdy/core/error/exceptions.dart';
import 'package:dio/dio.dart';

class DioExceptionMapper {
  const DioExceptionMapper();

  Exception map(DioException error) {
    return switch (error.type) {
      DioExceptionType.badResponse => ServerException(
        'The server returned an error.',
        statusCode: error.response?.statusCode,
      ),
      DioExceptionType.badCertificate => const NetworkException(
        'The secure connection could not be verified.',
      ),
      DioExceptionType.cancel => const NetworkException(
        'The request was cancelled.',
      ),
      _ => const NetworkException(
        'A network error occurred.',
      ),
    };
  }
}
```

Repositories subsequently map `NetworkException` to `NetworkFailure` and `ServerException` to `ServerFailure`.

### 3. `api_client.dart`

Keep it generic; feature data sources supply paths and decode their own models.

```dart
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:dio/dio.dart';

class ApiClient {
  const ApiClient(
    this._dio,
    this._exceptionMapper,
  );

  final Dio _dio;
  final DioExceptionMapper _exceptionMapper;

  Future<Object?> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) {
    return _execute(
      () => _dio.get<Object?>(
        path,
        queryParameters: queryParameters,
      ),
    );
  }

  Future<Object?> post(String path, {Object? data}) {
    return _execute(
      () => _dio.post<Object?>(path, data: data),
    );
  }

  Future<Object?> put(String path, {Object? data}) {
    return _execute(
      () => _dio.put<Object?>(path, data: data),
    );
  }

  Future<Object?> patch(String path, {Object? data}) {
    return _execute(
      () => _dio.patch<Object?>(path, data: data),
    );
  }

  Future<Object?> delete(String path, {Object? data}) {
    return _execute(
      () => _dio.delete<Object?>(path, data: data),
    );
  }

  Future<Object?> _execute(
    Future<Response<Object?>> Function() request,
  ) async {
    try {
      final response = await request();
      return response.data;
    } on DioException catch (error) {
      throw _exceptionMapper.map(error);
    }
  }
}
```

### 4. Register lazily in `lib/core/di/injection.dart`

```dart
getIt
  ..registerLazySingleton<Dio>(
    () => DioFactory(getIt<AppConfig>()).create(),
  )
  ..registerLazySingleton<DioExceptionMapper>(
    () => const DioExceptionMapper(),
  )
  ..registerLazySingleton<ApiClient>(
    () => ApiClient(
      getIt<Dio>(),
      getIt<DioExceptionMapper>(),
    ),
  );
```

Because registration is lazy, fake repositories can run without a backend. Resolving `ApiClient` without `BASE_URL` will throw the clear configuration error from `AppConfig`.

Feature dependency flow should remain:

```text
Cubit → repository → remote data source → ApiClient → Dio
```

Add multipart upload, PDF download, streaming, authentication, and cancellation APIs only after their backend contracts are known.

---

## 6. Core dependency injection

### User

what is the content of lib/core/di/injection.dart will be?

### Assistant

At this stage, `injection.dart` should register **only implemented core services**. Keep networking lazy so frontend-only development works without a backend.

Proposed content—**not written to the file**:

```dart
import 'package:aqdy/core/config/app_config.dart';
import 'package:aqdy/core/network/api_client.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:aqdy/core/network/dio_factory.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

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

  getIt.registerSingleton<DioExceptionMapper>(
    const DioExceptionMapper(),
  );

  // Dio is not created until real networking is first requested.
  // Therefore, frontend-only development works without BASE_URL.
  getIt.registerLazySingleton<Dio>(
    () => DioFactory(
      getIt<AppConfig>(),
    ).create(),
  );

  getIt.registerLazySingleton<ApiClient>(
    () => ApiClient(
      getIt<Dio>(),
      getIt<DioExceptionMapper>(),
    ),
  );

  // Register storage, logging, notification, and preference services here
  // after their implementations are added.
}
```

`bootstrap.dart` will eventually call:

```dart
await configureCoreDependencies();
```

Later additions should follow the same pattern:

```dart
// Examples only; do not add until these classes exist.
getIt.registerSingleton<SecureStore>(secureStore);
getIt.registerSingleton<PreferencesStore>(preferencesStore);
getIt.registerLazySingleton<NotificationGateway>(
  () => getIt<LocalNotificationGateway>(),
);
getIt.registerLazySingleton<AppPreferencesCubit>(
  () => AppPreferencesCubit(getIt<PreferencesStore>()),
);
```

Each feature should expose something like `configureAuthDependencies()` and register its own repositories, data sources, and Cubits. Core must not import those features.

Use `getIt` in composition/DI code—not throughout widgets and domain logic. Cubits should receive repositories through constructors. Call configuration once during startup; tests should reset GetIt between test cases.

### User

where to add await configureCoreDependencies(); in bootstrap.dart?

### Assistant

Add the import at the top of `lib/bootstrap.dart`:

```dart
import 'package:aqdy/core/di/injection.dart';
```

Then replace the current **section 4 DI comment** with the call, immediately before `runApp`:

```dart
  // 4. Dependency injection.
  await configureCoreDependencies();

  runApp(builder());
```

The relevant order should be:

```dart
Future<void> bootstrap(Widget Function() builder) async {
  WidgetsFlutterBinding.ensureInitialized();

  // Global error handling and SDK initialization...

  await configureCoreDependencies();

  runApp(builder());
}
```

Keep it after `WidgetsFlutterBinding.ensureInitialized()` because later storage/notification registrations may require Flutter’s binding. `main.dart` does not need to change.

---

## 7. Review after implementing config/network/DI

### User

review the changes and tell me what is next to do

### Assistant

## Review result

Your new core code is structurally sound:

- `flutter test --no-pub` **passes**.
- No analyzer issues were reported in the new config/network/DI files.
- `AppConfig` correctly supports development without a backend and validates production configuration.
- Dio is lazy, so merely starting the app does not require `BASE_URL`.
- `configureCoreDependencies()` is correctly placed before `runApp()`.
- The working tree is clean.

Issues to address:

1. **Formatting:** five files need `dart format`:
   - `app_config.dart`
   - `injection.dart`
   - `api_client.dart`
   - `dio_exception_mapper.dart`
   - `bootstrap.dart`
2. **No tests exist for the new core modules.** Only the original counter test runs.
3. **Branch divergence:** local `develop` is **ahead 11, behind 9** relative to `origin/develop`. Integrate carefully, preserving both `equatable` and the remote `material_ui` dependency, plus your DI bootstrap call.
4. Full analysis reports four deprecation infos in the older `app.dart` and `widget_test.dart`; the remote changes appear intended to address these.
5. Minor cleanup: move the interceptor comment above `return` in `DioFactory`, and remove the obsolete `setupDI` comment from `bootstrap.dart`.

## What to do next

### 1. Finish and verify the current modules

Format only the changed files, reconcile with `origin/develop`, then add:

```text
test/core/config/app_config_test.dart
test/core/network/dio_factory_test.dart
test/core/network/dio_exception_mapper_test.dart
test/core/network/api_client_test.dart
test/core/di/injection_test.dart
```

Test configuration parsing, timeouts, response decoding, Dio exception mapping, lazy networking without `BASE_URL`, and production configuration failure. Use fake HTTP adapters—no backend is needed.

### 2. Finalize the error-handling contract

Before feature teams start, implement:

```text
lib/core/error/result.dart
lib/core/error/failure_mapper.dart
```

Also decide the `Failure` API now:

- Recommended: make `Failure` an extendable abstract class so features can define domain failures.
- Preserve `statusCode` in `ServerFailure`; currently it would be lost after mapping.
- Standardize repositories as returning `Result<T>` rather than letting data exceptions reach Cubits.

### 3. Continue the core roadmap

After errors and tests:

1. Preferences and secure-storage abstractions.
2. Light/dark theme and EN/AR app preferences.
3. Route constants, router factory, and feature-DI composition.
4. Minimal cross-feature models and ports.
5. Local-notification abstraction; defer push until a provider is chosen.
6. Replace the counter app and counter test with root integration tests.

**Immediate next task:** reconcile the branch, format the current files, and add tests for the config/network/DI work before starting another core module.

---

## 8. Config/network/DI test files

### User (the question was sent twice)

what is the content of each test file you mentioned?

```text
test/core/config/app_config_test.dart
test/core/network/dio_factory_test.dart
test/core/network/dio_exception_mapper_test.dart
test/core/network/api_client_test.dart
test/core/di/injection_test.dart
```

### Assistant

Below are proposed contents using only the existing `flutter_test`, Dio, and GetIt dependencies. **No files were written.**

### `test/core/config/app_config_test.dart`

```dart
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
```

### `test/core/network/dio_factory_test.dart`

```dart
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
```

### `test/core/network/dio_exception_mapper_test.dart`

```dart
import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mapper = DioExceptionMapper();

  test('badResponse maps to ServerException and preserves statusCode', () {
    final result = mapper.map(
      _dioError(
        DioExceptionType.badResponse,
        statusCode: 503,
      ),
    );

    expect(result, isA<ServerException>());

    final exception = result as ServerException;
    expect(exception.statusCode, 503);
    expect(exception.message, 'The server returned an error.');
    expect(exception.message, isNot(contains('sensitive')));
  });

  final networkErrorTypes = [
    DioExceptionType.connectionTimeout,
    DioExceptionType.sendTimeout,
    DioExceptionType.receiveTimeout,
    DioExceptionType.badCertificate,
    DioExceptionType.connectionError,
    DioExceptionType.unknown,
  ];

  for (final type in networkErrorTypes) {
    test('$type maps to NetworkException', () {
      final result = mapper.map(_dioError(type));

      expect(result, isA<NetworkException>());
    });
  }

  test('cancel maps to NetworkException', () {
    final result = mapper.map(_dioError(DioExceptionType.cancel));

    expect(result, isA<NetworkException>());
    expect((result as NetworkException).message, 'The request was cancelled.');
  });
}

DioException _dioError(
  DioExceptionType type, {
  int? statusCode,
}) {
  final requestOptions = RequestOptions(path: '/test');

  return DioException(
    requestOptions: requestOptions,
    type: type,
    response: statusCode == null
        ? null
        : Response<Object?>(
            requestOptions: requestOptions,
            statusCode: statusCode,
            data: 'sensitive response content',
          ),
  );
}
```

### `test/core/network/api_client_test.dart`

This uses a fake Dio adapter, so it performs no real network requests.

```dart
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/api_client.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Dio dio;
  late ApiClient client;
  late Future<ResponseBody> Function(RequestOptions options) handler;

  setUp(() {
    handler = (_) async => _jsonResponse({'ok': true});

    dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.httpClientAdapter = _FakeHttpClientAdapter(
      (options) => handler(options),
    );

    client = ApiClient(dio, const DioExceptionMapper());
  });

  tearDown(() {
    dio.close();
  });

  test('get returns decoded data and forwards query parameters', () async {
    late RequestOptions capturedOptions;

    handler = (options) async {
      capturedOptions = options;
      return _jsonResponse({'ok': true});
    };

    final result = await client.get(
      '/contracts',
      queryParameters: {'page': 1},
    );

    expect(result, {'ok': true});
    expect(capturedOptions.method, 'GET');
    expect(capturedOptions.path, '/contracts');
    expect(capturedOptions.queryParameters, {'page': 1});
  });

  test('post uses POST and returns decoded data', () async {
    late RequestOptions capturedOptions;

    handler = (options) async {
      capturedOptions = options;
      return _jsonResponse({'created': true});
    };

    final result = await client.post(
      '/items',
      data: {'name': 'Example'},
    );

    expect(result, {'created': true});
    expect(capturedOptions.method, 'POST');
  });

  test('put, patch, and delete use the correct HTTP methods', () async {
    final methods = <String>[];

    handler = (options) async {
      methods.add(options.method);
      return _jsonResponse({'ok': true});
    };

    await client.put('/items/1', data: {'name': 'Updated'});
    await client.patch('/items/1', data: {'name': 'Patched'});
    await client.delete('/items/1');

    expect(methods, ['PUT', 'PATCH', 'DELETE']);
  });

  test('maps bad responses to ServerException', () async {
    handler = (_) async => _jsonResponse(
      {'message': 'sensitive response content'},
      503,
    );

    await expectLater(
      client.get('/failure'),
      throwsA(
        isA<ServerException>().having(
          (error) => error.statusCode,
          'statusCode',
          503,
        ),
      ),
    );
  });

  test('maps connection errors to NetworkException', () async {
    handler = (options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    };

    await expectLater(
      client.get('/offline'),
      throwsA(isA<NetworkException>()),
    );
  });
}

ResponseBody _jsonResponse(
  Object? data, [
  int statusCode = 200,
]) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

final class _FakeHttpClientAdapter implements HttpClientAdapter {
  const _FakeHttpClientAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}
```

### `test/core/di/injection_test.dart`

These tests assume the test command is run without a `BASE_URL` dart-define.

```dart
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
```

After creating them, format these files and run:

```powershell
flutter test --no-pub test/core/
flutter analyze --no-pub
```

---

## 9. Test results and expected GetIt diagnostics

### User

The user ran `flutter test --no-pub test/core/`. During `injection_test.dart`, GetIt printed `Error while creating Dio` and `Error while creating ApiClient`, with stack traces beginning at `AppConfig.requiredBaseUrl`, passing through `DioFactory.create` and the DI factories, and ending in the test's `Throws.matchAsync` matcher. The final output was:

```text
00:03 +30: All tests passed!
PS ...> flutter analyze --no-pub
Analyzing aqdy...
No issues found! (ran in 14.3s)
```

### Assistant

Everything passed:

- **30 tests passed**
- **Analyzer reports no issues**
- The `Error while creating Dio/ApiClient` messages are **expected GetIt diagnostics**, not test failures. Your test intentionally resolves networking without `BASE_URL`, and the stack trace shows `Throws.matchAsync` catching the expected `StateError`.

You do not need to change production code. Keep the test unless the diagnostic output becomes too noisy; `dio_factory_test.dart` already covers the same missing-backend error independently.

### Next task

Finalize error handling with tests first:

```text
lib/core/error/result.dart
lib/core/error/failure_mapper.dart
test/core/error/result_test.dart
test/core/error/failure_mapper_test.dart
```

Recommended behavior:

- `Result<T>` has success and failure variants.
- `ServerException` → `ServerFailure`, preserving `statusCode`.
- `NetworkException` → `NetworkFailure`.
- `CacheException` → `CacheFailure`.
- Unexpected errors → a generic failure without exposing sensitive details.
- Make `Failure` extendable if features will define domain-specific failures.

After that, proceed to preferences and secure storage.

---

## 10. Result and failure-mapping files

### User

what is the content of each file of those?

```text
lib/core/error/result.dart
lib/core/error/failure_mapper.dart
test/core/error/result_test.dart
test/core/error/failure_mapper_test.dart
```

### Assistant

Proposed content only—**no files were changed**.

### Required update to `lib/core/error/failures.dart`

The mapper needs `UnknownFailure`, and preserving `statusCode` requires updating `ServerFailure`. Making `Failure` non-sealed also allows feature-specific failures.

```dart
import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

final class ServerFailure extends Failure {
  const ServerFailure(
    super.message, {
    this.statusCode,
  });

  final int? statusCode;

  @override
  List<Object?> get props => [message, statusCode];
}

final class CacheFailure extends Failure {
  const CacheFailure(super.message);
}

final class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

final class UnknownFailure extends Failure {
  const UnknownFailure(super.message);
}
```

### `lib/core/error/result.dart`

```dart
import 'package:aqdy/core/error/failures.dart';
import 'package:equatable/equatable.dart';

sealed class Result<T> extends Equatable {
  const Result._();

  const factory Result.success(T value) = Success<T>;

  const factory Result.failure(Failure failure) = ResultFailure<T>;

  R when<R>({
    required R Function(T value) success,
    required R Function(Failure failure) failure,
  }) {
    return switch (this) {
      Success<T>(value: final result) => success(result),
      ResultFailure<T>(failure: final resultFailure) => failure(
        resultFailure,
      ),
    };
  }
}

final class Success<T> extends Result<T> {
  const Success(this.value) : super._();

  final T value;

  @override
  List<Object?> get props => [value];
}

final class ResultFailure<T> extends Result<T> {
  const ResultFailure(this.failure) : super._();

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
```

### `lib/core/error/failure_mapper.dart`

```dart
import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/error/failures.dart';

class FailureMapper {
  const FailureMapper();

  Failure map(Object error) {
    if (error is ServerException) {
      return ServerFailure(
        error.message,
        statusCode: error.statusCode,
      );
    }

    if (error is NetworkException) {
      return NetworkFailure(error.message);
    }

    if (error is CacheException) {
      return CacheFailure(error.message);
    }

    // Useful when a repository already has a domain failure.
    if (error is Failure) {
      return error;
    }

    // Do not expose arbitrary error messages: they can contain sensitive data.
    return const UnknownFailure('An unexpected error occurred.');
  }
}
```

### `test/core/error/result_test.dart`

```dart
import 'package:aqdy/core/error/failures.dart';
import 'package:aqdy/core/error/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Success', () {
    test('stores the successful value', () {
      const result = Result<int>.success(42);

      expect(result, isA<Success<int>>());
      expect((result as Success<int>).value, 42);
    });

    test('when calls the success callback', () {
      const result = Result<int>.success(42);

      final output = result.when(
        success: (value) => 'success:$value',
        failure: (failure) => 'failure:${failure.message}',
      );

      expect(output, 'success:42');
    });

    test('equal values are equal', () {
      expect(
        const Result<int>.success(42),
        const Result<int>.success(42),
      );

      expect(
        const Result<int>.success(42),
        isNot(const Result<int>.success(43)),
      );
    });
  });

  group('ResultFailure', () {
    test('stores the failure', () {
      const failure = NetworkFailure('Offline');
      const result = Result<int>.failure(failure);

      expect(result, isA<ResultFailure<int>>());
      expect((result as ResultFailure<int>).failure, failure);
    });

    test('when calls the failure callback', () {
      const result = Result<int>.failure(
        ServerFailure('Unavailable', statusCode: 503),
      );

      final output = result.when(
        success: (value) => 'success:$value',
        failure: (failure) {
          final serverFailure = failure as ServerFailure;
          return '${failure.message}:${serverFailure.statusCode}';
        },
      );

      expect(output, 'Unavailable:503');
    });

    test('equal failures are equal', () {
      expect(
        const Result<int>.failure(NetworkFailure('Offline')),
        const Result<int>.failure(NetworkFailure('Offline')),
      );

      expect(
        const Result<int>.failure(NetworkFailure('Offline')),
        isNot(
          const Result<int>.failure(NetworkFailure('Timeout')),
        ),
      );
    });
  });
}
```

### `test/core/error/failure_mapper_test.dart`

```dart
import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/error/failure_mapper.dart';
import 'package:aqdy/core/error/failures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mapper = FailureMapper();

  test('maps ServerException and preserves message and statusCode', () {
    final result = mapper.map(
      const ServerException(
        'Server unavailable',
        statusCode: 503,
      ),
    );

    expect(result, isA<ServerFailure>());

    final failure = result as ServerFailure;
    expect(failure.message, 'Server unavailable');
    expect(failure.statusCode, 503);
  });

  test('maps NetworkException', () {
    final result = mapper.map(
      const NetworkException('No connection'),
    );

    expect(result, isA<NetworkFailure>());
    expect(result.message, 'No connection');
  });

  test('maps CacheException', () {
    final result = mapper.map(
      const CacheException('Cache unavailable'),
    );

    expect(result, isA<CacheFailure>());
    expect(result.message, 'Cache unavailable');
  });

  test('returns an existing Failure unchanged', () {
    const failure = ValidationFailure('Invalid input');

    final result = mapper.map(failure);

    expect(result, same(failure));
  });

  test('maps unexpected errors without exposing sensitive details', () {
    final result = mapper.map(
      Exception('Sensitive contract contents'),
    );

    expect(result, isA<UnknownFailure>());
    expect(result.message, 'An unexpected error occurred.');
    expect(result.message, isNot(contains('Sensitive contract contents')));
  });
}
```

After creating these files, run:

```powershell
flutter test --no-pub test/core/error/
flutter analyze --no-pub
```

---

## 11. Error-handling verification

### User (the same output was sent twice)

```text
flutter test --no-pub test/core/error/
00:03 +11: All tests passed!

flutter analyze --no-pub
Analyzing aqdy...
No issues found! (ran in 9.2s)
```

### Assistant

Error handling is now verified: **11 tests pass and analysis is clean**.

### Next module: storage

Planned files:

```text
lib/core/services/storage/
├── preferences_store.dart
├── shared_preferences_store.dart
├── secure_store.dart
└── flutter_secure_store.dart
```

- **PreferencesStore:** theme mode, language, and other non-sensitive preferences using `shared_preferences`.
- **SecureStore:** future authentication tokens using `flutter_secure_storage`.
- Never store contract contents, raw card details, or CVV in either service.
- Add unit tests and register the implementations lazily in DI afterward.

These require adding `shared_preferences` and `flutter_secure_storage` to `pubspec.yaml`. Do you want to proceed with those two packages?

---

## 12. Storage file proposals

### User

what is the content of each file?

### Assistant

Proposed content only—**no files were changed**. This version uses the modern `SharedPreferencesAsync` API.

### `lib/core/services/storage/preferences_store.dart`

```dart
/// Stores small, non-sensitive application preferences.
///
/// Never use this for authentication tokens, contracts, card details, or CVV.
abstract interface class PreferencesStore {
  Future<bool?> getBool(String key);

  Future<int?> getInt(String key);

  Future<String?> getString(String key);

  Future<void> setBool(String key, bool value);

  Future<void> setInt(String key, int value);

  Future<void> setString(String key, String value);

  Future<void> remove(String key);
}
```

### `lib/core/services/storage/shared_preferences_store.dart`

```dart
import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/services/storage/preferences_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesStore implements PreferencesStore {
  const SharedPreferencesStore(this._preferences);

  final SharedPreferencesAsync _preferences;

  @override
  Future<bool?> getBool(String key) {
    return _guard(() => _preferences.getBool(key));
  }

  @override
  Future<int?> getInt(String key) {
    return _guard(() => _preferences.getInt(key));
  }

  @override
  Future<String?> getString(String key) {
    return _guard(() => _preferences.getString(key));
  }

  @override
  Future<void> setBool(String key, bool value) {
    return _guard(() => _preferences.setBool(key, value));
  }

  @override
  Future<void> setInt(String key, int value) {
    return _guard(() => _preferences.setInt(key, value));
  }

  @override
  Future<void> setString(String key, String value) {
    return _guard(() => _preferences.setString(key, value));
  }

  @override
  Future<void> remove(String key) {
    return _guard(() => _preferences.remove(key));
  }

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on Exception {
      // Do not include preference values or plugin error details here.
      throw const CacheException('Preferences storage operation failed.');
    }
  }
}
```

### `lib/core/services/storage/secure_store.dart`

```dart
/// Stores small sensitive values such as authentication tokens.
///
/// Implementations must never log stored keys or values.
abstract interface class SecureStore {
  /// Returns null when no value exists for [key].
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}
```

### `lib/core/services/storage/flutter_secure_store.dart`

```dart
import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/services/storage/secure_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class FlutterSecureStore implements SecureStore {
  const FlutterSecureStore(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) {
    return _guard(() => _storage.read(key: key));
  }

  @override
  Future<void> write(String key, String value) {
    return _guard(
      () => _storage.write(
        key: key,
        value: value,
      ),
    );
  }

  @override
  Future<void> delete(String key) {
    return _guard(() => _storage.delete(key: key));
  }

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on Exception {
      // Never expose secure values or plugin error details.
      throw const CacheException('Secure storage operation failed.');
    }
  }
}
```

### DI registrations to add later

Inside `configureCoreDependencies()`:

```dart
getIt.registerSingleton<PreferencesStore>(
  SharedPreferencesStore(SharedPreferencesAsync()),
);

getIt.registerSingleton<SecureStore>(
  const FlutterSecureStore(FlutterSecureStorage()),
);
```

Required imports:

```dart
import 'package:aqdy/core/services/storage/flutter_secure_store.dart';
import 'package:aqdy/core/services/storage/preferences_store.dart';
import 'package:aqdy/core/services/storage/secure_store.dart';
import 'package:aqdy/core/services/storage/shared_preferences_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
```

After adding the packages and files, storage tests should verify reads, writes, deletion, missing values, and conversion of plugin failures into `CacheException` without exposing stored values.

---

## 13. Saving the conversation

### User

i need to save this conversation

### Assistant

I can save it, but the current **read-only plan mode** prevents me from creating a file.

Recommended: create `docs/core-foundation-guide.md` once editing is enabled, containing the architecture decisions, proposed code, test results, and remaining roadmap without repeated status messages.

Would you prefer:

1. **Organized guide** — cleaner and easier to follow.
2. **Full transcript** — every question and answer in chronological order.
3. **Both** — a full transcript plus a concise implementation guide.

### User

i need to save this conversation, i prefer the third option

### Assistant

The assistant began creating both documents under the current branch's `docs/tasks/test/` directory:

- `core-components.md` — concise implementation guide.
- `core-components-transcript.md` — this chronological transcript.

### User

continue

The archive was continued and completed without modifying application source code, dependencies, tests, or Git history.

---

## 14. Immediate next step after archiving

Implement and test the proposed storage abstractions, then register them in core DI. After storage, continue with app preferences and light/dark theme support, EN/AR localization behavior, routing, shared cross-feature contracts, and local notifications as described in the implementation guide.

