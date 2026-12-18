@echo off
rem Install the backend on this Windows machine: double-click it, or run backend\setup.bat
rem Safe to run again: it reuses .venv and never overwrites .env.
setlocal
cd /d "%~dp0"

rem 1. Python 3.12 or newer.
python -c "import sys; sys.exit(sys.version_info < (3, 12))" >nul 2>&1
if errorlevel 1 (
  echo Python 3.12 or newer not found. Install it from python.org ^(tick "Add to PATH"^), then run this again.
  goto :fail
)

rem 2. Virtual environment and packages.
if not exist .venv\Scripts\python.exe python -m venv .venv || goto :fail
.venv\Scripts\python.exe -m pip install --upgrade pip -q || goto :fail
.venv\Scripts\python.exe -m pip install -r requirements.txt -q || goto :fail

rem 3. Settings.
if exist .env (
  echo Setup done. backend\.env already exists ^(left as is^).
) else (
  copy .env.example .env >nul
  echo Setup done. Now fill in backend\.env ^(see backend\README.md^), then run backend\run.bat
)
pause
exit /b 0

:fail
pause
exit /b 1
