#!/usr/bin/env sh
# Install the backend on this machine (macOS, Linux, Git Bash): sh backend/setup.sh
# Safe to run again: it reuses .venv and never overwrites .env.
set -e
cd "$(dirname "$0")"

# 1. Python 3.12 or newer.
PY=
for c in python3 python; do
  if "$c" -c 'import sys; sys.exit(sys.version_info < (3, 12))' >/dev/null 2>&1; then
    PY=$c
    break
  fi
done
if [ -z "$PY" ]; then
  echo "Python 3.12 or newer not found. Install it, then run this again." >&2
  exit 1
fi

# 2. Virtual environment and packages.
[ -d .venv ] || "$PY" -m venv .venv
if [ -x .venv/bin/python ]; then VPY=.venv/bin/python; else VPY=.venv/Scripts/python.exe; fi
"$VPY" -m pip install --upgrade pip -q
"$VPY" -m pip install -r requirements.txt -q

# 3. Settings.
if [ -f .env ]; then
  echo "Setup done. backend/.env already exists (left as is)."
else
  cp .env.example .env
  echo "Setup done. Now fill in backend/.env (see backend/README.md), then run: sh backend/run.sh"
fi
