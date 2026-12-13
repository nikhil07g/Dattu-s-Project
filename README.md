# DELOS monorepo

```text
apps/
  web/       Next.js website and Supabase auth (deploy this folder on Vercel)
  api/       Express API service (deploy this folder on Render)
supabase/
  migrations/ PostgreSQL schema and RLS policies
render.yaml  Render Blueprint for the API
vercel.json  Vercel framework hint
```

## Deploy from Git

Push the entire repository to GitHub. Keep both apps and `supabase/` in the same repository.

### Vercel website

1. Import the GitHub repository into Vercel.
2. Set **Root Directory** to `apps/web`.
3. Use the Next.js framework preset and the `npm run build` build command.
4. Add `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` as Vercel environment variables.
5. Deploy. Add the deployed domain plus `/auth/callback` to Supabase’s allowed redirect URLs.

### Render API

1. In Render, create a Blueprint instance from the same GitHub repository, or create a Web Service with **Root Directory** `apps/api`.
2. The included `render.yaml` sets the Node runtime, `npm install --workspaces=false`, `npm start`, and `/health` health check.
3. Set `ALLOWED_ORIGINS` to the Vercel origin (for example `https://your-site.vercel.app`, no trailing slash). Render supplies `PORT`.

The Render API currently provides health and version endpoints as a deployment-ready service shell. The Next.js app does not yet call it; its sample marketplace remains a preview, and task/payment workflows still need implementation. The web app can currently deploy independently to Vercel with Supabase. Do not put a Supabase service-role key in Vercel `NEXT_PUBLIC_*` variables or commit secrets.

## Run locally

From the repository root:

```powershell
npm install
npm run dev       # Next.js at http://localhost:3000
npm run dev:api   # API at http://localhost:4000 (separate terminal)
```

To enable Supabase auth, copy `apps/web/.env.example` to `apps/web/.env.local`, fill in the project URL and anon key, then restart the web server. Apply `supabase/migrations/202612130001_initial_schema.sql` to your Supabase project.

## Checks

```powershell
npm run lint
npm run build
```
