# Truvexa

Company-isolated business management SaaS built with Next.js, JavaScript, and Supabase.

## Requirements

- Node.js 20.9+ (or a newer supported LTS)
- npm
- A Supabase project

## Install and configure

```bash
npm install
cp .env.example .env.local
```

Set the Supabase project URL and publishable/anon key in `.env.local`. Never use a service-role key in the browser or a `NEXT_PUBLIC_` variable.

## Database migrations

The pinned Supabase CLI and append-only files in `supabase/migrations/` are the source of database changes. Never edit or delete an applied migration.

Create and validate a migration locally:

```bash
npm run supabase:migration:new -- short_snake_case_description
npx supabase config validate
npx supabase migration list
```

Plan the database change before creating its file. Inspect existing migrations, schema objects, and migration status first. If an existing pending migration already covers the planned change, do not create a duplicate. Otherwise, group small, closely related changes into one feature-specific migration, including their columns, constraints, indexes, policies, grants, triggers, and RPCs. Separate large or complex changes when that improves review or maintainability, and keep independent features or domains in separate migrations. Do not split a cohesive change merely by SQL object type. Use domain-specific names rather than phase names. Application-only changes do not need a database migration.

Migration files are ordered history. Once generated, keep them append-only: do not edit, rename, delete, or reuse an existing file. Make corrections in a new forward migration. Validate local and shared migration state before applying; local status alone does not establish the state of shared databases. Applied migrations are immutable, and any unknown or mismatched history must be reconciled before proceeding.

For a connected project, inspect migration history and preview pending changes before applying:

```bash
npx supabase migration list --remote="$SUPABASE_DB_URL"
npx supabase db push --dry-run --remote="$SUPABASE_DB_URL"
```

Use the IPv4-compatible **Session pooler** URL in `SUPABASE_DB_URL`, not the transaction pooler. After review, `npx supabase db push --remote="$SUPABASE_DB_URL"` applies migrations absent from Supabase history. Reconcile any history mismatch against the actual schema first; do not use `--include-all` or `migration repair` to bypass it.

### Production deployment

`.github/workflows/supabase-migrations.yml` is disabled by default. Before enabling it, reconcile hosted migration history with repository migrations and configure the GitHub `production` environment:

1. Require a reviewer for deployments.
2. Set environment secret `SUPABASE_DB_URL` to the Session pooler URL (database user `postgres.<project-ref>`).
3. Set environment variable `SUPABASE_PROJECT_ID` to the project reference.
4. Set repository variable `SUPABASE_MIGRATIONS_ENABLED=true` only after history reconciliation and branch protection are complete.

The workflow validates migrations and previews pending SQL before deployment approval. Keep it disabled until the history baseline is verified. Destructive or unrelated SQL requires explicit approval.

## Authentication

Configure Supabase Authentication:

1. Set the local Site URL to `http://localhost:3000` and allow `http://localhost:3000/**` as a Redirect URL.
2. Local Supabase config enables email confirmation and uses `supabase/templates/confirmation.html` with `{{ .ConfirmationURL }}`.
3. For production, set the hosted Site URL and allow the exact `/auth/callback` URL. Set `NEXT_PUBLIC_APP_URL` to the app origin.
4. Configure a verified SMTP sender for production email. Disable link tracking if the provider rewrites confirmation URLs.
5. Leave time-box session limits and inactivity timeout disabled; Truvexa handles sign-out and member session revocation.

## Run locally

```bash
npm run dev
```

Open `http://localhost:3000`, register, confirm email if enabled, sign in, and create a company at `/company-setup`. The creating user receives the Owner role.

Master Admins can create single-use Manager or Salesman invitations in Settings. Invitees register or sign in with the invited email, confirm it, then accept the link at `/join`. Database functions enforce invitation validity, membership limits, and permissions. The Auth profile recovery migration restores a missing profile without overwriting existing profile data.

## Security model

- Each user initially belongs to one active company; company-owned records are scoped by `company_id`.
- PostgreSQL RLS enforces tenant isolation, and sensitive changes use permission-checked server operations or database functions.
- This project foundation is not a substitute for a production security audit.