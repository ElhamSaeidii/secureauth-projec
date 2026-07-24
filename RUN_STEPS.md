# How to Run

Open PowerShell in this folder:

```powershell
cd C:\Users\Dell\Downloads\secure-auth-email-fixed\secure-auth-fullstack
```

Stop old containers and remove old project images:

```powershell
docker compose down
docker rmi secure-auth-fullstack-backend:latest secure-auth-fullstack-frontend:latest
```

Build and start:

```powershell
docker compose up --build
```

Open the app:

```text
https://localhost
```

If the browser shows a certificate warning, choose Advanced → Proceed.

Test sign-up. The frontend should call:

```text
https://localhost/api/auth/signup/
```

It should NOT call:

```text
http://backend:8000/api/auth/signup/
```
