# Task: open saved chats without internet (issue #191)

- **Branch:** `feature/chat/offline-chats`
- **Feature:** `chat`
- **Dev:** Maro3060
- **Goal:** Open a saved chat at once from its offline copy, then refresh it from the server; keep the copy readable offline (except 404/401), prefetch the latest 20 chats, and save finished new chats.

## Scope declaration

Files I expect to create/edit (must all be inside `lib/features/chat/`, `test/features/chat/`, or this file):

- `lib/features/chat/**`
- `test/features/chat/**`
- `docs/tasks/feature/chat/offline-chats.md`

Out of scope (explicitly not touching): `lib/core/**` (including the `JsonCache` implementation from #190), `lib/app.dart` / `lib/main.dart` (#193), `lib/shared/**`, other features and their ARBs, `pubspec.*`, `tool/**`, `README.md` and `lib/core/l10n/l10n.dart` (pre-existing uncommitted changes, not ours).

## UI reference

None: no new screen or widget. Reopening uses the existing chat screen; once the saved copy is shown `isLoadingChat` is false so the existing message list renders instead of the skeleton. No layout, style or string changes.

## Tests to write first

- [x] `CachedChatDataSource`: `fetchChat` opens the cache before the request and saves the raw JSON in `chat_<chatId>`; `fetchAnalysis` uses a saved copy, otherwise fetches and saves it in the answer's `chat_id` group.
- [x] `ChatRepository.savedChat`: returns the conversation from the copy and ignores a saved `pending_job_id`; returns null when the chat or any analysis is missing or unreadable; a 404 from `fetchChat` deletes the group.
- [ ] `ChatCubit.openChat`: shows the copy first then the fresh chat; a refresh with the same conversation emits nothing; network and 503 keep the copy with no error card; 404 and 401 show the error; a message sent during the refresh is not lost; a finished new chat fetches the chat once in the background.
- [x] `ChatPrefetch.prefetchRecent`: requests `/v1/chats?limit=20`, skips unchanged chats, updates changed ones, saves `updated_at` with the chat, skips chats with a pending job, fetches chats and analyses one at a time, continues after a 404 (deleting its group), stops on another failure, ignores a concurrent call and never throws.
- [x] API and fake data sources cover `fetchAnalysis(chatId, analysisId)` and the recent-chats list.
- [ ] `chat_injection` wires the caching source, repository cache and prefetcher when a backend and cache exist.

## Steps / TODO

Each step ends with: analyze + tests, tick here, commit, push.

- [x] 1. Add the temporary `JsonCache` port, `CachedChatDataSource`, data-source changes for chat id/list, and tests.
- [x] 2. Add `ChatPrefetch` with tests and register it in `chat_injection.dart`.
- [x] 3. Add `ChatRepository.savedChat` and 404 group deletion with tests; pass the cache to the repository in injection.
- [ ] 4. Update `ChatCubit.openChat` for copy-first/refresh and background save on `done`, with tests and injection wiring.
- [ ] Final: definition of done (AGENTS.md section 11)

## Shared-code proposals

None applied. Issue #190 (`lib/core/services/storage/json_cache.dart`) is not merged yet. As issue #191 allows starting with a fake, the chat feature defines a temporary matching `JsonCache` / `UserJsonCache` port in `lib/features/chat/data/datasources/json_cache.dart`. Once #190 lands, replace that import with the core storage interface, read it from DI, and delete the temporary file. This branch must not merge before #190 is merged and v1.0.2 is released.

#193 will call `ChatPrefetch.prefetchRecent` (registered in `chat_injection.dart`) from `lib/app.dart`.

## Observed issues (not fixed)

_None yet._

## Progress log

- 2026-12-25: Started issue #191 on `feature/chat/offline-chats` (based on the unmerged #183 branch because items 3, 4 and 9 touch the same code).
- 2026-12-25: Step 1: temporary `JsonCache` port, `CachedChatDataSource`, `fetchAnalysis(chatId, analysisId)` and `fetchRecentChats`; tests pass.
- 2026-12-25: Step 2: `ChatPrefetch.prefetchRecent` and DI registration; tests pass.
- 2026-12-25: Step 3: `ChatRepository.savedChat`, 404 group deletion, repository cache wiring; tests pass.
