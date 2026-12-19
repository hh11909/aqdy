# Task: C6 Read endpoints

- **Branch:** `feature/chat/c6-read`
- **Feature:** `chat`
- **Dev:** amr0khaled
- **Goal:** Add `GET /v1/chats/{chat_id}` (chat + messages + pending job) and `GET /v1/analyses/{analysis_id}` (stored analysis JSON), both `@require_auth` with ownership checks returning `404 not_found` for missing or foreign resources.
- **Dependencies:** C3 (chat endpoints), C4/C5 (jobs + analysis stored by `create_chat`)

## Scope Declaration

- `backend/app/features/chat/routes.py` — `get_chat`, `get_analysis` routes
- `backend/tests/features/chat/routes/test_routes.py` — GET tests (200/404/401, own/other-user/missing)
- `docs/tasks/feature-chat-c6-read.md`

Out of scope: `GET /v1/analyses/{analysis_id}/pdf` (separate contract item), D1–D5 `GET /v1/chats` list filters (H1, history lane), docs/api-contract.md (protected path, already documents both endpoints).

## Tests to Write First

- [ ] GET /v1/chats/{chat_id} own chat → 200, messages + pending_job_id
- [ ] GET /v1/chats/{chat_id} missing → 404 not_found
- [ ] GET /v1/chats/{chat_id} other user → 404 not_found
- [ ] GET /v1/chats/{chat_id} no token → 401
- [ ] GET /v1/analyses/{analysis_id} own → 200 with all fields
- [ ] GET /v1/analyses/{analysis_id} missing → 404 not_found
- [ ] GET /v1/analyses/{analysis_id} other user → 404 not_found
- [ ] GET /v1/analyses/{analysis_id} no token → 401

## Steps / TODO

Each step ends with: analyze + tests, tick here, commit, push.

- [x] 1. Add `get_chat` and `get_analysis` routes to routes.py
- [x] 2. Write GET tests in test_routes.py
- [x] 3. Run chat + core tests, all pass
- [x] 4. Merge origin/develop, resolve conflicts, commit and push `feature/chat/c6-read`
- [x] 5. Open PR targeting `develop` (open, not merged — merge needs explicit authorization)
- [ ] Final: definition of done (AGENTS.md section 11)

## Shared-code proposals

None. `docs/api-contract.md` already documents both endpoints (lines 165–193) and is a protected path — not touched.

## Observed issues (not fixed)

None yet.

## Progress log

- 2026-12-19: Branch `feature/chat/c6-read` created from origin/develop. Routes + tests implemented; chat 48 passed, core 57 passed, 3 skipped. Committed and pushed.
- 2026-12-19: Merged origin/develop into `feature/chat/c6-read`, resolved conflicts in routes.py and test_routes.py. chat 65 passed, 2 skipped; core 57 passed, 3 skipped. PR #56 updated (head 98d4ff8), open, not merged.
