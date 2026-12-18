#!/usr/bin/env sh
# Start the backend on http://localhost:5000 (macOS, Linux, Git Bash): sh backend/run.sh
# Extra arguments go to `flask run`, e.g. sh backend/run.sh --host 0.0.0.0
set -e
cd "$(dirname "$0")"

if [ -x .venv/bin/python ]; then VPY=.venv/bin/python
elif [ -x .venv/Scripts/python.exe ]; then VPY=.venv/Scripts/python.exe
else
  echo "No .venv yet. Run: sh backend/setup.sh" >&2
  exit 1
fi
if [ ! -f .env ]; then
  echo "No backend/.env yet. Run: sh backend/setup.sh, then fill it in." >&2
  exit 1
fi

exec "$VPY" -m flask --app app:create_app run "$@"
