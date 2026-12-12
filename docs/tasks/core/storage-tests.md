# Task: Hermetic storage and DI registration tests

- **Branch:** `core/storage-tests`
- **Feature:** Core infrastructure (maintainer-approved core task)
- **Dev:** Core maintainer
- **Goal:** Add reliable preferences/secure-storage tests and DI registration coverage without adding dependencies. Defer preferences plugin construction so core DI tests can run without a platform plugin.

## Scope declaration

Files I expect to create/edit:

- `lib/core/di/injection.dart` (maintainer-approved lazy-registration proposal below)
- `test/core/di/injection_test.dart`
- `test/core/services/storage/shared_preferences_store_test.dart`
- `test/core/services/storage/flutter_secure_store_test.dart`
- `docs/tasks/core/storage-tests.md`

Out of scope (explicitly not touching): `pubspec.yaml`, `pubspec.lock`, storage implementation behavior, preference `TypeError` handling, generated localization files, application shell files, feature folders, and platform runner folders.

## Tests to write first

- [x] Preferences reads return seeded bool/int/string values and null for missing keys.
- [x] Preferences writes and removal update stored state.
- [x] Preferences plugin exceptions become generic `CacheException` instances without exposing keys, values, or plugin details.
- [x] Secure storage reads, writes, overwrites, deletes, and returns null for missing keys.
- [x] Secure storage plugin exceptions become generic `CacheException` instances without exposing sensitive information.
- [x] Core DI registers `PreferencesStore` and `SecureStore` without eagerly constructing the preferences plugin.

## Steps / TODO

Each step ends with: analyze + tests, tick here, commit, push. Commits and pushes require separate maintainer confirmation.

- [x] 1. Create the approved task branch and record the baseline core test result.
- [x] 2. Add storage and DI registration tests and confirm the DI failure occurs for the expected eager-construction reason.
- [x] 3. Apply the approved lazy `PreferencesStore` registration and run targeted tests.
- [x] 4. Format only changed Dart files; run the full core suite and analyzer.
- [x] Final: scope, tests, analyzer, and documentation verified for this maintainer-approved core task.
- [x] Commit each changed file separately after maintainer confirmation.
- [ ] Push the task branch after separate maintainer confirmation.

## Shared-code proposals

### Proposal: construct `PreferencesStore` lazily

- **File:** `lib/core/di/injection.dart`
- **Why:** Eagerly constructing `SharedPreferencesAsync()` requires a platform implementation and currently prevents both DI tests from reaching their assertions.
- **Decision:** Approved by the maintainer during planning on 2026-12-12; no dependency changes are permitted.

```diff
-  getIt.registerSingleton<PreferencesStore>(
-    SharedPreferencesStore(SharedPreferencesAsync()),
+  getIt.registerLazySingleton<PreferencesStore>(
+    () => SharedPreferencesStore(SharedPreferencesAsync()),
   );
```

## Observed issues (not fixed)

- `SharedPreferencesStore` catches `Exception`, while incorrectly typed values can produce `TypeError`; this is reserved for step 2.
- The DI comment still lists storage as future work even though the stores are registered.
- `docs/tasks/test/core-components.md` predates the storage implementation and references a missing transcript.

## Progress log

- 2026-12-12: Created `core/storage-tests` from clean `develop`. Baseline `flutter test --no-pub test/core/`: 39 tests passed and both DI tests failed with `Bad state: The SharedPreferencesAsyncPlatform instance must be set.` at `lib/core/di/injection.dart:40`.
- 2026-12-12: Added storage behavior/error-mapping tests and DI registration assertions before changing implementation. All 17 storage tests passed; both DI tests still failed at eager `SharedPreferencesAsync()` construction as expected.
- 2026-12-12: Applied the approved lazy preferences registration. Both targeted DI tests passed; GetIt's existing diagnostic output for the intentionally unresolved backend remains expected.
- 2026-12-12: Final verification passed: 58 core tests, `flutter analyze --no-pub` with no issues, and `git diff --check` with no tracked-file whitespace errors. Scope review found only the declared implementation, test, and task-document paths; dependency files were unchanged. Changes remained uncommitted pending maintainer confirmation.
- 2026-12-12: Maintainer approved per-file commits. Committed preferences tests (`ce05204`), secure storage tests (`d4f5697`), lazy DI registration (`27d6f20`), and DI registration tests (`3f5c3cf`); committed this completed plan separately. The branch remains unpushed.
