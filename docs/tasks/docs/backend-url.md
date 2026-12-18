# Task: how devs run and reach the backend (no Render)

- **Branch:** `docs/backend-url`
- **Feature:** docs
- **Dev:** MazenGomaa
- **Goal:** The docs match the testing setup after Render was dropped: each dev runs the backend on their
  own PC with D1's scripts, one shared Supabase database, the app reaches it by `adb reverse`, the emulator
  or Tailscale, and R4's scheduler runs on the dev's PC.

## Scope declaration

- `docs/onboarding.md` (section 4 rewritten, new section 5), `docs/team-plan.md` (D1, R4, Owns of
  MazenGomaa and 8asmalaHesham, integration and rebalancing notes), `docs/architecture.md` (reminders,
  environments), `docs/api-contract.md` (Render mentions only: no endpoint, field or event changes),
  this file.
- Agreed by the owner on 2026-12-18. Goes with `backend/d1-local-scripts` (the scripts and
  `backend/README.md`).

## Tests to write first

Docs only. Check: no `Render` or "shared test backend" mentions left (only the "Render dropped" reason in D1).

## Steps / TODO

- [x] 1. Onboarding section 5: `BASE_URL` by `--dart-define`; `adb reverse`, emulator, Tailscale Serve.
- [x] 2. Onboarding section 4: setup/run scripts, shared database, personal Gemini key.
- [x] 3. team-plan, architecture, api-contract: Render removed, D1 and R4 retargeted.
- [x] Final: definition of done (AGENTS.md section 11)

## Shared-code proposals

_None._

## Observed issues (not fixed)

_None._

## Progress log

- 2026-12-18: onboarding section 5 (2fbaa3e); then sections 4, team-plan, architecture, api-contract.
