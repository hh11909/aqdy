# Task: Sanitize preferences type errors

- **Branch:** `core/preferences-error-handling`
- **Feature:** Core infrastructure (maintainer-approved core task)
- **Dev:** Core maintainer
- **Goal:** Convert incorrectly typed preference reads into the existing generic `CacheException` instead of allowing `TypeError` to escape, while preserving all existing storage behavior and avoiding broad error suppression.

## Scope declaration

Files I expect to create/edit:

- `lib/core/services/storage/shared_preferences_store.dart` (maintainer-approved protected-core change proposed below)
- `test/core/services/storage/shared_preferences_store_test.dart`
- `docs/tasks/core/preferences-error-handling.md`

Out of scope (explicitly not touching): dependency files, secure storage behavior, DI registrations, generated localization files, app shell files, feature folders, platform runner folders, and the outdated implementation guide.

## Tests to write first

- [x] `getBool` converts a stored value of the wrong type into generic `CacheException`.
- [x] `getInt` converts a stored value of the wrong type into generic `CacheException`.
- [x] `getString` converts a stored value of the wrong type into generic `CacheException`.
- [x] Existing storage behavior and plugin-exception mapping remain unchanged.

## Steps / TODO

Each step ends with: analyze + tests, tick here, commit, push. Commits and pushes require separate maintainer confirmation.

- [x] 1. Create the approved task branch and record the storage-test baseline.
- [x] 2. Add wrong-type read tests and confirm they fail because `TypeError` escapes.
- [x] 3. Handle `TypeError` in the preferences guard and run targeted tests.
- [x] 4. Format only changed Dart files; run the full core suite and analyzer.
- [x] Final: scope, tests, analyzer, and documentation verified.
- [ ] Commit and push only after separate maintainer confirmation.

## Shared-code proposals

### Proposal: sanitize preference `TypeError`

- **File:** `lib/core/services/storage/shared_preferences_store.dart`
- **Why:** The locked preferences API documents `TypeError` for incorrectly typed stored values. It is an `Error`, not an `Exception`, so the current guard does not convert it to the established cache error contract.
- **Decision:** Approved by the maintainer when Step 2 was requested on 2026-12-12.

```diff
     } on Exception {
       // Do not include preference values or plugin error details here.
       throw const CacheException('Preferences storage operation failed.');
+    } on TypeError {
+      throw const CacheException('Preferences storage operation failed.');
     }
```

Only `Exception` and `TypeError` are converted; other errors must continue to propagate rather than being hidden by a broad catch.

## Observed issues (not fixed)

- The DI comment still lists storage as future work even though the stores are registered.
- `docs/tasks/test/core-components.md` predates storage implementation and references a missing transcript.

## Progress log

- 2026-12-12: Created `core/preferences-error-handling` from clean `develop`. Baseline `flutter test --no-pub test/core/services/storage/`: all 17 storage tests passed.
- 2026-12-12: Added wrong-type tests for `getBool`, `getInt`, and `getString` before implementation. All three failed with raw `TypeError` as expected; the existing 17 storage tests continued to pass.
- 2026-12-12: Added an explicit `TypeError` catch without broadening handling to unrelated errors. All 20 targeted storage tests passed.
- 2026-12-12: Final verification passed: 61 core tests, `flutter analyze --no-pub` with no issues, and `git diff --check` with no tracked-file whitespace errors. Only the declared implementation, test, and task-document paths changed; dependency files were untouched. Changes remain uncommitted and unpushed pending maintainer confirmation.
