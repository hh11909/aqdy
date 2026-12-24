# Aqdy (عقدي)

An AI-powered mobile legal assistant that reviews contracts, explains them in plain language,
and flags scams, exploitation, and unfair clauses.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter\&logoColor=white)
![Flask](https://img.shields.io/badge/Flask-Python%203.12%2B-000000?logo=flask\&logoColor=white)
![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20iOS-3DDC84)
![Languages](https://img.shields.io/badge/languages-English%20%7C%20Arabic-blue)
![License](https://img.shields.io/badge/license-GPL--2.0-green)

> **Note:** This app was a project for us to work on and to test how far we could get.

## Overview

Users upload photos or PDFs of a contract. Aqdy extracts and analyzes the document with Google Gemini,
shows the risk level (**safe**, **caution**, or **danger**), flags suspicious or one-sided clauses, checks
fairness for both parties, and explains the contract in Markdown. It keeps a history of analyses, supports
follow-up questions, sends notifications when a review finishes, schedules contract reminders, and exports
the review as a flattened, read-only PDF.

The app is fully bilingual (**English LTR** and **Arabic RTL**) and supports **light and dark themes**.

## Features

* **Contract analysis**: upload JPG, PNG, HEIC, or PDF files; get a structured analysis with risk level,
  flagged clauses (with short quotes), key dates, summary, and a plain-language explanation.
* **Streaming results**: analysis parts appear progressively as they are generated over Server-Sent Events.
* **Follow-up questions**: ask further questions about the stored analysis in the same chat.
* **Read-only PDF export**: download a flattened PDF with no form fields or editable blocks.
* **History**: search and filter past contracts by risk level, date, or contract type, and delete chats.
* **Notifications**: get notified when an analysis finishes while the app is in the background.
* **Reminders**: create, edit, and delete reminders; the phone schedules local notifications and offers
  key dates from the analysis as suggestions.
* **Authentication**: email/password and Google sign-in through Firebase Authentication.
* **Plans**: Standard and Pro tiers; payment is UI-only in v1 (no real billing).

## Tech stack

| Layer       | Technology                                                                                                                             |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| Mobile app  | Flutter, `flutter_bloc`, `go_router`, `get_it`, Dio, Firebase Auth & Messaging, `flutter_local_notifications`, `flutter_markdown_plus` |
| Backend     | Python 3.12+, Flask, SQLAlchemy, Alembic, `google-genai` (Gemini), Firebase Admin (FCM), `fpdf2` / `uharfbuzz` / `pypdf` (PDF)         |
| Database    | Supabase Postgres (accessed only by Flask)                                                                                             |
| AI          | Google Gemini through the `google-genai` Python SDK                                                                                    |
| Auth & push | Firebase Authentication and Firebase Cloud Messaging (Spark plan)                                                                      |
| CI          | GitHub Actions: Flutter analyze/tests + ARB check, backend `pytest` with Postgres 16, signed APK release workflow                      |

## Architecture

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

* The app talks **only** to Flask (plus Firebase Auth to sign in and FCM to receive pushes). It never calls
  Gemini or the database directly and holds no AI or database keys.
* Flask verifies the Firebase ID token, validates uploads, calls Gemini, stores analyses in Postgres,
  generates PDFs, and sends push notifications.
* Uploaded files stay in a temporary folder only until the analysis job ends and are then deleted. Only
  the analysis JSON is stored. Never log contract contents or AI responses.

More detail: [`docs/architecture.md`](docs/architecture.md). Every endpoint:
[`docs/api-contract.md`](docs/api-contract.md). Analysis result and prompts:
[`docs/analysis-schema.md`](docs/analysis-schema.md).

## Project structure

```text
.
├── lib/
│   ├── main.dart, bootstrap.dart, app.dart   # start-up and MaterialApp
│   ├── core/            # config, DI, networking, storage, theme, locale, l10n
│   ├── shared/widgets/  # reusable widgets
│   └── features/        # auth, chat, history, notifications, reminders, settings, subscription
│       └── <feature>/   # data/ domain/ presentation/ l10n/
├── test/                # Flutter widget, cubit, and page tests
├── backend/
│   ├── app/
│   │   ├── core/        # config, DB session, auth, error format
│   │   └── features/    # me, chat, pdf, history, notifications, reminders
│   ├── migrations/      # Alembic migration chain
│   ├── prompts/         # Gemini system prompts
│   ├── tests/           # pytest suite
│   └── README.md        # backend setup, deploy, and testing
├── docs/                # architecture, API contract, analysis schema, UI design, onboarding
├── tool/gen_l10n.sh     # EN/AR ARB validation + l10n generation
└── .github/workflows/   # CI and release builds
```

## Getting started

Prerequisites:

* Flutter stable with the Android toolchain (`flutter doctor`), Git, and Git Bash for `.sh` scripts.
* Python 3.12+ only if you run the backend locally.
* `android/app/google-services.json` for Android builds. It is shared privately by the Firebase admin and
  is git-ignored; get it from the team before building.

Full first-time setup, including Firebase fingerprints and backend keys:
[`docs/onboarding.md`](docs/onboarding.md).

### Flutter app

From the repo root on `develop`:

```Shell
flutter pub get
bash tool/gen_l10n.sh
flutter analyze
flutter test
```

Run the app without a backend (uses fake data):

```Shell
flutter run
```

Point the app at a backend with `--dart-define=BASE_URL=...`:

```Shell
# Shared test backend (built from develop, HTTPS)
flutter run --dart-define=BASE_URL=https://aqdy.onrender.com

# Local Flask from the Android emulator
flutter run --dart-define=BASE_URL=http://10.0.2.2:5000

# Local Flask from a real Android phone over USB
adb reverse tcp:5000 tcp:5000
flutter run --dart-define=BASE_URL=http://127.0.0.1:5000
```

Without `BASE_URL` the app runs on fake data. Release builds require an HTTPS `BASE_URL`. The shared test
backend is `https://aqdy.onrender.com`; it sleeps after 15 minutes idle, so wake it first by opening
`https://aqdy.onrender.com/health` (the first request can take 30–60 s).

### Backend (Flask)

Detailed instructions, deployment, and test database setup are in
[`backend/README.md`](backend/README.md). Short version from `backend/`:

```Shell
python -m venv .venv
.venv\Scripts\activate        # Windows
# source .venv/bin/activate   # macOS / Linux
pip install -r requirements.txt
cp .env.example .env          # fill in DATABASE_URL, GEMINI_API_KEY, ...
alembic upgrade head
flask --app app:create_app run
```

The backend reads its settings from `backend/.env` (local) or the host's environment variables. Never
commit `.env`, `google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`, or
service-account JSON files.

## Testing

| Check                   | Command                                 |
| ----------------------- | --------------------------------------- |
| Flutter static analysis | `flutter analyze`                       |
| All Flutter tests       | `flutter test`                          |
| Feature tests           | `flutter test test/features/<feature>/` |
| EN/AR ARB validation    | `bash tool/gen_l10n.sh --check`         |
| Backend tests           | `cd backend && python -m pytest`        |

Backend tests mock Firebase, Gemini, and FCM. Tests that need a database use `TEST_DATABASE_URL` and are
skipped when it is not set; CI runs them against Postgres 16.

Use **made-up contracts only** for testing. The Gemini free tier may use prompts to improve Google's
products, and the shared test backend is used by the whole team.

## Documentation

| Read                                                 | For                                                                    |
| ---------------------------------------------------- | ---------------------------------------------------------------------- |
| [`AGENTS.md`](AGENTS.md)                             | team rules: lanes, branches, tests, l10n (for people and AI agents)    |
| [`docs/onboarding.md`](docs/onboarding.md)           | first run on a new machine                                             |
| [`docs/architecture.md`](docs/architecture.md)       | how the app, Flask, Gemini, Postgres and Firebase fit together         |
| [`docs/api-contract.md`](docs/api-contract.md)       | every endpoint between the app and Flask                               |
| [`docs/analysis-schema.md`](docs/analysis-schema.md) | the analysis result, streaming order, system prompts                   |
| [`docs/ui-design.md`](docs/ui-design.md)             | screen layouts, tokens, shared widgets, and Figma frames               |
| [`docs/team-plan.md`](docs/team-plan.md)             | roles and order of work                                                |
| [`aqdy-spec.md`](aqdy-spec.md)                       | product spec: screens and behavior                                     |
| [`backend/README.md`](backend/README.md)             | Flask setup, database migrations, Render deployment, and backend tests |

AI agents (Claude Code, Antigravity, Cursor, Copilot) read `AGENTS.md` through `CLAUDE.md`, `GEMINI.md`,
`.cursor/rules/` and `.github/copilot-instructions.md`.

## Team

| Contributor                                            | Area                                                                     |
| ------------------------------------------------------ | ------------------------------------------------------------------------ |
| [@hh11909](https://github.com/hh11909)                 | Flutter platform lead: core groundwork, settings, subscription           |
| [@MazenGomaa](https://github.com/MazenGomaa)           | Backend lead: Flask groundwork, auth, profile/me, PDF export, deployment |
| [@amr0khaled](https://github.com/amr0khaled)           | Chat backend: uploads, Gemini, jobs/SSE, follow-ups                      |
| [@Maro3060](https://github.com/Maro3060)               | Flutter chat screen                                                      |
| [@nesmaelsayed393](https://github.com/nesmaelsayed393) | History and notifications (Flutter + Flask)                              |
| [@8asmalaHesham](https://github.com/8asmalaHesham)     | Reminders (Flutter + Flask)                                              |

## Contributing

Start from the latest `develop`, create one branch per task (`feature/<feature>/<task>`, `backend/<task>`,
`core/<task>`, or `docs/<task>`), keep the diff inside your lane, and open one small PR into `develop`.
Write tests first, keep EN/AR strings in sync, and follow Conventional Commits. Full rules:
[`AGENTS.md`](AGENTS.md) and [`docs/agents/workflow.md`](docs/agents/workflow.md).

## License

Aqdy is released under the GNU General Public License v2.0. See [`LICENSE`](LICENSE).
