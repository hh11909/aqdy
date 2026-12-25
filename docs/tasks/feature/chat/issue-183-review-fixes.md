# Task: chat screen review fixes (issue #183)

- **Branch:** `feature/chat/issue-183-review-fixes`
- **Feature:** `chat`
- **Dev:** Maro3060
- **Goal:** Resolve the 16 review findings from issue #183 on the chat screen: security/robustness (Markdown images, risk/severity fallbacks, per-analysis fetch errors, retry, session temp-file cleanup), UX (route replace on new chat, scroll behaviour, camera compression, RTL per-block direction, overflow at small text sizes, error card actions/messages, plain links, char limit, picker errors), perf (ListView.builder), and shared risk colors.

## Scope declaration

Files I expect to create/edit (must all be inside `lib/features/chat/`, `test/features/chat/`, or this file):

- `lib/features/chat/**`
- `test/features/chat/**`
- `docs/tasks/feature/chat/issue-183-review-fixes.md`

Out of scope (explicitly not touching): `lib/core/**`, `lib/shared/**`, router/DI files, other features and their ARBs, `pubspec.*`, `tool/**`, `README.md` (pre-existing uncommitted change, not ours).

## UI reference

From `docs/ui-design.md`:

- Section: Chat
- Frames looked at: `docs/ui/chat-light-with-drawer.png`, `docs/ui/chat-dark.png`, `docs/ui/chat-ar-light-with-drawer.png`
- Layout I will build: existing chat layout preserved; changes are behavioural/robustness: error card actions (Try again / Upgrade), skeleton wait hint, clause card wrapping at narrow width / large text, suggestion chips wrapping, plain link styling, composer hint only on send attempt + character limit counter/warning, RTL/LTR per content block inside chat bubbles/cards.
- Skipped (from the Skip list and "Differences on every screen"): same as existing chat implementation (model chips, fairness score, clause numbers, mic button, etc.).

## Tests to write first

- [ ] Markdown: image syntax never builds an image widget / network request (renders alt text or nothing); links render plain (no tap/open).
- [ ] Risk parsing: missing and unknown `risk_level` -> `RiskLevel.caution` (not `safe`); missing/unknown `severity` -> `ClauseSeverity.medium` (not `low`).
- [ ] Repository `fetchChat`: analyses fetched in parallel and a failed analysis only marks that message as failed, chat still opens.
- [ ] Cubit: failed analysis keeps picked files/text for retry; retry resends them; files cleared only after success (temp-file cleanup signal).
- [ ] Error mapping: 502/503 -> `ChatErrorCode.serviceUnavailable` (or similar) with waking-up message; quota reset shows date/day.
- [ ] Widget: error card has Try again (all retryable failures) and Upgrade (plan limit); retry calls cubit.
- [ ] Widget: new chat route replaced with `/chat/:id` once id known, state not rebuilt/lost.
- [x] Widget: scroll-to-bottom triggered once per new answer, not on every streaming chunk; skeleton shows "This can take a few minutes".
- [ ] Picker: camera passes `maxWidth`/`imageQuality`; picker errors surface a localized message; temp files cleared after upload success.
- [x] Widget: RTL/LTR per block from content/`contract_language` (EN text in AR app and AR text in EN app).
- [x] Widget: clause card and suggestion chips do not overflow at 320px width and 1.5x text scale, EN and AR.
- [x] Widget: message list uses `ListView.builder` (lazy children).
- [x] Widget: composer contract hint appears only after send attempt (not on typing), and 4000-char limit is communicated.
- [ ] Risk style uses shared `AppRiskColors` (light and dark match drawer).

## Steps / TODO

Each step ends with: analyze + tests, tick here, commit, push.

- [x] 1. Markdown hardening: no AI-embedded images (imageBuilder renders nothing/alt text only), plain non-tappable links, per-block text direction helper. (findings 1, 15, part of 7)
- [x] 2. Never default unknown risk/severity to reassuring values (findings 2); tests for missing + unknown on both fields.
- [x] 3. Shared `AppRiskColors` for chat risk/severity styles (finding 14).
- [x] 4. Per-analysis failure tolerance + parallel fetch in `fetchChat` (finding 9).
- [x] 5. Error mapping and `ChatErrorCard`: 502/503 service waking up, quota reset with date/day, plan-limit Upgrade button, Try again button (findings 4, 13).
- [x] 6. Retry support in cubit: keep files/text until success, retry after failure, retry from failed chat open (finding 4).
- [x] 7. Temp-file cleanup after upload and camera compression params + picker error surface (findings 6, 11, 16).
- [x] 8. Route replace to `/chat/:id` when chat id arrives without rebuilding (finding 3).
- [x] 9. Scroll to new answer once, not each streaming piece; skeleton wait hint (findings 5).
- [x] 10. Message list `ListView.builder` (finding 10).
- [x] 11. Per-block direction in analysis views, clause cards, markdown (finding 7).
- [x] 12. Overflow fixes with `Wrap` at 320px / 1.5x text EN+AR for clause cards and suggestion chips (finding 8).
- [x] 13. Composer hint only on send attempt + 4000-char limit display (findings 12, 15).
- [x] 14. ARB keys (EN/AR) for every new string, regenerate l10n.
- [x] Final: definition of done (AGENTS.md section 11)

## Shared-code proposals

Changes needed in protected paths. Do **not** apply them; the dev decides. Copy these into the PR description.

_None yet._

## Observed issues (not fixed)

Problems noticed outside the task scope. Reported, not touched.

_None yet._

## Progress log

- 2026-12-24: task file created.
- 2026-12-24: step 1 markdown hardening (no images, plain links); `fix(chat): block markdown images and make links plain`.
- 2026-12-24: step 2 unknown/missing risk & severity -> caution/medium; `fix(chat): no reassuring defaults for risk and severity`.
- 2026-12-24: step 3 chat risk/severity colors from shared AppRiskColors; `fix(chat): use shared AppRiskColors`.
- 2026-12-24: step 4 parallel analysis fetch + inline failure per analysis; `fix(chat): load analyses in parallel and tolerate one failure`.
- 2026-12-24: step 5 502/503 waking-up error, quota reset with date, card Upgrade/Try again actions; `fix(chat): map waking-up errors and add error card actions`.
- 2026-12-24: step 6 cubit retry keeps files/text until success, retries failed send/analysis/open, temp cleanup on success/close; `fix(chat): keep failed files and text for retry`.
- 2026-12-24: step 7 camera photos capped at 2000px/85 quality with "Take another page", picker errors show a localized snackbar, picker cache cleared after upload; `fix(chat): compress camera photos and surface picker errors`.
- 2026-12-25: step 8 new chat replaces its route with `/chat/:id` once the id arrives while reusing the same cubit session (no refetch/rebuild); `fix(chat): replace new chat route once id arrives`.
- 2026-12-25: step 9 scrolls once to the start of a newly arrived answer and leaves the viewport alone while chunks stream; skeleton shows localized "This can take a few minutes" hint; `fix(chat): scroll to new answer once and add wait hint`.
- 2026-12-25: step 10 message list uses lazy `ListView.builder`; `fix(chat): build message list lazily`.
- 2026-12-25: step 11 parse `contract_language` and give each analysis/clause/Markdown content block its own direction from content (contract language fallback); `fix(chat): lay out analysis blocks by content direction`.
- 2026-12-25: step 12 clause card footer uses `Wrap` and suggestion chip labels wrap instead of fading; widget test at 320px/1.5x in EN and AR; `fix(chat): wrap clause footer and suggestion chips`.
- 2026-12-25: step 13 contract/analysis hints only after a send attempt, character counter with localized 4,000-character limit message and cubit guard; `fix(chat): show contract hint on send and the character limit`.
- 2026-12-25: step 14 audited chat EN/AR ARBs (79 keys each, all with descriptions), regenerated l10n with `tool/gen_l10n.sh --no-check chat` (Python missing on this machine, so EN/AR parity checked with PowerShell); Final definition of done: lane-only diff, analyze clean, all 188 chat tests pass; `docs(chat): complete issue 183 localization and done checklist`.
