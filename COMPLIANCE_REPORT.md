# Secure Auth Requirement Compliance Report

## Requirement Coverage

| Requirement | Status | Evidence |
|---|---:|---|
| Flutter front end, web or mobile | ✅ Met | `frontend/` contains Flutter Web app with sign-up, sign-in, email verification, password reset and profile screens. |
| Django backend in Python | ✅ Met | `backend/` contains Django 5 + Django REST Framework API. |
| MySQL/MariaDB database | ✅ Met | `docker-compose.yml` uses `mariadb:11`; Django uses `django.db.backends.mysql`. |
| Debian Linux | ✅ Met | Backend uses `python:3.12-slim-bookworm`; Nginx uses `nginx:1.27-bookworm`. |
| Docker deployment | ✅ Met | `docker-compose.yml` defines `db`, `backend`, `frontend`, `nginx`, and optional `certbot`. |
| Nginx web container | ✅ Met | Nginx reverse proxy routes frontend, REST API, Django admin, static files, and SSL. |
| REST API communication | ✅ Met | Frontend calls `/api/auth/...` and `/api/user/profile/` via HTTP JSON REST calls. |
| SSL communication | ✅ Met with production setup | Nginx listens on 443 with TLS and redirects HTTP to HTTPS. Certbot profile is included. |
| Password stored securely | ✅ Met | Django `set_password()` stores one-way password hashes in the database, which is stronger than reversible encryption for passwords. |
| Sign-up with email, name, password | ✅ Met | `/api/auth/signup/` accepts name, email, password, confirm password. |
| Email verification process | ✅ Met | Verification token model and `/api/auth/verify-email/` endpoint are present. |
| Sign-in with signed-up account | ✅ Met | `/api/auth/login/` signs in verified users and returns JWT access/refresh tokens. |

## Processing Changes Applied

1. Fixed Nginx production environment substitution:
   - Added `nginx/templates/default.conf.template`.
   - Updated Docker Compose to mount Nginx templates instead of raw `conf.d` files.
   - Passed `DOMAIN_NAME` into the Nginx container.

2. Added missing CORS example variable:
   - Added `CORS_ALLOWED_ORIGINS=https://localhost,https://yourdomain.com` to `.env.example`.

3. Updated README local Nginx instruction to match the new template path.

## Important Notes

- Django passwords are not stored as reversible encrypted text. They are stored as salted password hashes using Django's password framework. This is the correct industry practice for password storage.
- SSL is terminated at Nginx. Internal Docker communication from Nginx to backend/frontend uses private Docker networking, while browser-to-server traffic is HTTPS.
- To run production SSL, set a real `DOMAIN_NAME`, point DNS to the Debian server, configure SMTP, then run the included Certbot command.

## Main Commands

```bash
cp .env.example .env
# edit .env values

docker compose up --build

docker compose exec backend python manage.py test
```


## Email Verification Implementation

- Sign-up creates users as unverified (`is_email_verified=False`).
- Backend creates a one-time `EmailVerificationToken` with 24-hour expiration.
- Verification email points to the Flutter web route `/#/verify-email?token=<uuid>`.
- Flutter reads the token and confirms it through the Django REST API.
- Login endpoint blocks unverified accounts with HTTP 403.
- A resend verification endpoint is available for users who did not receive the first email.
