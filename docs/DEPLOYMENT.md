# VPS deployment (M4)

The Compose stack is ready but should not be exposed until the app is usable and the security checklist is done.

## 1. DNS

Create an A/AAAA record for the API hostname, for example:

```text
api.niyya.example.com -> your VPS IPv4
```

Caddy will obtain and renew TLS automatically once ports 80/443 are reachable.

## 2. VPS baseline

Ubuntu 24.04 LTS, Docker Engine + Compose plugin, SSH key login only.

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y ufw fail2ban unattended-upgrades
sudo ufw allow OpenSSH
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable
```

Do not expose PostgreSQL or Redis. The Compose file keeps them internal.

## 3. Configure secrets

On the VPS, copy the project and create:

`backend/.env`:

```text
DJANGO_SETTINGS_MODULE=config.settings.prod
SECRET_KEY=<64+ random characters>
DEBUG=False
ALLOWED_HOSTS=api.niyya.example.com
CORS_ALLOWED_ORIGINS=
DATABASE_URL=postgres://niyya:<password>@db:5432/niyya
REDIS_URL=redis://redis:6379/0
GEMINI_API_KEY=<your-ai-studio-key>
GEMINI_MODEL=gemini-3.5-flash-lite
FIREBASE_CREDENTIALS_PATH=/app/secrets/firebase-service-account.json
```

Put the Firebase service-account JSON on the VPS at `secrets/firebase-service-account.json` beside `infra/`:

```bash
mkdir -p secrets
# copy the downloaded service-account JSON there, then:
chmod 600 secrets/firebase-service-account.json
```

The Compose stack mounts `../secrets` read-only into the API, worker, and beat containers at `/app/secrets`. Do not commit this directory; it is gitignored.

`infra/.env`:

```text
DOMAIN=api.niyya.example.com
POSTGRES_PASSWORD=<same long random password>
POSTGRES_DB=niyya
POSTGRES_USER=niyya
CORS_ALLOWED_ORIGINS=
```

Generate the Django secret:

```bash
python3 -c "import secrets; print(secrets.token_urlsafe(64))"
```

`chmod 600 backend/.env infra/.env`.

## 4. Start

From `infra/`:

```bash
docker compose up -d --build
docker compose ps
docker compose logs -f api
```

Create the first user only after the stack is healthy:

```bash
docker compose exec api python manage.py createsuperuser
```

The API is reachable at `https://api.niyya.example.com/api/docs/` once Caddy has issued the certificate.

> The Django admin is at `/admin/`. For a personal deployment, consider changing the admin path or restricting it at Caddy/firewall level before opening registration to anyone.

## 5. Backups

Minimum viable backup:

```bash
# Postgres
docker compose exec -T db pg_dump -U niyya niyya | gzip > /backups/niyya-$(date +%F).sql.gz

# Receipt media (M5+)
docker run --rm -v niyya_media_data:/data -v /backups:/backup alpine tar czf /backup/media-$(date +%F).tar.gz -C /data .
```

Store encrypted copies off the VPS (restic to Backblaze B2, or rclone to a second provider). Restore-test monthly, not yearly.

## 6. Scheduled reports and push

The Compose stack runs three processes needed for reports:

- `api` — serves the app and report history
- `worker` — generates Gemini narratives and sends FCM pushes
- `beat` — dispatches due reports every 15 minutes

After deployment, confirm the log shows the beat schedule and that Celery can reach Redis:

```bash
docker compose logs -f beat
docker compose logs -f worker
```

Generate a report and push manually from inside the API container to verify credentials:

```bash
docker compose exec api python manage.py generate_report --username demo --push --force
```

If that works, the scheduled job will do the same at the user's configured report time.

## 7. Security checklist before daily use

- `DEBUG=False`, strong `SECRET_KEY`
- HTTPS only, HSTS active via Caddy + Django
- UFW: only 22/80/443
- SSH keys, password auth disabled, fail2ban active
- Postgres/Redis not published
- Demo user deleted or password rotated
- Daily backup + restore test
- Sentry/health monitoring configured
- Gemini/Firebase credentials server-side only; service-account JSON mounted read-only and never committed
- SMS/receipt raw data to Gemini only when the per-feature opt-in is enabled
- Rotate any credential that was shared in chat or copied through an untrusted channel

## 8. CI/CD later

The planned GitHub Actions flow builds/tests backend, builds the Flutter APK, pushes an image to GHCR, and deploys over SSH. Until then, deploy manually with `git pull` + `docker compose up -d --build`.
