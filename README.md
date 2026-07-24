# Secure Auth Full Stack Project

A professional full-stack authentication project using Flutter Web, Django REST Framework, JWT, MariaDB, Docker Compose, Nginx, HTTPS, and Debian/Linux containers.

## Included Features

- Sign up with name, email, password, and confirm password
- Email verification with expiring token
- Resend verification email
- Sign in with verified account only
- JWT access and refresh tokens
- Refresh-token endpoint: `/api/auth/token/refresh/`
- Logout with refresh-token blacklist
- Forgot password email flow
- Reset password with expiring one-time token
- Change password after login
- Password strength meter in Flutter
- Show/hide password
- Strong password validation
- Login attempt protection
- MariaDB database container
- Nginx reverse proxy
- SSL-ready production configuration
- Docker health checks
- Backend automated tests

## Project Structure

```text
secure-auth-fullstack/
├── backend/          Django REST API
├── frontend/         Flutter Web app
├── nginx/            Nginx reverse proxy and SSL config
├── docker-compose.yml
├── .env.example
└── README.md
```

## Quick Start

1. Copy the environment file:

```bash
cp .env.example .env
```

2. Edit `.env` and set your passwords, domain, and email SMTP settings.

3. For local HTTP testing, use the example config:

```bash
cp nginx/conf.d/dev-self-signed.conf.example nginx/templates/default.conf.template
```

4. Start the project:

```bash
docker compose up --build
```

5. Run backend tests:

```bash
docker compose exec backend python manage.py test
```

## Production Email Setup

Use SMTP in `.env`:

```env
EMAIL_BACKEND=django.core.mail.backends.smtp.EmailBackend
EMAIL_HOST=smtp.gmail.com
EMAIL_PORT=587
EMAIL_USE_TLS=True
EMAIL_HOST_USER=your-email@gmail.com
EMAIL_HOST_PASSWORD=your-google-app-password
DEFAULT_FROM_EMAIL=no-reply@yourdomain.com
```

For Gmail, use a Google App Password, not your normal Gmail password.

## Production SSL Setup

Nginx reads `nginx/templates/default.conf.template`; the official Nginx container substitutes `${DOMAIN_NAME}` at startup.


1. Point your domain DNS A record to your server IP.
2. Set in `.env`:

```env
DOMAIN_NAME=yourdomain.com
LETSENCRYPT_EMAIL=admin@yourdomain.com
FRONTEND_URL=https://yourdomain.com
BACKEND_URL=https://yourdomain.com
```

3. Temporarily use an HTTP-only Nginx config for Certbot challenge if needed, then run:

```bash
docker compose --profile ssl run --rm certbot
```

4. Start Nginx with HTTPS:

```bash
docker compose up --build -d
```


## Email Verification Flow

1. User signs up from Flutter with `name`, `email`, `password`, and `confirm_password`.
2. Django creates the account with `is_email_verified=False` and stores the password using Django's built-in password hashing, not plain text.
3. Django generates a one-time UUID verification token that expires after 24 hours.
4. The user receives a secure email link like:

```text
https://yourdomain.com/#/verify-email?token=<uuid-token>
```

5. The Flutter verification page reads the token from the URL and calls the Django REST API:

```text
POST /api/auth/verify-email/
```

6. Django marks the email as verified and the user can then sign in.

Unverified users are blocked from signing in until this process is completed.

## API Endpoints

| Method | Endpoint | Description |
|---|---|---|
| POST | `/api/auth/signup/` | Register new user |
| GET | `/api/auth/verify-email/?token=...` | Verify email |
| POST | `/api/auth/resend-verification/` | Resend verification email |
| POST | `/api/auth/login/` | Login and receive JWT tokens |
| POST | `/api/auth/token/refresh/` | Refresh access token |
| POST | `/api/auth/logout/` | Blacklist refresh token |
| POST | `/api/auth/forgot-password/` | Request password reset email |
| POST | `/api/auth/reset-password/` | Reset forgotten password |
| POST | `/api/auth/change-password/` | Change password after login |
| GET | `/api/user/profile/` | Get current user profile |
| GET | `/api/health/` | Health check |

## Database

MariaDB runs in Docker. Django migrations create the user and token tables automatically.

Useful commands:

```bash
docker compose exec backend python manage.py makemigrations
docker compose exec backend python manage.py migrate
docker compose exec db mariadb-dump -u root -p auth_db > backup.sql
```

## Final Production Checklist

- Replace all `.env` placeholder values
- Use strong database and Django secret passwords
- Set a real domain in `DOMAIN_NAME`
- Configure SMTP email
- Generate/install Let’s Encrypt SSL certificates
- Run `python manage.py test`
- Confirm all Docker services are healthy
- Test signup, email verification, login, forgot password, reset password, change password, and logout
