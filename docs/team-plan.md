# Team plan

Who owns what, and in which order. Each dev owns screens **full-stack**: the Flutter feature and the Flask
endpoints behind it, so devs rarely edit the same file. Your AI agent finds your section by your GitHub
username (`AGENTS.md` section 0.2).

## How we work

- Everyone starts from the latest `develop`, after the owner gives the green light that the docs are ready.
- One task = one branch = one small PR into `develop`, merged when done (no big merge at the end).
  hh11909 merges. Branch names: [`AGENTS.md`](../AGENTS.md) section 2.
- You edit only the paths in your **Owns** list below. Anything else is a proposal to its owner
  (`AGENTS.md` section 4).
- Changes to [`api-contract.md`](api-contract.md) or [`analysis-schema.md`](analysis-schema.md) need the
  devs who use them to agree, in their own small `docs/` PR, before code depends on them.
- Backend layout, cross-feature rules, migrations and the shared backend functions:
  [`architecture.md`](architecture.md), "Flask backend".
- How each screen looks: [`ui-design.md`](ui-design.md) (Figma frames in [`ui/`](ui/), tokens, shared
  widgets, per-screen layout, data and what to skip). The **UI** line in your section says which parts
  are yours. Spec and contract win over the design; anything in the Figma file that is not in
  `ui-design.md` or `ui/` is ignored.

## Who owns what

| GitHub | Flutter | Flask | Load |
|---|---|---|---|
| hh11909 | groundwork (router, themes, token interceptor, SSE reader, packages), `settings`, `subscription` | none | medium, front-loaded |
| MazenGomaa | `auth` | backend groundwork, `me` (`/v1/me`, plan limits, usage), deploy | medium, front-loaded and blocking |
| amr0khaled | none | `chat`: uploads, Gemini, schema check, jobs + SSE, follow-ups | heavy |
| Maro3060 | `chat` (whole screen) | `pdf`: Arabic PDF export | heavy |
| nesmaelsayed393 | `history`, `notifications` | `history`, `notifications` (FCM service, devices, feed) | medium |
| 8asmalaHesham | `reminders` | `reminders` (CRUD, dispatch, scheduler) | medium |

## Rule: nobody waits on a person

The contract is the only hard gate. After it, **every dev codes against the docs, never against another
dev's unfinished work**:

- **Flutter features** put a fake data source in their own `data/` (for example
  `data/datasources/fake_chat_remote_data_source.dart`) that returns JSON exactly as in `api-contract.md`.
  The repository and Cubits do not know it is fake. When the endpoint is live, add the real data source and
  switch one registration. Fakes stay for tests.
- **Backend** mocks Gemini, Firebase and FCM in tests (as `AGENTS.md` requires anyway). Until their owners'
  code merges, callers mock `check_and_count` (MazenGomaa) and the FCM functions (nesmaelsayed393) from
  their signatures in `architecture.md`, "Shared backend functions".
- **Before B1 merges**, backend devs build their feature in a local Flask app of their own, then move it
  into `backend/app/features/<feature>/`.
- **Flutter groundwork** that is not there yet: build the page and its Cubit now and test them with widget
  tests (`test/helpers/localized_app.dart`); plug it in when the piece lands. Never copy core logic into a
  feature to get around it.

## Gate 0: the contract (owner, before the green light)

PR #9 merged into `develop`: `api-contract.md`, `analysis-schema.md`, the prompts, this plan. Nothing below
starts before it. After it, a contract change is a small `docs/` PR, not a blocker.

## hh11909

Flutter platform lead. Reviews shared-code proposals and merges PRs.

### Owns

`lib/core/**`, `lib/shared/**`, `lib/main.dart`, `lib/app.dart`, `lib/bootstrap.dart`, `pubspec.yaml`,
`pubspec.lock`, `analysis_options.yaml`, `tool/**`, `.github/workflows/**`, `lib/features/settings/**`,
`lib/features/subscription/**`, `test/core/**`, `test/shared/**`, `test/helpers/**`,
`test/features/settings/**`, `test/features/subscription/**`.

### Tasks (in order)

1. G1 router + one route list per feature (a feature exposes its routes; hh11909 adds one line to register
   it) + app shell with the history drawer slot. Branch `core/g1-router`.
2. G2 light and dark themes (`ThemeData` from `AppBrandColors`). `core/g2-themes`.
3. G3 Dio interceptor that adds the Firebase ID token, retries once on `401` with a fresh token.
   `core/g3-token`.
4. G4 SSE reader on top of Dio (events in, typed stream out, reconnect). `core/g4-sse`.
5. G5 packages: file picking, Markdown, local notifications (shows a push while the app is open), FCM token
   handling. `core/g5-packages`.
6. G6 design: tokens from the Figma frames (light and dark `ColorScheme`, risk colors extension), bundled
   fonts (Tajawal; IBM Plex Serif headings, Fira Sans body), text theme, shapes; inner-screen header
   (title and actions set by the route, back arrow, avatar), drawer, `AppFilterChip`, `AppStatusPill`,
   section card (`ui-design.md`, "Tokens" and "Shared widgets").
   `core/g6-design`.
7. S1 settings screen: theme, language, account switcher, delete account, payment-method modal (stub), and
   the drawer's profile footer; calls `PUT /v1/me`, `DELETE /v1/me`. `feature/settings/s1-settings`.
8. S2 subscription screen: Standard / Pro tiers, upgrade calls `PUT /v1/me/plan` (payments stubbed).
   `feature/subscription/s2-subscription`.

### UI

Tokens, fonts, shared widgets, the drawer shell and its profile footer; Settings with the payment modal;
Subscription. `ui-design.md`: "Tokens", "Shared widgets", "Drawer", "Settings", "Subscription".

### Day 1

G1 router. Needs nothing.

### Waits on

S1, S2 on the real `/v1/me` (MazenGomaa, B2). Until then: a fake profile data source.

## MazenGomaa

Backend groundwork lead (`backend/app/core/`), like hh11909 for `lib/core/`.

### Owns

`backend/app/__init__.py`, `backend/app/core/**`, `backend/app/features/__init__.py`,
`backend/app/features/me/**`, `backend/requirements.txt` and `backend/.env.example` (their structure; others
append lines, see "Every dev also owns"), `backend/alembic.ini`,
`backend/migrations/env.py` and the first migration, `backend/tests/conftest.py`, `backend/tests/core/**`,
`backend/tests/features/me/**`, `backend/README.md`, `backend/setup.sh`, `backend/setup.bat`,
`backend/run.sh`, `backend/run.bat`, `lib/features/auth/**`, `test/features/auth/**`.
In B1 only: the first `models.py` of every backend feature (then each belongs to its feature's owner).

### Tasks (in order)

1. B1 Flask groundwork: `create_app()` that registers every feature, config from environment, db session,
   Alembic setup, error format, `/health`, test fixtures with mocked Firebase, **every table's model and the
   first migration** (from the Data table in `architecture.md`, with `ON DELETE CASCADE`).
   Branch `backend/b1-groundwork`.
2. B2 `GET/PUT/DELETE /v1/me`, `PUT /v1/me/plan`, `usage` and
   `check_and_count(user_id, kind)`. `feature/me/b2-me`.
3. A1 auth screens: login (with forgot password), sign-up, complete profile, Google sign-in on
   `firebase_auth`, with a fake profile data source, styled as in `ui-design.md`. `feature/auth/a1-screens`.
4. A2 auth on the real `/v1/me`. `feature/auth/a2-real-me`.
5. D1 setup and run scripts so every dev runs the backend on their own PC against the shared database
   (Render dropped: it needs a payment method). `backend/d1-local-scripts`.

### UI

Login, Sign up, Complete profile. `ui-design.md`: "Login", "Sign up and complete profile".

### Day 1

B1. It blocks every backend dev's move into `backend/app/features/`, so it goes first and small.

### Waits on

A1 placing its screens in the app: G1 router (hh11909). Until then: widget tests.

## amr0khaled

All chat Flask work. No Flutter part.

### Owns

`backend/app/features/chat/**`, `backend/prompts/**`, `backend/tests/features/chat/**`.

### Tasks (in order)

1. C1 files service: temp folder, MIME check by content (JPG, PNG, HEIC, PDF only), size and count limits,
   delete when the job ends. Branch `feature/chat/c1-files`.
2. C2 Gemini service: prompts, response schema, validation against `analysis-schema.md` (one retry).
   `feature/chat/c2-gemini`.
3. C3 `POST /v1/chats` and `POST /v1/chats/{chat_id}/messages` (calls `check_and_count(user_id, "scan")`).
   `feature/chat/c3-post-chats`.
4. C4 job runner + `GET /v1/jobs/{job_id}/events` (SSE); when a job ends while the app is away, calls
   `add_notification` + `send_to_user`. `feature/chat/c4-jobs-sse`.
5. C5 follow-ups: chat system prompt + stored analysis + recent history, Markdown back.
   `feature/chat/c5-follow-ups`.
6. C6 `GET /v1/chats/{chat_id}` and `GET /v1/analyses/{analysis_id}`. `feature/chat/c6-read`.

### UI

None. The chat answer card shows the analysis fields as they are (`ui-design.md`, "Chat"): no schema change
for the design.

### Day 1

C1 and C2 in a local Flask app of your own (Gemini mocked in tests).

### Waits on

B1 (tables, app), B2 (`check_and_count`), N1 (FCM functions). Until then: mocks from their signatures.

## Maro3060

The whole Flutter chat screen, plus the PDF export endpoint.

### Owns

`lib/features/chat/**`, `test/features/chat/**`, `backend/app/features/pdf/**`,
`backend/tests/features/pdf/**`.

### Tasks (in order)

1. P1 Arabic PDF proof of concept from a sample analysis JSON (riskiest unknown). Branch
   `feature/chat/p1-pdf-poc`.
2. F1 chat page, attachments, MIME check (JPG, PNG, HEIC, PDF only), on a fake data source that emits
   schema-shaped events. `feature/chat/f1-page`.
3. F2 streaming view: skeleton, risk card, clause cards, Markdown. `feature/chat/f2-stream-view`.
4. F3 follow-up questions. `feature/chat/f3-follow-ups`.
5. P2 `GET /v1/analyses/{analysis_id}/pdf`: flattened, read-only; calls
   `check_and_count(user_id, "export")`. `feature/chat/p2-pdf-endpoint`.
6. F4 export action in the chat screen. `feature/chat/f4-export`.
7. F5 switch to the real chat endpoints and SSE. `feature/chat/f5-real`.

### UI

The whole chat screen: empty state, messages, the analysis card, skeletons, input bar. `ui-design.md`,
"Chat".

### Day 1

P1 (needs nothing), then F1.

### Waits on

G4 SSE reader and G3 token (hh11909), C3/C4 (amr0khaled) for F5; B1, B2 for P2; G6 (hh11909) for the
contract title and export button in the header. Until then: the fake data source; `check_and_count`
mocked; export from the answer card's action row.

## nesmaelsayed393

History and notifications, both sides. Owns the FCM service that chat and reminders call.

### Owns

`lib/features/history/**`, `lib/features/notifications/**`, `test/features/history/**`,
`test/features/notifications/**`, `backend/app/features/history/**`,
`backend/app/features/notifications/**`, `backend/tests/features/history/**`,
`backend/tests/features/notifications/**`.

### Tasks (in order)

1. H1 `GET /v1/chats` (search, risk and type filters, dates, cursor) and `DELETE /v1/chats/{chat_id}`.
   Reads chat tables; deleting cascades. Branch `feature/history/h1-endpoints`.
2. H2 history drawer: list, search, filter chips, delete. `feature/history/h2-drawer`.
3. N1 FCM service (`send_to_user`, `add_notification`, exactly as in `architecture.md`) and
   `/v1/devices`. `feature/notifications/n1-fcm-devices`.
4. N2 `GET /v1/notifications`, read and read-all. `feature/notifications/n2-feed`.
5. N3 notifications screen, push handling, tapping opens the chat. `feature/notifications/n3-screen`.

### UI

The drawer's history part (search, filter chips, list) and the Notifications screen. `ui-design.md`:
"Drawer" (item 4), "Notifications".

### Day 1

H2 drawer on a fake history data source; H1 in a local Flask app of your own.

### Waits on

B1 (tables), G1 (drawer slot), G5 (FCM token, local notifications) for N3. Until then: fakes and widget
tests.

## 8asmalaHesham

Reminders, both sides.

### Owns

`lib/features/reminders/**`, `test/features/reminders/**`, `backend/app/features/reminders/**`,
`backend/tests/features/reminders/**`, `backend/scheduler.sh`, `backend/scheduler.bat` (R4).

### Tasks (in order)

1. R1 `/v1/reminders` CRUD (`GET` upcoming/past, `POST`, `PATCH`, `DELETE`). Branch
   `feature/reminders/r1-crud`.
2. R2 `POST /internal/reminders/dispatch`: secret header, due reminders -> `add_notification` +
   `send_to_user`, mark sent. `feature/reminders/r2-dispatch`.
3. R3 reminders screen (upcoming/past), create/edit modal, suggestions from the analysis's `key_dates`.
   `feature/reminders/r3-screen`.
4. R4 scheduler script that runs on the dev's PC and calls dispatch on their local backend every few
   minutes (`backend/scheduler.bat` and `backend/scheduler.sh`, next to D1's scripts). `feature/reminders/r4-scheduler`.

### UI

Remind me screen and the create/edit modal. `ui-design.md`, "Remind me".

### Day 1

R3 screen on a fake reminders data source; R1 in a local Flask app of your own.

### Waits on

B1 (tables), N1 (FCM functions) for R2, D1 (local backend scripts) for R4. Until then: mocks and fakes.

## Every dev also owns

- Your own migrations in `backend/migrations/versions/`, touching only your feature's tables.
- New lines for your feature in `backend/requirements.txt` and `backend/.env.example` (say so in the PR).
- Your task file `docs/tasks/<branch>.md`.

## Order and dependencies

Merge order: an arrow means the task on the right merges after the one on the left. Work starts earlier
than its arrows on fakes, mocks or a local Flask app of your own ("Day 1" in each section).

```mermaid
flowchart LR
  G0["Gate 0: PR #9 merged"] --> B1
  G0 --> G1
  G1 --> G2
  G1 --> G3 --> G4
  G1 --> G5
  G2 --> G6
  B1 --> B2
  B1 --> D1
  G1 --> A1
  B2 --> A2
  B2 --> S["S1-S2 settings, subscription"]
  G6 --> S
  B1 --> C12["C1-C2 files, Gemini"]
  C12 --> C3
  B2 --> C3
  C3 --> C4
  N1 --> C4
  C4 --> C5 --> C6
  B2 --> P2
  G3 --> F5
  G4 --> F5
  C4 --> F5
  B1 --> H1
  G1 --> H2
  H1 --> H2
  B1 --> N1 --> N2 --> N3
  G5 --> N3
  B1 --> R1 --> R2
  N1 --> R2
  D1 --> R4
  R2 --> R4
  F5 --> E2E["End-to-end on a real phone"]
  N3 --> E2E
  R4 --> E2E
```

## Switching from fakes to real (integration)

When a backend task merges (and its migration is applied to the shared database), the Flutter owner of that screen adds
the real data source in a small PR. In order: `/v1/me` (MazenGomaa, A2), reminders (8asmalaHesham), chats +
SSE (Maro3060, F5), history and notifications (nesmaelsayed393), PDF (Maro3060).

## Rebalancing

If one dev runs ahead or falls behind, D1 (local backend scripts) and R4 (scheduler) can move between MazenGomaa
and 8asmalaHesham. Moving a task means editing this file in a `docs/` PR.

## Proposals to hh11909 (not done)

- CI lane check (`ci.yml`) to read each dev's **Owns** list instead of only `feature/<feature>` Flutter
  paths. Today it warns on backend paths; the warning does not block.
- Optional: a GitHub `CODEOWNERS` file so each PR asks its owner for review.

## Notes

- Payments stay stubbed in v1 (UI only).
- Rough size: Flask groundwork about 1 week; chat backend 2-3 weeks; Flutter groundwork about 1 week;
  whole app 4-6 weeks for one person, less in parallel.
