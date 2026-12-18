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

Skip this section if `backend/requirements.txt` does not exist yet (the Flask app is not set up), and say so. Flutter-only devs may also skip it and
point the app at the shared test backend (ask the team for its URL).

1. **Python environment** (inside `backend/`):

   ```
   python -m venv .venv
   .venv\Scripts\activate
   pip install -r requirements.txt
   ```

2. **Local settings.** Copy `backend/.env.example` to `backend/.env` and fill it in. `backend/.env`
   is git-ignored.
3. **Database (personal).** Each dev uses their own free Supabase project:
   1. Sign up at supabase.com and create one free project.
   2. In the project, open **Connect** and copy the **pooler** connection string (the direct one is
      IPv6-only on the free plan).
   3. Put it in `backend/.env` as the database URL.
4. **Gemini key (personal).** Each dev creates their own API key in Google AI Studio with their own
   Google account and puts it in `backend/.env`. Test with made-up contracts only, never real ones.
5. **Firebase service account.** Only devs working on push notifications need it. Get the JSON file
   from Mazen privately; never commit it.
6. **Run.** Follow `backend/README.md` to create the tables and start Flask. To reach it from a real
   phone, start it with `--host 0.0.0.0` and allow it in Windows Firewall. The Android emulator
   reaches the PC at `10.0.2.2`.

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
