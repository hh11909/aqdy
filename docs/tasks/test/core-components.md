# Aqdy Core Foundation — Implementation Guide

- **Originally saved:** 2026-12-10
- **Last updated:** 2026-12-12
- **Original branch:** `test/core-components`
- **Purpose:** Preserve the decisions and implementation sequence discussed before assigning feature work to the team.

## 1. Current verified foundation

| Module | Files | State |
|---|---|---|
| Environment configuration | `lib/core/config/app_config.dart` | Implemented and tested |
| HTTP infrastructure | `lib/core/network/dio_factory.dart`, `dio_exception_mapper.dart`, `api_client.dart` | Implemented and tested with fake adapters |
| Dependency injection | `lib/core/di/injection.dart`, wired from `lib/bootstrap.dart` | Implemented and tested |
| Domain failures | `lib/core/error/exceptions.dart`, `failures.dart` | Implemented; `Failure` is extendable and `ServerFailure` retains `statusCode` |
| Result and failure mapping | `lib/core/error/result.dart`, `failure_mapper.dart` | Implemented and tested |
| Storage | `lib/core/services/storage/` | Preferences and secure stores implemented, registered in DI, and tested |

Latest verification on 2026-12-12:

- Full core test run: **61 tests passed**.
- `flutter analyze --no-pub`: **No issues found**.

## 2. Architecture rules

```text
Cubit → repository/use case → remote or local data source → ApiClient → Dio
```

- Core contains stable infrastructure and narrow cross-feature contracts, not feature business logic.
- Core must not import feature code. The protected composition root imports and wires features.
- Features must not import each other. Communicate through core ports, shared summary models, and ID-based routes.
- Cubits depend on repositories or use cases, never Dio.
- Keep feature-specific validation, Markdown, OCR/AI analysis, PDF orchestration, history filtering, and payment UI outside core.
- Never log contracts, request/response bodies, access tokens, raw card data, or CVV.

## 3. Backend-free configuration

There is no backend yet, so URLs must not be invented.

`AppConfig` currently provides:

- `dev`, `staging`, and `prod` environments.
- `ENV` and `BASE_URL` compile-time values.
- Nullable `baseUrl` and `hasBackend` for frontend-only development.
- `requiredBaseUrl`, which throws a clear `StateError` if real networking is requested without configuration.
- HTTPS enforcement outside development and a required URL for production.
- Production logging disabled through `enableLogging`.

When a backend eventually exists:

```powershell
flutter run --dart-define=ENV=dev --dart-define=BASE_URL=http://10.0.2.2:8000
```

`10.0.2.2` is commonly used by Android Emulator to reach a backend on the development machine. Use the backend's real host and port. Production URLs come from the deployed backend/hosting provider. Do not place secrets in Dart code or `--dart-define` values.

## 4. Networking and dependency injection

### Networking

- `DioFactory` applies the configured base URL and timeouts.
- `ApiClient` exposes generic JSON verbs and returns decoded `Object?` data.
- `DioExceptionMapper` converts Dio failures to core `ServerException` or `NetworkException` without copying response bodies.
- Endpoint-specific methods belong in feature remote data sources, not `ApiClient`.
- Multipart upload, download, streaming, authentication, and cancellation should be added only when their backend contracts are known.

### Dependency injection

`configureCoreDependencies()` registers `AppConfig` and `SecureStore` as singletons. Networking and `PreferencesStore` are lazy. Consequently:

- Invalid production configuration fails during startup.
- Development starts without `BASE_URL`.
- Dio is not created until real networking is resolved.
- The preferences plugin is not constructed until `PreferencesStore` is first resolved, so DI tests do not require a preferences platform.

`bootstrap.dart` calls:

```dart
await configureCoreDependencies();
runApp(builder());
```

The call remains after `WidgetsFlutterBinding.ensureInitialized()` and before `runApp`.

## 5. Error-handling contract

`Result<T>` is a sealed Equatable type with `Success<T>` and `ResultFailure<T>` variants. Use exhaustive `when` handling in repositories/Cubits as appropriate.

`FailureMapper` maps:

| Input | Output |
|---|---|
| `ServerException` | `ServerFailure`, preserving message and `statusCode` |
| `NetworkException` | `NetworkFailure` |
| `CacheException` | `CacheFailure` |
| Existing `Failure` | The same failure |
| Unexpected error | Generic `UnknownFailure`, without exposing the original message |

Recommended repository pattern:

```dart
Future<Result<Entity>> load() async {
  try {
    final model = await remoteDataSource.load();
    return Result.success(model.toEntity());
  } on Exception catch (error) {
    return Result.failure(failureMapper.map(error));
  }
}
```

Raw server or exception messages must not automatically become displayed UI text. Map failures to localized messages in the owning feature.

## 6. Storage implementation

The existing `shared_preferences` and `flutter_secure_storage` packages back these files:

```text
lib/core/services/storage/
├── preferences_store.dart
├── shared_preferences_store.dart
├── secure_store.dart
└── flutter_secure_store.dart
```

- `PreferencesStore`: small non-sensitive values such as theme and locale, using `SharedPreferencesAsync`.
- `SecureStore`: small sensitive values such as future authentication tokens.
- Both implementations convert plugin exceptions to generic `CacheException` instances without exposing keys, values, or plugin details.
- `SharedPreferencesStore` also converts incorrectly typed reads (`TypeError`) into the same generic cache exception; unrelated errors are not broadly caught.
- `PreferencesStore` is registered lazily in DI, while `SecureStore` is registered as a singleton.
- Do not add `clear()` or `deleteAll()` casually; account-scoped deletion should be deliberate.
- Tests cover reads, writes, missing values, deletion, overwriting, type mismatches, and sanitized plugin failures.

## 7. Tests and verification

Core tests currently present:

```text
test/core/config/app_config_test.dart
test/core/network/dio_factory_test.dart
test/core/network/dio_exception_mapper_test.dart
test/core/network/api_client_test.dart
test/core/di/injection_test.dart
test/core/error/result_test.dart
test/core/error/failure_mapper_test.dart
test/core/services/storage/shared_preferences_store_test.dart
test/core/services/storage/flutter_secure_store_test.dart
```

Useful commands:

```powershell
flutter test --no-pub test/core/
flutter analyze --no-pub
```

The injection test that resolves `ApiClient` without `BASE_URL` intentionally triggers GetIt diagnostic messages such as `Error while creating Dio`. These messages are expected; the test passes by catching the intended `StateError`.

## 8. Remaining core roadmap

1. Add light/dark themes and core-owned app preferences for theme/locale.
2. Configure EN/AR supported locales and verify automatic LTR/RTL directionality.
3. Finalize route constants, router composition, and feature-DI registration conventions.
4. Add minimal shared models and ports for sessions, contract summaries, and entitlements.
5. Add a local-notification gateway; defer push until a provider is selected.
6. Replace the counter demo with the routed application shell and root smoke tests.
7. Before feature tasks, settle backend authentication, AI transport, push, billing, flattened-PDF ownership, and the E2EE protocol as those decisions become applicable.

## 9. Related task records

Storage implementation, tests-first verification, and follow-up error hardening are documented in:

- `docs/tasks/core/storage-tests.md`
- `docs/tasks/core/preferences-error-handling.md`
