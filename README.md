# Truvexa — Stage 1 Foundation

A beginner-friendly Next.js + Supabase foundation for a company-isolated business management SaaS.

## Included

- Next.js App Router (JavaScript)
- Supabase SSR browser/server clients
- Email/password registration and login
- Logout and password-reset request
- Protected dashboard layout
- Company onboarding
- Company, profile, membership, roles, permissions and settings schema
- Initial Owner / Manager / Salesman role-permission seeds
- PostgreSQL RLS policies and company-aware foreign keys
- Atomic company creation function
- Server-side company and permission helpers

## 1. Requirements

- Node.js 20.9+ (or a newer supported LTS)
- npm
- A Supabase project
- Git (recommended)

## 2. Install

```bash
npm install
cp .env.example .env.local
```

Fill `.env.local` with your Supabase project URL and publishable/anon key.

Do not put a service-role key in the browser or in a `NEXT_PUBLIC_` variable.

## 3. Supabase migrations

Supabase CLI 3.7.0 is pinned as a project development dependency. Use `npx supabase` or the npm scripts; migration files are the source of database changes.

Create and review migrations locally:

```bash
npm run supabase:migration:new -- short_snake_case_description
npx supabase config validate
npx supabase migration list
```

To check a connected project's history and preview unapplied migrations:

```bash
npx supabase migration list --remote="$SUPABASE_DB_URL"
npx supabase db push --dry-run --remote="$SUPABASE_DB_URL"
```

Use the project's IPv4-compatible **Session pooler** connection URL in `SUPABASE_DB_URL` (do not use the transaction pooler). After review, `npx supabase db push --remote="$SUPABASE_DB_URL"` applies only versions absent from Supabase's migration history. Never edit or delete an applied migration. Do not use `--include-all` or `migration repair` to make a history mismatch disappear; first reconcile the actual schema and recorded history. Existing SQL Editor deployments must be baselined against the remote history before automatic deployment is enabled.

VS Code provides tasks for creating a migration, listing remote history, and previewing pending migrations (`Terminal > Run Task`). Codex project instructions in `AGENTS.md` require all database changes to use new, append-only migrations.

### Automatic production deployment

`.github/workflows/supabase-migrations.yml` runs on migration changes merged to `main`. It rejects edits/deletions/renames to existing migration files, validates the CLI config, prints remote history, previews pending SQL, then runs `db push`. Supabase applies only pending versions recorded by its migration ledger. The workflow is fail-closed and currently disabled.

Before enabling it, connect this workspace to its GitHub repository, verify the hosted `supabase_migrations.schema_migrations` history against every repository migration, and reconcile any discrepancy without re-running DDL. In GitHub:

1. Create the `production` environment and require a reviewer for deployments.
2. Add environment secret `SUPABASE_DB_URL` using the project's Session pooler connection string. The URL's database user must be `postgres.<project-ref>`.
3. Add environment variable `SUPABASE_PROJECT_ID` with the project's reference ID; the workflow checks it against the pooler URL before connecting.
4. Set repository variable `SUPABASE_MIGRATIONS_ENABLED` to `true` only after history is reconciled and branch protection/review is in place.

The workflow uses the `production` environment, so its job waits for the environment's required approval before accessing its secrets or changing the database. Keep the enable variable unset/false until the initial baseline is verified. Automated migrations are still subject to code review; destructive or unrelated SQL requires explicit approval and must not be merged as routine work.

## 4. Configure Authentication

In Supabase Dashboard:

1. Open Authentication → URL Configuration.
2. Set Site URL to your local URL, normally `http://localhost:3000`.
3. Add `http://localhost:3000/**` to Redirect URLs so the callback and its onboarding destination are allowed.
4. The local Supabase config enables email confirmation and uses `supabase/templates/confirmation.html`. The confirmation button uses `{{ .ConfirmationURL }}`, which carries Supabase's signed verification URL and the app callback redirect.
5. In the hosted project, set the Confirm signup template button to `<a href="{{ .ConfirmationURL }}">Confirm email address</a>`. Set Site URL to the production app origin and allow the exact production `/auth/callback` URL. Set `NEXT_PUBLIC_APP_URL` to that same origin in the app hosting environment. Add local and production callback URLs separately.
6. Configure a verified custom SMTP sender before production use. Supabase's default hosted SMTP only sends to authorized team addresses and is rate-limited; it is not reliable for production delivery. Disable email link tracking if the provider rewrites confirmation URLs.
7. In Authentication > Sessions, leave the time-box session limit and inactivity timeout disabled. Supabase access JWTs still expire and refresh automatically; the Auth session remains active until local sign-out or Master Admin revocation.

For local development, you may use Supabase's built-in email testing behavior. Production email should use a verified SMTP provider.

## 5. Run locally

```bash
npm run dev
```

Open `http://localhost:3000`.

## 6. Initial workflow

1. Register a user at `/register`.
2. Confirm the email if Supabase email confirmation is enabled.
3. Log in at `/login`.
4. Create the company at `/company-setup`.
5. The creating user is assigned the Owner role.
6. Continue to `/dashboard`.
7. A Master Admin can create a single-use Manager or Salesman invitation link in Settings. It expires after 1 hour. The invitee registers or signs in with the invited email address, confirms it, then accepts the invite at `/join`.

New invite links open `/join` first. Existing users choose sign-in; new users can create an account from that invitation page. The token is checked before registration is offered and is checked again by the acceptance RPC. The `202612180002_auth_profile_invitation_recovery.sql` migration also restores a missing profile for the authenticated user without changing existing profile data. Apply the migration before relying on these flows in the hosted project.

## Important implementation notes

- This starter uses one company membership per user as the initial product rule.
- The database still uses a membership table so multi-company support can be added later.
- Company-owned tables use `company_id`, RLS and company-aware foreign keys.
- The browser uses only the Supabase publishable/anon key.
- Sensitive company creation is performed by a PostgreSQL function with a restricted execution grant.
- Permission checks are performed on the server and reinforced in RLS policies.
- The Stage 1 migration is a foundation, not a finished production security audit.
- The Owner role is protected from removal/demotion through database constraints/triggers and should be tested before production.
- Company profile and workspace preference edits use permission-checked database functions from the Settings page. Apply the third migration before using those save actions.
- Manager and Salesman invitations use a single-use, 1-hour link. Database functions enforce the existing `employees.manage` permission, confirmed-email match and one-active-company rule. Custom roles and broader role editing remain pending.
- Master Admins can force sign out active company members from Settings. Revoked Auth session timestamps are checked by the Next.js Proxy, database permission helpers and RLS, so an old session cannot continue using Truvexa after its access JWT or refresh token is reused. A fresh sign-in creates a new valid session.

## Roadmap status

Stage 1 remains in progress until hosted migrations, Auth, onboarding, role permissions, cross-company RLS, and responsive UI checks in `STAGE-1-CHECKLIST.md` are verified. Do not begin Stage 2 until Stage 1 acceptance criteria pass. The approved next stage is the company-specific dashboard, product categories, Products, and Inventory, in the order defined in `PROJECT_BLUEPRINT.md`.
