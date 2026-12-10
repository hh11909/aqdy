# Aqdy Core Foundation — Implementation Guide

- **Saved:** 2026-12-10
- **Branch:** `test/core-components`
- **Purpose:** Preserve the decisions and implementation sequence discussed before assigning feature work to the team.

## 1. Current verified foundation

| Module | Files | State |
|---|---|---|
| Environment configuration | `lib/core/config/app_config.dart` | Implemented and tested |
| HTTP infrastructure | `lib/core/network/dio_factory.dart`, `dio_exception_mapper.dart`, `api_client.dart` | Implemented and tested with fake adapters |
| Dependency injection | `lib/core/di/injection.dart`, wired from `lib/bootstrap.dart` | Implemented and tested |
| Domain failures | `lib/core/error/exceptions.dart`, `failures.dart` | Implemented; `Failure` is extendable and `ServerFailure` retains `statusCode` |
| Result and failure mapping | `lib/core/error/result.dart`, `failure_mapper.dart` | Implemented and tested |
| Storage | `lib/core/services/storage/` | Designed in the conversation, but not present at the time this guide was saved |

Reported verification during the conversation:

- Config/network/DI test run: **30 tests passed**.
- Error-handling test run: **11 tests passed**.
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

`configureCoreDependencies()` registers `AppConfig` eagerly and networking lazily. Consequently:

- Invalid production configuration fails during startup.
- Development starts without `BASE_URL`.
- Dio is not created until real networking is resolved.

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

## 6. Storage design — next proposed module

Required packages when implementation begins:

- `shared_preferences`
- `flutter_secure_storage`

Planned files:

```text
lib/core/services/storage/
├── preferences_store.dart
├── shared_preferences_store.dart
├── secure_store.dart
└── flutter_secure_store.dart
```

- `PreferencesStore`: small non-sensitive values such as theme and locale, using `SharedPreferencesAsync`.
- `SecureStore`: small sensitive values such as future authentication tokens.
- Both implementations convert plugin exceptions to generic `CacheException` instances without exposing values.
- Do not add `clear()` or `deleteAll()` casually; account-scoped deletion should be deliberate.
- Tests should cover reads, writes, missing values, deletion, and plugin failure mapping.

The full proposed storage code is preserved in the accompanying transcript.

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
```

Useful commands:

```powershell
flutter test --no-pub test/core/
flutter analyze --no-pub
```

The injection test that resolves `ApiClient` without `BASE_URL` intentionally triggers GetIt diagnostic messages such as `Error while creating Dio`. These messages are expected; the test passes by catching the intended `StateError`.

## 8. Remaining core roadmap

1. Add and test preferences/secure storage, then register the stores in DI.
2. Add light/dark themes and core-owned app preferences for theme/locale.
3. Configure EN/AR supported locales and verify automatic LTR/RTL directionality.
4. Finalize route constants, router composition, and feature-DI registration conventions.
5. Add minimal shared models and ports for sessions, contract summaries, and entitlements.
6. Add a local-notification gateway; defer push until a provider is selected.
7. Replace the counter demo with the routed application shell and root smoke tests.
8. Before feature tasks, settle backend authentication, AI transport, push, billing, flattened-PDF ownership, and the E2EE protocol as those decisions become applicable.

## 9. Related archive

The complete chronological questions, answers, code proposals, and reported command output are saved in:

`docs/tasks/test/core-components-transcript.md`
