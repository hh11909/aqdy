# Task: Update the core foundation guide

- **Branch:** `core/update-foundation-guide`
- **Feature:** Core documentation (maintainer-approved core task)
- **Dev:** Core maintainer
- **Goal:** Bring the core implementation guide in line with the merged storage, DI, error-handling, and test work so future developers and agents do not follow stale instructions or missing references.

## Scope declaration

Files I expect to create/edit:

- `docs/tasks/test/core-components.md`
- `docs/tasks/core/update-foundation-guide.md`

Out of scope (explicitly not touching): application code, tests, dependency files, generated localization files, feature folders, platform runner folders, file moves, and unrelated documentation cleanup.

## Documentation updates

- [x] Mark preferences and secure storage as implemented, registered, and tested.
- [x] Document lazy preferences construction and sanitized `Exception`/`TypeError` mapping.
- [x] Add the storage test files and update the latest verified core test count.
- [x] Replace the missing transcript reference with the two completed storage task documents.
- [x] Remove completed storage work from the remaining roadmap and make app preferences/themes the next item.

## Steps / TODO

Commits and pushes require separate maintainer confirmation.

- [x] 1. Create the approved task branch from clean `develop`.
- [x] 2. Verify the current core test/analyzer baseline.
- [x] 3. Update the implementation guide within the declared documentation-only scope.
- [x] 4. Read back the guide, verify referenced paths, and run whitespace/diff checks.
- [x] Final: scope and documentation verified.
- [x] Commit each changed file separately after maintainer confirmation.
- [ ] Push the task branch after separate maintainer confirmation.

## Shared-code proposals

_None. This task changes documentation only._

## Observed issues (not fixed)

- The guide remains under the historical `docs/tasks/test/` directory; it will not be moved in this task.
- The DI source comment still lists storage as future work even though the stores are registered; source cleanup is outside this documentation-only task.

## Progress log

- 2026-12-12: Created `core/update-foundation-guide` from clean `develop`.
- 2026-12-12: Baseline verified: 61 core tests passed and `flutter analyze --no-pub` reported no issues.
- 2026-12-12: Updated storage/DI status, current verification results, test inventory, roadmap, and task-record references in the implementation guide.
- 2026-12-12: Read back the completed guide, confirmed both referenced task documents exist, and found no stale transcript/test-count references. `git diff --check` passed; only the two declared documentation files changed. Changes remained uncommitted pending maintainer confirmation.
- 2026-12-12: Maintainer approved per-file commits. Committed the refreshed foundation guide as `141c6a5`; committed this completed task plan separately. The branch remains unpushed.
