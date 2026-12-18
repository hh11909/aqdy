# Architecture

How Aqdy's parts fit together. Product behavior is in [`aqdy-spec.md`](../aqdy-spec.md); the
app <-> backend contract is in [`api-contract.md`](api-contract.md); the analysis result is in
[`analysis-schema.md`](analysis-schema.md). Team rules are in [`AGENTS.md`](../AGENTS.md).

## Overview

```mermaid
flowchart LR
  App["Flutter app<br/>(Android, iOS)"] -- "HTTPS + Firebase ID token<br/>JSON, uploads, SSE" --> Flask["Flask backend<br/>(backend/)"]
  App -- "sign in" --> FAuth["Firebase Auth"]
  Flask -- "verify token" --> FAuth
  Flask -- "google-genai" --> Gemini["Gemini"]
  Flask -- "SQLAlchemy" --> DB[("Supabase Postgres")]
  Flask -- "push" --> FCM["Firebase Cloud Messaging"]
  FCM --> App
```

- **The app talks only to Flask** (and to Firebase Auth to sign in, and FCM to receive pushes). It never
  calls Gemini or the database directly, and holds no AI or database keys.
- **Flask** checks the Firebase ID token on every request, validates uploads, calls Gemini, stores results
  in Postgres, builds the PDF and sends push notifications.
- **Firebase** is used for Auth (email/password and Google sign-in) and FCM only, on the free Spark plan.
- **Gemini** is called from Flask with the `google-genai` Python SDK.
- **Supabase** is used only as a Postgres database. Only Flask connects to it.

## Main flow: analyzing a contract

1. The user attaches JPG/PNG/HEIC/PDF files and sends. The app checks the MIME type first.
2. The app posts the files to Flask. Flask checks the token, the file types (by content), size and plan
   limits, saves the files to a temp folder, creates a job and answers `202` with a `job_id`.
3. A background worker sends the files and the analysis system prompt to Gemini with the response schema.
4. Flask streams the result to the app as SSE events (`risk`, `clause`, `key_dates`, `explanation`,
   `done`). The app shows a skeleton, then fills in the parts as they arrive.
5. Flask validates the full JSON (one retry), stores it once, then **deletes the uploaded files**.
6. If the app was not connected when the job ended (for example the user backgrounded it), Flask adds a
   notification and sends an FCM push that opens the chat.

Follow-up questions (messages without a file) send the stored analysis and recent chat history to Gemini
with the chat system prompt, and stream back Markdown.

## Data

Stored in Postgres (owned by Flask; tables created with Alembic migrations):

| Table | Holds | Owner (backend feature) |
|---|---|---|
| `users` | Firebase `uid` (key), email, full name, gender, age, locale, plan | `me` |
| `usage` | per user and month: scans and exports used | `me` |
| `chats` | owner, title, timestamps | `chat` |
| `messages` | chat, role (user/assistant), kind (analysis/follow_up), text or Markdown, file count | `chat` |
| `analyses` | chat, message, `schema_version`, `prompt_version`, the analysis as `JSONB`, plus `risk_level` and `contract_type` copied out for filters | `chat` |
| `jobs` | kind, status (queued/running/done/failed), error code, timestamps | `chat` |
| `reminders` | user, chat, name, `remind_at` (UTC), sent flag | `reminders` |
| `notifications` | user, type, chat, reminder (for `reminder_due`), read flag | `notifications` |
| `devices` | FCM token, user, platform | `notifications` |

Every foreign key to `users` and to `chats` is `ON DELETE CASCADE`. Deleting an account or a chat removes
its rows in the other features' tables, with no code from those features.

**Not stored anywhere:** the uploaded files (temp folder only, deleted when the job ends), and contract text
beyond the short quotes inside the analysis. Search "by content" searches the analysis text.

**On the device:** login session (Firebase), theme and language (`PreferencesStore`), tokens or secrets
(`SecureStore`). Reminders are not on the device: Flask stores them and sends their pushes.

## Reminders

The app creates, edits and deletes reminders through Flask (`/v1/reminders`). An outside scheduler (for
the testing phase a small script on the dev's PC next to their local backend; Cloud Scheduler on Cloud Run
before launch) calls
`POST /internal/reminders/dispatch` every few minutes with a secret header. Flask finds the due reminders,
sends an FCM push to each of the user's devices, adds a `reminder_due` notification and marks the reminder
sent.

## Flutter app

Feature-first clean architecture with `flutter_bloc` (rules in `AGENTS.md` section 6):

```
lib/
├── main.dart, bootstrap.dart, app.dart   # start-up, error handlers, MaterialApp (protected)
├── core/                                 # protected: shared groundwork
│   ├── config/      # AppConfig: ENV and BASE_URL from --dart-define
│   ├── di/          # get_it registrations
│   ├── error/       # exceptions, failures, Result<T>, FailureMapper
│   ├── network/     # DioFactory, ApiClient, DioExceptionMapper
│   ├── services/    # storage (preferences, secure)
│   ├── locale/      # LocaleCubit
│   ├── theme/       # theme extensions (AppBrandColors)
│   └── l10n/        # shared strings + generated delegate registry
├── shared/widgets/                       # protected: reusable widgets
└── features/<feature>/                   # one folder per feature
    ├── data/ domain/ presentation/ l10n/
```

Features: `auth`, `chat`, `history`, `notifications`, `reminders`, `settings`, `subscription`.

Shared groundwork still to build (by hh11909, the platform lead, in `core/`): router, light/dark themes, Firebase
initialization, a Dio interceptor that adds the Firebase ID token, an SSE stream reader on top of Dio, and
packages for file picking, Markdown, and showing a push while the app is open (local notifications). Features that need them wait for, or propose,
these pieces (`AGENTS.md` section 4).

## Flask backend (`backend/`)

Split by feature, like the Flutter app, so each feature's backend has one owner (owners:
[`team-plan.md`](team-plan.md)). Names inside a feature may change; the boundaries stay.

```
backend/
├── app/
│   ├── __init__.py          # create_app(): config, db, token check, then registers every feature
│   ├── core/                # shared backend groundwork: config, db session, Firebase token check,
│   │                        #   error format, base model
│   └── features/
│       ├── me/              # users, usage; /v1/me (incl. /plan); plan limits (check_and_count)
│       ├── chat/            # chats, messages, analyses, jobs; uploads + MIME check, Gemini, schema
│       │                    #   validation, job runner, SSE, follow-ups; chat and analysis read routes
│       ├── pdf/             # Arabic PDF export: GET /v1/analyses/{id}/pdf
│       ├── history/         # GET /v1/chats (search, filters), DELETE /v1/chats/{id}
│       ├── notifications/   # notifications, devices; FCM service; /v1/notifications, /v1/devices
│       └── reminders/       # reminders; /v1/reminders, POST /internal/reminders/dispatch
│           # each feature: __init__.py (exposes `bp`, a Blueprint), routes.py, models.py, services/
├── migrations/versions/     # Alembic, one chain
├── prompts/                 # system prompts (analysis_system.md, chat_system.md)
├── tests/                   # pytest: conftest.py, core/, features/<feature>/
├── requirements.txt
├── .env.example             # placeholders only; the real .env is git-ignored
└── README.md                # how to run it
```

Settings come from environment variables (`backend/.env` locally, the host's settings in deployment):
database URL, Gemini API key and model name, Firebase project id, path to the Firebase service-account
JSON (FCM only), upload limits, plan limits, the reminder dispatch secret. No setting is hard-coded.

Rules:

1. **Registration:** `create_app()` imports every package under `app/features/` and registers its `bp`.
   Adding a feature never edits a shared file.
2. **Using another feature:** a backend feature may import another feature's models and public service
   functions (read them, call them). It never edits that feature's files: a needed change is a proposal to
   its owner. The Flutter rule is different and unchanged: Flutter features never import each other.
3. **Migrations:** one chain. The first migration (backend groundwork, task B1) creates every table in the
   Data table above; each feature's `models.py` then belongs to that feature's owner. A later migration
   touches only its own feature's tables. Before merging, its `down_revision` points at the latest
   migration on `develop`; if another one merged first, update it in a new commit. Never edit a merged
   migration.
4. **`requirements.txt` and `.env.example`:** shared. Add only your feature's pinned packages or
   placeholders, as new lines, and say so in the PR.

### Shared backend functions

Called across features. Callers mock them from these signatures until the owner's code merges.

- `app.features.me.services.limits.check_and_count(user_id: str, kind: Literal["scan", "export"]) -> None`:
  raises the `403 plan_limit_reached` error when the user's monthly limit for `kind` is used up, otherwise
  counts one use. Called by `chat` (scan) and `pdf` (export). It counts inside the caller's database
  transaction and does not commit: the use is final when the caller commits its own work.
- `app.features.notifications.services.fcm.send_to_user(user_id: str, data: dict[str, str], notification: dict | None = None) -> None`:
  sends a push to every device of the user; `notification` is `{"title": str, "body": str}`. Called by
  `chat` (job ended while the app was away) and `reminders` (dispatch).
- `app.features.notifications.services.fcm.add_notification(user_id: str, type: str, chat_id: str, reminder_id: str | None = None) -> str`:
  adds a notification to the feed and returns its `notification_id` (for the push data). Same callers.

## Environments (testing phase)

There is no hosted test server. Each dev runs the backend on their own PC; all of them share one database.

| Part | Where it runs |
|---|---|
| Flask | each dev's PC (`backend/setup` and `backend/run` scripts, port 5000) |
| Database | one shared Supabase project (`aqdy-shared`), migrated only from `develop` |
| Gemini | each dev's own AI Studio key (free tier) |
| Firebase | the one shared project (Spark) |
| Reminders scheduler | a script on the dev's PC calling their local backend (R4) |

- The app reaches a local backend over USB (`adb reverse`), the emulator (`10.0.2.2`), or Tailscale for a
  release build: [`onboarding.md`](onboarding.md) section 5. Without `BASE_URL` the app uses fake data.
- Rules for the shared database (only `develop` migrates it): `backend/README.md`.
- **Test with made-up contracts only.** The Gemini free tier may use prompts to improve Google's products.
- Before launch: Flask moves to Cloud Run, Gemini moves to Vertex AI (paid, no training on our data), and
  background jobs get a real queue. These are hosting and configuration changes; the API contract stays.

Setup steps per machine: [`onboarding.md`](onboarding.md).

## Security and privacy

- All app <-> Flask traffic is HTTPS outside local development. Every `/v1` request needs a valid Firebase
  ID token; users see only their own data.
- Files are checked by MIME type in the app and again by content in Flask. Only JPG, PNG, HEIC and PDF.
- Uploaded files are deleted when the job ends. Never log contract text, analysis text, file names or AI
  responses; log ids and error codes only.
- Keys live only in environment variables or git-ignored files. Committed `*.example` files hold
  placeholders.
- Exported PDFs are flattened and read-only.

## Tooling and CI

- `tool/gen_l10n.sh`: the only tool script. Checks EN/AR ARB parity, runs `flutter gen-l10n` per feature,
  rebuilds the delegate registry.
- `.github/workflows/ci.yml`: ARB check, l10n generation, `flutter analyze`, `flutter test`, lane check.
  `release.yml`: builds the signed APK.
- CI has **no Python job yet**: backend tests run locally with `pytest` until one is added.
