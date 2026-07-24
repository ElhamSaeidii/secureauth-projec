# Fixes Applied

1. Fixed Flutter API URL problem.
   - Changed frontend API base URL from Docker-only/backend URL usage to a relative URL.
   - Browser calls now go to `/api/...`, so Nginx can proxy requests to Django correctly.

2. Updated `.env` and `.env.example`.
   - `BACKEND_URL=` is intentionally empty for Docker/Nginx deployment.
   - This prevents browser errors like `Failed to fetch, uri=http://backend:8000/...`.

3. Updated active Nginx template for HTTPS.
   - Port 80 redirects to 443.
   - Port 443 proxies `/api/` and `/admin/` to Django backend.
   - Frontend is served through Nginx.

4. Added local self-signed SSL certificate for `localhost`.
   - Browser may show a certificate warning; click Advanced → Proceed.
   - For real deployment, replace this with Let’s Encrypt/domain certificates.

5. Cleaned generated files.
   - Removed Python cache files, Dart build cache, and IDE cache folders.
