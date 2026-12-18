# Aqdy backend (Flask)

The app talks only to this server. It checks Firebase ID tokens, stores data in Postgres (Supabase) and
calls Gemini. See `docs/architecture.md` and `docs/api-contract.md` at the repo root.

## Setup

Needs Python 3.12 or newer. Run the setup script once per machine (and again after `requirements.txt`
changes). It creates `.venv`, installs the packages and copies `.env.example` to `.env` if there is none:

```sh
backend\setup.bat            # Windows: double-click it, or run it from cmd
sh backend/setup.sh          # macOS, Linux, Git Bash
```

Then fill in `backend/.env` (git-ignored, never commit it):

- `DATABASE_URL`: the team's **shared** Supabase database (`aqdy-shared`). Ask Mazen for the URL
  privately; never paste it in chat, issues or files. It is the transaction pooler URL (port 6543) with
  the psycopg 3 driver: `postgresql+psycopg://USER:PASSWORD@HOST:6543/postgres`.
- `GEMINI_API_KEY`: your own key from Google AI Studio. Test with made-up contracts only.
- `FIREBASE_PROJECT_ID`: the team's Firebase project id.

Plan limits per month (`PLAN_STANDARD_SCANS`, `PLAN_STANDARD_EXPORTS`, `PLAN_PRO_SCANS`, `PLAN_PRO_EXPORTS`)
are optional: by default Standard has 10 scans and 5 exports, Pro is unlimited. Empty means unlimited.

## Run

```sh
backend\run.bat              # Windows
sh backend/run.sh            # macOS, Linux, Git Bash
```

The backend runs on your own PC at `http://localhost:5000` (check `http://localhost:5000/health`). Extra
arguments go to `flask run`, e.g. `sh backend/run.sh --host 0.0.0.0` to reach it from a phone on the same
Wi-Fi. How the app reaches it (USB, emulator, Tailscale): `docs/onboarding.md`. Each dev runs their own
backend; everyone shares one database.

## Database (shared)

Every dev's backend uses the one shared database, so its tables must always match `develop`:

- **Only migrate from `develop`.** After a PR with a migration merges, its author runs, in `backend/` on an up-to-date
  `develop`: `.venv/Scripts/python -m alembic upgrade head` (macOS/Linux: `.venv/bin/python -m alembic upgrade head`).
- **Never run `alembic upgrade` or `downgrade` on the shared database from your own branch.** An
  unmerged migration moves the shared database to a revision nobody else has, and every other backend
  breaks. Try a new migration on your own database first: your own free Supabase project, or the local
  test database (`TEST_DATABASE_URL`, below).
- The data is shared too: use only made-up test accounts and contracts, and do not change other devs'
  rows by hand.

## Test

```sh
python -m pytest
```

Tests never touch Firebase, Gemini or the app's database (`DATABASE_URL`). Tests that use the `db` fixture
(the `me` tests) run on a separate local Postgres from `TEST_DATABASE_URL`: the fixture migrates it and rolls
back each test. Without `TEST_DATABASE_URL` those tests are skipped. To run them, create an empty database
(e.g. `createdb aqdy_test`) and set `TEST_DATABASE_URL=postgresql+psycopg://postgres@localhost:5432/aqdy_test`
in `.env`. Never point it at a database whose data you need.

## Adding a feature

1. Your package is `app/features/<feature>/`. Expose a Blueprint named `bp` in its `__init__.py`:
   `create_app()` registers it by itself. Never edit `app/__init__.py` or `app/core/`.
2. Tables go in your own `app/features/<feature>/models.py` (subclass `app.core.db.Base`).
3. New or changed tables: a new migration (`alembic revision --autogenerate -m "..."`, then review it).
   Before merging, its `down_revision` is the latest migration on `develop`.
4. Tests in `tests/features/<feature>/`; the `client`, `fake_firebase`, `auth_header` and `db` fixtures
   come from `tests/conftest.py`. Test file names must be unique across `tests/` (there are no
   `__init__.py` files), so prefix them, e.g. `test_reminders_routes.py`.
5. Plan limits: call `app.features.me.services.limits.check_and_count(user_id, "scan" | "export")` before the
   work. It raises `403 plan_limit_reached`, or counts one use inside your transaction: the use is final
   when you commit, so a request that fails before its commit costs the user nothing.

A protected route and an error, in short:

```python
from flask import Blueprint, g
from app.core.auth import require_auth
from app.core.errors import ApiError

bp = Blueprint("reminders", __name__, url_prefix="/v1/reminders")

@bp.get("/<rid>")
@require_auth                       # 401 unauthorized without a valid token; sets g.user_id
def get_reminder(rid):
    raise ApiError(404, "not_found", "Reminder not found")  # body: {"error": {"code", "message"}}
```

Use `app.core.db.session` for queries. In a background thread, call `session.remove()` when the job ends.
