# Task: local backend setup and run scripts (D1)

- **Branch:** `backend/d1-local-scripts`
- **Feature:** backend groundwork
- **Dev:** MazenGomaa
- **Goal:** Every dev installs and starts the backend on their own PC with one script, against the shared
  `aqdy-shared` database. Replaces D1 "deploy to Render" (Render needs a payment method).

## Scope declaration

- `backend/setup.sh`, `backend/setup.bat`, `backend/run.sh`, `backend/run.bat` (new), `backend/README.md`,
  this file.
- The scripts are new paths: the `docs/backend-url` PR adds them to MazenGomaa's Owns list and rewrites
  D1/R4 in `docs/team-plan.md`.

Out of scope: running migrations from the scripts (the shared database is migrated only from `develop`),
the R4 scheduler (8asmalaHesham), `docs/` changes (on `docs/backend-url`).

## UI reference

None.

## Tests to write first

Shell scripts, no pytest. Checked by hand on Windows (Git Bash and cmd):

- [x] `setup.sh` and `setup.bat` on a fresh copy (no `.venv`, no `.env`): create both, exit 0.
- [x] Both again on an existing setup: reuse `.venv`, leave `.env` as is, exit 0.
- [x] `run.sh` with a filled `.env`: `GET /health` returns `{"status": "ok"}` on port 5000.
- [x] `run.bat` starts Flask (it stopped only on the placeholder `.env`, see Observed issues).

## Steps / TODO

- [x] 1. Scripts: setup (Python >= 3.12 check, `.venv`, packages, `.env` from example) and run.
- [x] 2. `backend/README.md`: setup and run with the scripts, shared database, migrate only from `develop`.
- [x] Final: definition of done (AGENTS.md section 11)

## Shared-code proposals

_None._

## Observed issues (not fixed)

- `backend/.env.example` has no `GEMINI_API_KEY` line, but `app/features/chat/gemini_service.py` raises
  at import without it, so a fresh `.env` from the example cannot start Flask. The chat owner should add
  the line (with a placeholder) in their next backend PR. The same import makes local `pytest` fail at
  collection unless `GEMINI_API_KEY` is set (CI sets `fake-key`); with it, all 123 tests pass.

## Progress log

- 2026-12-18: scripts and README.
