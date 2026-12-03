# Niyya mobile

Flutter Android app for Niyya. It talks to the Django API end to end: login, dashboard, quick add, activity, goals, affordability checks, Gemini report history, FCM push, settings, and an offline cache/outbox.

## Toolchain locations (all on the Desktop)

- Flutter SDK: `C:\Users\medol\OneDrive\Desktop\flutter-sdk` (Flutter 3.50.1 / Dart 3.14)
- JDK 17: `C:\Users\medol\OneDrive\Desktop\jdk-17`
- Android SDK: `C:\Users\medol\AppData\Local\Android\Sdk` (existing installation; platform 36 + build-tools 36 installed)
- Flutter is configured to use the Desktop JDK.

From the repo root:

```powershell
. .\scripts\dev-env.ps1
cd mobile
flutter doctor
flutter run
```

Build a debug APK:

```powershell
flutter build apk --debug
```

Output: `mobile\build\app\outputs\flutter-apk\app-debug.apk`

## Connecting to the backend

Start the API first:

```powershell
cd ..\backend
.\.venv\Scripts\Activate.ps1
python manage.py runserver 0.0.0.0:8000
```

In the app sign-in screen:

- Android emulator: `http://10.0.2.2:8000`
- Physical phone on the same network: `http://<your-PC-LAN-IP>:8000`
- VPS: `https://api.yourdomain.com`

Demo seeded account: `demo` / `niyya-demo-123`.

Local HTTP is enabled for debug builds only via `android/app/src/debug/AndroidManifest.xml`. Release builds enforce HTTPS, so the API must run behind TLS before shipping a release APK.

## What works

- Secure token storage + automatic access-token refresh
- Starter-plan onboarding for an empty user
- Live dashboard with safe-to-spend, daily safe, envelopes, goals, upcoming bills, warnings
- Quick add expense/income with real categories, accounts, and envelopes
- Activity search, filters, date grouping, pending badges
- Goals: create, deposit/withdraw, savings pace, affordability verdict with cooling-off
- Insights tab: AI report history, on-demand daily/weekly generation, metric cards
- FCM: token registration, refresh handling, foreground SnackBar notices, background notifications
- Offline cache + idempotent outbox: quick adds are queued and sync on refresh/relaunch
- Settings: server, plan summary, AI privacy status, refresh, sign out

## Structure

```text
lib/
  app.dart                  session gate + MaterialApp
  core/api/                 Dio client, JWT refresh, API errors
  core/models/              API DTOs, dashboard and report models
  core/push/                Firebase init, token, foreground/background handlers
  core/state/               AppController + inherited scope
  core/storage/             secure session, cache, outbox stores
  core/theme/               colours + light/dark Material 3 themes
  features/auth/            splash, login, connection error
  features/setup/           starter-plan onboarding
  features/home/            live dashboard
  features/activity/        live ledger
  features/goals/           live goals, advisor, affordability sheets
  features/reports/         AI report history and generation
  features/quick_add/       real transaction entry
  features/settings/        live settings + sign out
  features/shell/           navigation, offline banner, FAB
```

## Firebase

The Android app expects `mobile\android\app\google-services.json`. The server sends pushes with the Firebase service-account JSON configured in `backend/.env` as `FIREBASE_CREDENTIALS_PATH`.

If Firebase is not configured, the app still runs; only push registration and delivery are disabled.

## Verify

```powershell
flutter analyze
flutter test
```

Current Flutter coverage: money formatting/parsing, dashboard model contract, and the login gate widget test. FCM and Gemini were also smoke-tested on an Android emulator against the live backend.
