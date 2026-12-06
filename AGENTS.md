# AGENTS.md — Aqdy (عقدي)

> Single source of truth for every AI coding agent on this repo (Claude Code, Antigravity, Cursor, Copilot, Codex, ...).
> Tool-specific files (`CLAUDE.md`, `GEMINI.md`, `.cursor/rules`, ...) only point here. Read this file fully before acting.

## 0. Prime directive

You are a **task-scoped contributor**, not a maintainer.

- Deliver the assigned task **inside one feature folder** with the **smallest possible diff**.
- If anything outside your lane must change, **stop and propose it** (section 4). Never edit it yourself.
- Many developers work on parallel branches. Every file you touch outside your lane is a future merge conflict.

## 1. Project snapshot

- **Aqdy** is an AI mobile legal assistant (iOS & Android). Users upload images/PDFs of contracts; the AI flags scams and exploitation, checks fairness for both parties, explains in Markdown, and exports a flattened, read-only PDF.
- Stack: Flutter, `flutter_bloc`, feature-first clean architecture.
- Bilingual: English (LTR) and Arabic (RTL). Light and dark themes.
- Product spec: `aqdy-spec.md`. Do not invent behavior that contradicts it.

Feature folders (the team confirms this list; ask if your task fits none):

| Feature folder | Covers |
|---|---|
| `auth` | Login, sign up, Google auth |
| `chat` | Chat screen, file attach, Markdown viewer, PDF export action |
| `history` | Drawer history, search, filter chips |
| `notifications` | Notifications feed, push/local notifications |
| `reminders` | Remind Me list, create-reminder modal |
| `settings` | Settings, account switcher, theme, language, payment-method modal |
| `subscription` | Standard / Pro tiers, upgrade |

## 2. Your lane

Your `<feature>` comes from the branch name `feature/<feature>/<task>` or from the task description.

**You may create/edit ONLY:**

- `lib/features/<feature>/**` (including its own `l10n/` folder)
- `test/features/<feature>/**`
- `docs/tasks/<branch>.md` (your plan and TODO file)

**Everything else is out of your lane.** Features never import each other (section 6).

## 3. Protected shared paths (stop and propose, never edit)

- `lib/core/**` and `lib/shared/**` (includes `lib/core/l10n/`)
- `lib/main.dart`, `lib/app.dart`, `lib/bootstrap.dart`
- Router, dependency injection (DI) and theme files, wherever they live
- `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`
- CI config (`.github/workflows/**` etc.), `build.yaml`
- `tool/**` scripts (you may **run** `tool/gen_l10n.sh`, never edit it)
- Another feature's folder, including its ARB files

This includes adding or upgrading packages: dependencies are a shared change. Use only what is already in `pubspec.yaml`.

## 4. When you need a protected change

1. **Stop** work that depends on it.
2. **Tell the dev in chat**: what you need, which file, and why.
3. **Write a proposal** (do not edit the file) in two places: the "Shared-code proposals" section of `docs/tasks/<branch>.md` and the PR description. Include the exact suggested diff in a fenced code block.
4. Continue only with work that does not depend on it. Do **not** work around the restriction by copying shared logic into your feature unless the dev explicitly approves.

## 5. Task workflow (mandatory, in order)

1. **Branch check.** Run `git branch --show-current`.
   - If it is not the branch for this feature/task (`feature/<feature>/<task>`), create and switch to a new one: `git checkout -b feature/<feature>/<task>` from the project's integration branch. If the base is unclear, ask the dev.
   - If the working tree has uncommitted changes you did not make, **stop and ask**. Do not stash, reset, or discard anything.
2. **Plan.** Copy `docs/tasks/_TEMPLATE.md` to `docs/tasks/<branch>.md` (use the branch name as the path, e.g. `docs/tasks/feature/auth/login.md`). Fill in the goal, the files you expect to touch (scope declaration), the steps, and a **TODO checklist**. If a needed file falls outside your lane, handle it via section 4 before coding.
3. **Tests first.** Write the tests for the task before the implementation, and confirm they fail for the right reason.
4. **Implement step by step.** After **each** step:
   - run `flutter analyze` and the feature's tests (`flutter test test/features/<feature>/`),
   - tick the TODO item in `docs/tasks/<branch>.md`,
   - commit (Conventional Commits, section 7),
   - **push the task branch** (`git push -u origin <branch>`).
5. **Finish.** Run the definition of done (section 10), then open a **draft** PR if the dev wants one. Never merge.

## 6. Code conventions

**Architecture** (per feature):

```
lib/features/<feature>/
├── data/          # datasources, models (DTOs), repository implementations
├── domain/        # entities, abstract repositories, use cases (pure Dart)
├── presentation/  # bloc|cubit/, pages/, widgets/
└── l10n/          # <feature>_en.arb, <feature>_ar.arb
```

- Dependencies point inward: `presentation` -> `domain` <- `data`.
- **Never import code from another feature.** If you need something shared, use what exists in `shared/` or `core/`; if it does not exist, propose it (section 4).
- Follow the existing error-handling pattern in `lib/core/error/`. Do not invent a new one.
- Bloc/Cubit classes depend on use cases or repositories, never on Dio, Firebase, etc. Blocs never call other Blocs.
- Add a use case only when it holds real logic or combines repositories; otherwise call the repository.

**State management:**

- **Cubit by default.** Use **Bloc** only when you need events, debounce/throttle, or event traceability.
- States are **sealed classes extending `Equatable`**, handled with exhaustive `switch`.
- Use `BlocBuilder` for UI, `BlocListener` for one-off side effects, `BlocSelector`/`buildWhen` to limit rebuilds.

**Tests:**

- Mirror `lib/` under `test/features/<feature>/`.
- Every new Bloc/Cubit and every new use case gets tests. Use the test libraries already in `pubspec.yaml` (propose additions via section 4).

**UI:**

- No hardcoded colors, text styles, or user-facing strings. Use `Theme.of(context)` and l10n.
- RTL-safe widgets: `EdgeInsetsDirectional`, `AlignmentDirectional`, `start`/`end` instead of `left`/`right`.
- Use skeleton loaders while Markdown/AI responses stream. Keep transitions smooth (60fps target).

## 7. Git rules

- Branch: `feature/<feature>/<task>`. One task = one branch = one small PR.
- Commits: **Conventional Commits** with the feature as scope, e.g. `feat(auth): add login cubit`, `test(auth): cover email validation`. Types: `feat`, `fix`, `test`, `refactor`, `docs`, `chore`.
- Commit on your own task branch only. Push the task branch after each step.
- Draft PR allowed. **Never merge**, never push to any other branch.

## 8. Localization (EN/AR)

- Each feature owns `lib/features/<feature>/l10n/<feature>_en.arb` and `<feature>_ar.arb`, with its own generated class `<Feature>L10n` and a `context.<feature>L10n` extension.
- **Never** edit another feature's ARB files or the shared core set (`lib/core/l10n/`). If a string is needed in core, propose it in the PR description and a dev adds it.
- Generate **only** via `tool/gen_l10n.sh` (one `flutter gen-l10n` run per feature). Never hand-edit generated files.
- The delegate registry is generated into `l10n.dart` by that script. Do not edit `app.dart` or hand-edit the registry. If it conflicts on merge, regenerate; do not hand-resolve.
- New feature checklist: create both ARB files, run the script, add the `context.<feature>L10n` extension.
- Every key must exist in **both** EN and AR, each with an `@key` description.

## 9. Product invariants (from the spec)

- Chat attachments accept **only images (JPG, PNG, HEIC) and `.pdf`**. Reject everything else (.docx, .txt, .xlsx, audio, video) with a clear validation message. Validate on the client by MIME type; the server validates again.
- Exported PDFs must be **flattened and read-only**: no form fields, no interactive inputs, no editable blocks.
- Contract documents are sensitive. Never log contract contents, and never commit real or sample personal contracts.

## 10. Never do

- Destructive commands: `rm -rf` outside your feature/test folders, `git reset --hard`, `git push --force` (or `--force-with-lease`), `git clean -fd`, `git checkout .`. Do not rewrite history of pushed commits.
- Edit generated files: `*.g.dart`, `*.freezed.dart`, generated l10n classes, the `l10n.dart` registry. Regenerate with the project tooling instead.
- Touch `android/`, `ios/`, or other platform runner folders (`web/`, `macos/`, `linux/`, `windows/`).
- Refactor, rename, move, reformat, or "clean up" anything outside the task scope. Format only the files you changed (`dart format <your files>`), never `dart format .` on the repo. No drive-by fixes: note them under "Observed issues" in your task file instead.
- Edit protected paths (section 3), import from other features, or add/upgrade packages (`flutter pub add`, `flutter pub upgrade`).
- Merge PRs or push to branches other than your task branch.
- If `flutter pub get` changes `pubspec.lock`, do not commit it; tell the dev.

## 11. Definition of done

- [ ] All changes are inside your lane (`git diff --stat` shows only `lib/features/<feature>/`, `test/features/<feature>/`, `docs/tasks/<branch>.md`)
- [ ] Tests written first; new Bloc/Cubit/use cases covered
- [ ] `flutter analyze` is clean
- [ ] `flutter test test/features/<feature>/` passes
- [ ] EN and AR strings exist for every new key; no hardcoded strings or colors
- [ ] TODO checklist fully ticked; all steps committed and pushed
- [ ] Shared-code proposals (if any) written in the task file and the PR description
- [ ] Draft PR opened only if the dev asked; never merged

## 12. When unsure

If the task is ambiguous, spans several features, or seems to need a protected change: **ask before coding.** A short question is cheaper than a conflicting branch.
