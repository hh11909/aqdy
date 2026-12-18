# Onboarding: first run on a machine

Run this **before your first task** on a new machine, and again whenever a check below fails.
If you use an AI agent, it runs these steps with you (AGENTS.md section 0.1). Most devs are on
Windows: commands below are for Windows (Command Prompt or PowerShell; `.sh` scripts run in Git Bash).

Rules for the agent while doing this:

- Check first, then fix only what is missing. Tell the dev what you found as a short checklist.
- The dev creates accounts and keys themselves (Supabase, Google AI Studio). You only explain the steps.
- Never print, log, commit or paste keys, passwords or config file contents. Never commit
  `google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`, `.env` files or
  service-account JSON files: they are shared privately and git-ignored.
- If a step cannot be finished (missing account, waiting for the Firebase admin), say so, finish the
  other steps, and list what is still open at the end.

## 1. Tools

| Check | Expected | If missing |
|---|---|---|
| `git --version` | Git for Windows (includes Git Bash) | install Git for Windows |
| `flutter --version` | Flutter stable | install Flutter stable, add it to `PATH` |
| `flutter doctor` | no errors for Android toolchain | install Android Studio + Android SDK; run `flutter doctor --android-licenses` |
| `python --version` | Python 3.12 or newer | install Python from python.org, tick "Add to PATH" |

iOS builds need a Mac and are not part of this setup.

## 2. Flutter app

From the repo root, on an up-to-date `develop`:

1. `git checkout develop` then `git pull`.
2. `flutter pub get`. If this changes `pubspec.lock`, do not commit it; tell the team.
3. `bash tool/gen_l10n.sh` (in Git Bash).
4. `flutter analyze` must be clean, and `flutter test` must pass.

## 3. Firebase (Android)

The team uses one shared Firebase project. Its admin is **Mazen**: he adds fingerprints and shares
the config file. Contact him through the team chat.

1. **Config file.** Get `google-services.json` from Mazen privately and put it at
   `android/app/google-services.json`. Check it is ignored: `git check-ignore android/app/google-services.json`
   must print the path. Without this file the Android build fails.
2. **Debug key.** Check that `%USERPROFILE%\.android\debug.keystore` exists. If not, build the app
   once (`flutter build apk --debug`): that creates it.
3. **Fingerprints.** Read the SHA-1 and SHA-256 of the debug key:

   ```
   keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android
   ```

   If `keytool` is not found, use Android Studio's copy:
   `"C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe"`, or run `gradlew signingReport`
   inside `android/`.

   Show the dev the two lines starting with `SHA1:` and `SHA256:` and ask them to send both to Mazen.
   Fingerprints are not secret, but do not commit them.
4. **Wait for the admin.** Google sign-in on Android works only after Mazen adds the fingerprints and
   sends an updated `google-services.json`. Replace the file in `android/app/` with the new one.
   Other work can continue meanwhile.

## 4. Backend (Flask) and database

Skip this section if `backend/requirements.txt` does not exist yet (the Flask app is not set up), and say so.
There is no shared server: each dev who needs real data runs the backend on their own PC, and all of these
backends use one shared database. A Flutter dev who runs no backend builds without `BASE_URL` and gets fake
data (section 5).

1. **Install.** Run `backend\setup.bat` (Windows; double-click works) or `sh backend/setup.sh` (macOS,
   Linux, Git Bash). It creates `backend/.venv`, installs the packages and copies `backend/.env.example`
   to `backend/.env`, which is git-ignored. Run it again after `backend/requirements.txt` changes.
2. **Database (shared).** Get the shared `aqdy-shared` Supabase URL from Mazen privately and put it in
   `backend/.env` as `DATABASE_URL`. Never paste it in chat, issues or files. Do not run `alembic` on it
   from your own branch: the rules are in `backend/README.md` ("Database (shared)").
3. **Gemini key (personal).** Each dev creates their own API key in Google AI Studio with their own
   Google account and puts it in `backend/.env` as `GEMINI_API_KEY`. Test with made-up contracts only,
   never real ones.
4. **Firebase.** Put the team's Firebase project id in `backend/.env` as `FIREBASE_PROJECT_ID`. Only devs
   working on push notifications also need the service-account JSON file: get it from Mazen privately;
   never commit it.
5. **Run.** `backend\run.bat` or `sh backend/run.sh`, then open `http://localhost:5000/health`. Leave it
   running while you use the app. Reminder pushes need the reminders scheduler running too (see
   `backend/README.md` once R4 is merged).

## 5. Pointing the app at the backend

The app reads the backend URL at build time from `--dart-define=BASE_URL=...`. Never write a URL into
`lib/core/config/app_config.dart`. Without `BASE_URL` the app runs with fake data and no backend.

**Local testing (debug).** No IP needed:

- Real phone over USB: forward the port, then run against localhost.

  ```
  adb reverse tcp:5000 tcp:5000
  flutter run --dart-define=BASE_URL=http://127.0.0.1:5000
  ```

  Run `adb reverse` again after you reconnect the phone.
- Android emulator: `flutter run --dart-define=BASE_URL=http://10.0.2.2:5000`.

**Release build (backend on a PC over Tailscale).** A release build defaults to `ENV=prod`, which
rejects any `BASE_URL` that is not HTTPS. Tailscale gives the PC a fixed HTTPS name:

1. On the PC that runs Flask: install Tailscale, and turn on MagicDNS and HTTPS certificates in the
   tailnet admin console.
2. Start Flask, then run `tailscale serve --bg 5000`. It prints the URL,
   `https://<pc-name>.<tailnet>.ts.net`.
3. Build with that URL:

   ```
   flutter build apk --release --dart-define=BASE_URL=https://<pc-name>.<tailnet>.ts.net
   ```

Every phone that runs this build needs the Tailscale app and must be in the tailnet (or have the PC
shared with it). The PC must be on with Flask running while the app is used. If the APK is signed with a
release keystore, its SHA-1 and SHA-256 must be added in Firebase (section 3), or Google sign-in fails.

## 6. Done

Give the dev a short summary: each section OK or what is still open (for example "waiting for Mazen
to add fingerprints"). Then start the task (AGENTS.md section 5).
