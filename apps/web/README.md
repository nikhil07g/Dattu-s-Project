# DELOS

DELOS is a startup community and freelance marketplace for builders in India. This repository currently contains the public website, Supabase email/password authentication, a signed-in dashboard shell, and an initial PostgreSQL schema with RLS policies.

## Run locally

Requirements: Node.js 20.9 or newer and npm.

```bash
npm install
cp .env.example .env.local
npm run dev
```

The public landing page and sample task marketplace work without credentials. To enable signup/login and protected dashboard data, create a Supabase project and set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` in `.env.local`. Apply `supabase/migrations/202612130001_initial_schema.sql` using the Supabase CLI or SQL migration workflow. Configure Supabase email confirmation redirect URLs to include `http://localhost:3000/auth/callback` and your production callback URL.

The schema creates profiles automatically on auth signup. The admin flag defaults to false and is protected by a database trigger; bootstrap the first administrator through a trusted SQL/admin process. Do not expose a service role key to the browser.

## Current scope

- Public landing page with opportunity cards, categories, how-it-works, community introduction, and responsive navigation.
- Marketplace preview using clearly labeled sample tasks.
- Supabase email/password signup, login, confirmation callback, password reset email, and logout.
- Auth-gated dashboard shell with onboarding prompts.
- Initial Phase 1 marketplace, profile, messaging, payment, payout, dispute, settings, audit, and Phase 2 community tables with RLS.
- Database constraints include one accepted application per task, guarded task status changes, admin privilege protection, and private phone storage.

The migration is a foundation, not a claim that all product workflows are finished. Task creation/applications, payment and payout processing, admin operations, messaging UI, reviews, file storage policies, and community UI still need service/API implementation. No payment provider is integrated, and there is no claim of payment verification. For production, implement server-only RPC/API workflows and configure private Supabase Storage buckets and policies before accepting payment evidence or deliveries.

## Commands

```bash
npm run dev       # local development
npm run lint      # ESLint
npm run build     # production build
```
