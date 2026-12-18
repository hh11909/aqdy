@echo off
rem Start the backend on http://localhost:5000: double-click it, or run backend\run.bat
rem Extra arguments go to "flask run", e.g. backend\run.bat --host 0.0.0.0
setlocal
cd /d "%~dp0"

if not exist .venv\Scripts\python.exe (
  echo No .venv yet. Run backend\setup.bat first.
  pause
  exit /b 1
)
if not exist .env (
  echo No backend\.env yet. Run backend\setup.bat, then fill it in.
  pause
  exit /b 1
)

.venv\Scripts\python.exe -m flask --app app:create_app run %*
pause
