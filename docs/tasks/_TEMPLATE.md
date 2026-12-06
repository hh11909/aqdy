# Task: <short title>

- **Branch:** `feature/<feature>/<task>`
- **Feature:** `<feature>`
- **Dev:** <name>
- **Goal:** <one or two sentences: what "done" looks like>

## Scope declaration

Files I expect to create/edit (must all be inside `lib/features/<feature>/`, `test/features/<feature>/`, or this file):

- `lib/features/<feature>/...`
- `test/features/<feature>/...`

Out of scope (explicitly not touching): <anything tempting but outside the task>

## Tests to write first

- [ ] <test 1: behavior it proves>
- [ ] <test 2>

## Steps / TODO

Each step ends with: analyze + tests, tick here, commit, push.

- [ ] 1. <step>
- [ ] 2. <step>
- [ ] 3. <step>
- [ ] Final: definition of done (AGENTS.md section 11)

## Shared-code proposals

Changes needed in protected paths. Do **not** apply them; the dev decides. Copy these into the PR description.

<!-- Example:
### Proposal: add `contractRepository` to DI
- File: lib/core/di/injection.dart
- Why: reminders need to list contracts
```diff
+ getIt.registerLazySingleton<ContractRepository>(...);
```
-->

_None yet._

## Observed issues (not fixed)

Problems noticed outside the task scope. Reported, not touched.

_None yet._

## Progress log

- <date>: <what was done, commit hash>
