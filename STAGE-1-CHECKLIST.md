# Stage 1 Handoff Checklist

## Local setup
- [x] Node.js 20.9+ is available (Node 24.15.0).
- [x] Confirm the project root contains `package.json`, `src/`, and `supabase/`.
- [x] Dependencies are installed (`node_modules` present; production build succeeds).
- [x] `.env.local` is configured from the expected variable names in `.env.example`.
- [x] Supabase URL and publishable/anon key are present; no service-role key is configured in the app environment.
- [x] `.env.local` is excluded by `.gitignore` patterns.

## Supabase setup
- [x] Add the project-pinned Supabase CLI, migration config, VS Code tasks and Codex migration rules.
- [x] Add a disabled-by-default, append-only GitHub Actions deployment workflow.
- [x] Add self-only Auth profile recovery and invitation-token prevalidation RPCs.
- [ ] Compare repository migrations with hosted `supabase_migrations.schema_migrations`; reconcile history and ensure the following sequence is applied, applying only versions absent remotely:
  1. `202612140001_foundation.sql`
  2. `202612140002_security.sql`
  3. `202612150001_settings_updates.sql`
  4. `202612160001_employee_invitations.sql`
  5. `202612160002_employee_invitation_rpc_fix.sql`
  6. `202612160003_allow_existing_auth_users_invites.sql`
  7. `202612160004_security_hardening.sql`
  8. `202612160005_backfill_company_role_permissions.sql`
  9. `202612160006_invite_expiry_and_session_controls.sql`
  10. `202612160007_session_controls_active_members_only.sql`
  11. `202612180001_company_role_seat_limits.sql`
  12. `202612180002_auth_profile_invitation_recovery.sql`
  13. `20261223103601_manage_default_role_permissions.sql`
- [ ] Configure the GitHub `production` environment, required reviewer, deployment secrets, project ID, and migration enable flag.
- [ ] Verify the hosted migration list and review a dry run before the first automated deployment.

### Hosted verification attempt
- Blocked: `supabase migration list --remote=yxlwgcjakmgfkleauduc` fails with `DbConfigIpv6Error` on this network; no hosted migration history was read and no migrations were applied.
- Required to resume: connect the Git repository and add the IPv4 Session pooler URL as protected `SUPABASE_DB_URL` plus `SUPABASE_PROJECT_ID` in the GitHub `production` environment, with a required reviewer. Do not share the connection URL or password in chat.
- Current deployment check: this workspace has no `.git` repository metadata, GitHub CLI is unavailable, no Supabase deployment variables are present in the shell, and Supabase CLI reports `linked_project: null`. Docker is also unreachable. Therefore migration history, dry-run, deployment and RPC persistence cannot be checked from this workspace.
- [ ] Set Auth Site URL to `http://localhost:3000`.
- [ ] Add `http://localhost:3000/auth/callback` to Redirect URLs.
- [ ] Configure email confirmation and password reset email templates.
- [x] Configure local email confirmation, redirect allowlist, and `ConfirmationURL` template in Supabase CLI config.
- [ ] Configure hosted custom SMTP credentials and a verified sender domain.
- [ ] Confirm the signup template links with `{{ .ConfirmationURL }}` and allows the callback redirect.

## Functional verification
- [ ] Register first account.
- [ ] Confirm email if enabled.
- [ ] Sign in.
- [ ] Create a company with GSTIN or without GSTIN.
- [ ] Confirm user is assigned Owner.
- [ ] Confirm dashboard opens.
- [ ] Register a second user and create a second company.
- [ ] Verify first user cannot query second company's records.
- [ ] Verify second user cannot query first company's records.
- [ ] Create 1-hour Manager and Salesman invitation links as Master Admin.
- [ ] Accept each invite with a confirmed matching email and verify the assigned role.
- [ ] Verify wrong-email, expired, reused and already-member invitation attempts are rejected.

## Local quality checks
- [x] `npm run lint` (zero errors; two existing warnings in `eslint.config.mjs` and `postcss.config.mjs`).
- [x] `npm run build`.
- [x] Re-run `npm.cmd run lint` and `npm.cmd run build` after the default role permission editor; build succeeds and lint reports zero errors with the same two config warnings.
- [x] Review the login page at 1440px and 390px; fixed mobile card/link overflow and verified the document remains within the viewport.
- [x] Improve reset-link completion: validate the recovered Auth session before showing the password form, provide an expired-link path, and return failed recovery callbacks to reset.
- [x] `npx eslint 'src/features/auth/components/reset-password-form.js' 'src/app/auth/callback/route.js'`.
- [x] `npm run build` after reset-flow changes.
- [x] Handle thrown Auth/network errors in login, registration, password reset, and invitation acceptance; clear pending states and show retry guidance.
- [x] Re-run `npm run lint` and `npm run build` after Auth exception-handling changes (zero lint errors; two existing config warnings).
- [x] Smoke-check local auth and protected routes: login, register, forgot/reset password, and invalid invite return; unauthenticated dashboard, Settings, and company setup redirect to login.

## Known next tasks
- Keep the fixed Owner/Manager/Salesman model. Custom roles remain out of Stage 1 scope.
- [ ] Verify password reset email delivery, callback, and password update against hosted Supabase.
- [x] Add 35 transaction-rolled-back pgTAP assertions for two-company isolation, own-profile updates, company-scoped permissions/invitations, Owner/Manager/Salesman permission boundaries, and stale-session denial.
- [ ] Run `npx supabase test db` and mutation-check the covered policies. Blocked: after Docker was reported running, sandbox access to the Docker pipe was denied; the elevated local start did not complete and `docker ps` returned `Docker Desktop is unable to start`. No database tests or hosted queries were run. Restart Docker Desktop, then rerun `npx supabase start` and `npx supabase test db` locally.
- Hosted migration history reconciliation and activation of the configured Supabase CLI workflow.
- Production SMTP, domain and redirect URL configuration.

## UI audit implementation status
- [x] Apply the approved light SaaS color palette across the existing application shell and forms.
- [x] Add Lucide icons and consistent active states to all sidebar navigation items.
- [x] Keep workspace navigation available on mobile with a horizontal, scrollable menu.
- [x] Improve sign-out button contrast.
- [x] Replace the Settings placeholder with company profile, tax/invoice preference, and current role/membership sections.
- [x] Limit Settings session controls to staff accounts and label the section "User/staff sessions".
- [x] Add database-level limits of one Master Admin, five Managers, and fifteen Salesmen per company.
- [ ] Apply and verify migration `202612180001_company_role_seat_limits.sql` against hosted data.
- [x] Add permission-checked settings update functions in migration `202612150001_settings_updates.sql`.
- [x] Add Master Admin role permission editing for the built-in Manager and Salesman roles. The database RPC validates the authenticated active Owner, allowed role keys, permission catalogue keys, and blocks `employees.manage` and `permissions.manage`; Owner mappings cannot be changed through this RPC.
- [x] Display Manager and Salesman permission editors as separate collapsed accordions and return a specific message if the required RPC migration is missing.
- [ ] Apply and verify migration `20261223103601_manage_default_role_permissions.sql` after hosted migration history reconciliation. Database behavior remains unverified while Docker and hosted database access are unavailable.
- [x] Filter dashboard navigation by the existing role permissions and enforce view permissions on protected dashboard/module routes.
- [ ] Verify Owner, Manager and Salesman navigation and direct-route restrictions against the Supabase project.
- [ ] Verify Manager and Salesman permission updates and resulting access with local Supabase tests after Docker is available.
- [ ] Apply the settings migration and verify both update functions against the Supabase project.
- [x] Source-review Dashboard and Settings responsive grids and table containment; add wrapping for long dashboard company names.
- [ ] Review the protected Dashboard and Settings in an authenticated browser at desktop and mobile sizes. `/dashboard` redirects to `/login` without a Supabase session, so live protected-page review remains blocked pending an authenticated test session.

## Authentication and employee invitation implementation
- [x] Preserve the atomic first-user company registration and Owner assignment path.
- [x] Route registration confirmation back to company setup or the invitation join flow.
- [x] Handle Supabase PKCE code callbacks and token-hash confirmation callbacks.
- [x] Add Master Admin-only Manager/Salesman invitation link creation in Settings.
- [x] Add confirmed-email, single-use invitation acceptance without weakening RLS.
- [ ] Verify invitation creation and acceptance, including existing Auth users and removed-member rejoining, against Supabase after migration-history reconciliation.
- [ ] Update/verify the hosted Supabase signup email template and redirect allowlist.

## Product and inventory implementation
- [x] Add company-scoped product category, product, inventory balance and inventory movement tables.
- [x] Add permission-checked database RPCs for category, product and stock mutations.
- [x] Add RLS policies for product and inventory reads.
- [x] Add Products and Inventory workspace pages.
- [x] Replace placeholder dashboard metrics with actual product and stock counts.
- [x] Add product inventory pgTAP tenant and negative-stock coverage.
- [ ] Apply migration `20261224115729_product_inventory.sql` and run local or hosted verification.
- [ ] Verify Products, Inventory and dashboard in authenticated desktop/mobile sessions.
