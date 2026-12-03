# Niyya (نيّة)

_Money with intention._

Niyya is a self-hosted personal money engine: a Django REST backend today, a Flutter Android app next. It is built around one question:

> **How much can I safely spend, and what does it cost my goals if I do?**

The engine is fully configurable. Income, commitments, envelopes, savings targets, windfall rules, and advice tone are data, never hardcoded.

Everything requested lives on the Desktop: the project and backend virtualenv under `C:\Users\medol\OneDrive\Desktop\Niyya`, and the Flutter SDK + JDK 17 beside it (`Desktop\flutter-sdk`, `Desktop\jdk-17`). The existing Android SDK remains at its original AppData location; platform 36 and build-tools 36 were added to it.

## Current status

**Backend M1–M4 and Flutter M3–M4 are complete. The Android app talks to the real API, receives push, and reads Gemini reports.**

Backend:

- JWT authentication, user settings, configurable policy
- Accounts (cash, bank, mobile wallet), categories, expenses/income
- Transfers that never count as spending
- Recurring income sources (guaranteed vs expected)
- Commitments with mark-paid / next-due handling
- Weekly or monthly spending envelopes
- Configurable financial day cutoff (late-night spending belongs to the previous day)
- Dashboard with liquid balance, safe-to-spend, daily safe-to-spend, envelope pace, savings recommendation, upcoming commitments, warnings
- Windfall split preview and automatic snapshot on gift/windfall income
- **Savings goals and contributions**: deposits/withdrawals, progress, deadlines, protected-savings guard
- **Savings advisor**: required monthly contributions, feasibility, comfortable/balanced/ambitious options
- **Affordability check**: yes / yes-with-tradeoff / wait / no, fun-envelope coverage, goal delay, cooling-off, save-per-week alternative
- **Wishlist**: estimated cost, desired date, check verdict, convert to goal
- **Cash reconciliation**: counted vs expected cash creates a non-spending balance adjustment
- **Gemini reports**: deterministic daily/weekly facts, pre-formatted amounts, AI narrative only, template fallback
- **FCM push**: device token registration, daily/weekly report dispatch, invalid-token cleanup, scheduled via Celery beat
- OpenAPI schema + Swagger UI (valid, 0 schema errors; cosmetic enum-naming warnings)
- Django admin
- 34 backend tests passing, ruff clean

Mobile (M3 + M4):

- Flutter 3.50.1 Android app at `mobile/`, custom Material 3 design system
- Self-hosted login with secure token storage and automatic JWT refresh
- Starter-plan onboarding for an empty account (cash, income, fun envelope, emergency goal, savings rate)
- Real dashboard: safe-to-spend, daily safe-to-spend, envelopes, goals, next bills, recent transactions
- Real quick-add expense/income with category, account, and envelope selection
- Real activity ledger with search, filters, grouping, and pending badges
- Real goals: create, deposit/withdraw, savings advisor, and affordability verdicts
- Insights tab: AI report history, generate-on-demand, and report metrics
- Firebase Cloud Messaging: permission request, device-token registration, token refresh, foreground notices, background notifications
- Settings with server, plan summary, AI privacy flags, refresh, and sign out
- Offline cache with stale-data banner and an idempotent outbox for quick-add while offline
- `flutter analyze` clean, 5 Flutter tests passing, debug APK built and smoke-tested on an Android emulator
- Debug APK: `mobile\build\app\outputs\flutter-apk\app-debug.apk`

Not built yet: SMS/receipt/NL capture, physical vault accounts, deployment hardening (VPS is deployed by the owner).

## Quick start (Windows PowerShell)

```powershell
cd C:\Users\medol\OneDrive\Desktop\Niyya\backend
.\.venv\Scripts\Activate.ps1
python manage.py migrate
python manage.py seed_demo
python manage.py runserver
```

Then open:

- API docs: http://127.0.0.1:8000/api/docs/
- Admin: http://127.0.0.1:8000/admin/ (create a login with `python manage.py createsuperuser`)
- Health: http://127.0.0.1:8000/api/v1/health/

Demo credentials (seeded, local only):

```text
username: demo
password: niyya-demo-123
```

> Change the demo password before exposing the backend anywhere. The development server is not for public use.

For push and AI reports, `backend/.env` also needs `GEMINI_API_KEY`, `GEMINI_MODEL`, and `FIREBASE_CREDENTIALS_PATH`. The Firebase service-account JSON and Gemini key are server-side secrets; see [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).

### JWT + dashboard example

```powershell
$token = (Invoke-RestMethod -Method Post `
  -Uri http://127.0.0.1:8000/api/v1/auth/token/ `
  -ContentType application/json `
  -Body '{"username":"demo","password":"niyya-demo-123"}').access

Invoke-RestMethod -Uri "http://127.0.0.1:8000/api/v1/dashboard/?month=2026-12" `
  -Headers @{ Authorization = "Bearer $token" }
```

## Backend layout

```text
backend/
  config/settings/        base, dev, test, prod
  apps/accounts/          user settings (currency, timezone, cutoff, AI privacy)
  apps/finance/           accounts, categories, transactions, transfers,
                          income sources, commitments, envelopes, policy
  apps/finance/services/  period math + money engine + dashboard
  apps/insights/          daily/weekly reports + scheduled dispatch
  apps/integrations/      Gemini narrator, FCM push, device tokens
  tests/                  pytest + factory_boy
```

### API surface (v1)

| Resource | Endpoint |
|---|---|
| Auth | `/api/v1/auth/token/`, `/api/v1/auth/token/refresh/` |
| Me | `/api/v1/me/` |
| Settings | `/api/v1/settings/` |
| Policy | `/api/v1/policy/` |
| Dashboard | `/api/v1/dashboard/?month=YYYY-MM&as_of=ISO` |
| Windfall preview | `/api/v1/income/windfall-preview/` |
| Accounts | `/api/v1/accounts/` |
| Categories | `/api/v1/categories/` |
| Transactions | `/api/v1/transactions/` |
| Transfers | `/api/v1/transfers/` |
| Income sources | `/api/v1/income-sources/` |
| Commitments | `/api/v1/commitments/` (+ `POST {id}/mark-paid/`) |
| Envelopes | `/api/v1/envelopes/` |
| Goals | `/api/v1/goals/` (+ `POST {id}/contribute/`) |
| Goal contributions | `/api/v1/goal-contributions/` |
| Savings recommendation | `/api/v1/plan/recommendation/` |
| Affordability | `/api/v1/affordability/check/` |
| Wishlist | `/api/v1/wishlist/` (+ `check/`, `convert-to-goal/`) |
| Cash counts | `/api/v1/cash-counts/` |
| Balance adjustments | `/api/v1/balance-adjustments/` |
| Devices | `/api/v1/devices/` |
| AI reports | `/api/v1/reports/`, `/api/v1/reports/generate/` |
| Schema / docs | `/api/schema/`, `/api/docs/` |

Money is always an integer in minor units (`amount_minor`, e.g. 1250 = EGP 12.50). No floats.

## Money engine

See [docs/MONEY-ENGINE.md](docs/MONEY-ENGINE.md) for formulas, the financial-day cutoff, safe-to-spend semantics, commitment handling, and windfall rules.

Short version:

```text
baseline income = guaranteed recurring income (+ expected if policy allows)
spendable cash  = liquid cash - protected goal savings
plan remaining  = baseline income - commitments due - savings allocation - spent
cash remaining  = spendable cash - buffer target - commitments due
safe to spend   = max(min(plan remaining, cash remaining), 0)
daily safe      = safe to spend / remaining financial days
```

Envelopes add guardrails: each weekly/monthly envelope reports planned, spent, remaining, and daily pace. Goal contributions protect cash virtually until the goal is archived.

## Development commands

```powershell
cd C:\Users\medol\OneDrive\Desktop\Niyya\backend
.\.venv\Scripts\Activate.ps1

python manage.py check
python manage.py makemigrations
python manage.py migrate
python manage.py seed_demo --reset
pytest
ruff check .
python manage.py spectacular --validate --file schema.yml
```

## Mobile app

From the repo root:

```powershell
. .\scripts\dev-env.ps1
cd mobile
flutter doctor
flutter run
```

Build and verify the APK:

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

See [mobile/README.md](mobile/README.md) for toolchain locations and runtime details. The app defaults to `http://10.0.2.2:8000` on the Android emulator; use your LAN IP or HTTPS API domain on a physical phone. For local HTTP development, cleartext traffic is enabled; production must stay HTTPS.

Optional Postgres + Redis for development:

```powershell
docker compose -f ..\infra\docker-compose.dev.yml up -d
```

Then set in `backend/.env`:

```text
DATABASE_URL=postgres://niyya:niyya@127.0.0.1:5432/niyya
```

## Deployment

The production Docker Compose stack, Caddy TLS config, VPS checklist, report/push verification steps, and backup notes are in [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md). The owner deploys the VPS; the Firebase service-account JSON is mounted read-only at `/app/secrets/firebase-service-account.json`.

## Roadmap

1. **M5** — natural-language entry, SMS inbox, receipt OCR
2. **M6** — recurring automation, alerts, charts, app lock, export, hardening, physical vault accounts
3. **Deployment** — owner-managed VPS/DNS after M4 credentials are in place

## OneDrive note

The virtualenv and SQLite database live inside OneDrive on purpose. OneDrive may briefly lock files while syncing, especially during `pip install` or when the database file is open. If a command fails with a file lock, pause OneDrive sync for that moment and retry.
