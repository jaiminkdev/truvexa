<!-- BEGIN:nextjs-agent-rules -->

## This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` (resolved from this file's directory; in monorepos the `next` package may not be visible from the repo root) before writing any code. Heed deprecation notices.

This block is written and re-added by `next dev` — verify at `node_modules/next/dist/server/lib/generate-agent-files.js`. Removing it from a diff only re-creates the uncommitted change; committing it with your work keeps the tree clean.

<!-- END:nextjs-agent-rules -->

<!-- BEGIN:nextjs-agent-upgrade -->

## Next.js upgrade reminders

Upgrade reminders emitted by this project's installed Next.js CLI during `next dev` or `next build` are part of the `experimental.agentUpgrade` workflow. Follow these reminders' instructions while respecting user instructions declining upgrades.

<!-- END:nextjs-agent-upgrade -->

## Supabase database changes

- Treat `supabase/migrations/` as the only source of database changes. For every schema, table, column, relationship, index, database function, trigger, grant, or RLS policy change, create a new timestamped migration with `npm run supabase:migration:new -- <short_snake_case_description>` and put the SQL in that file.
- Never edit, rename, delete, or reuse an existing migration. Migrations already recorded remotely are immutable.
- Before applying migrations remotely, check remote history with `npx supabase migration list --remote="$SUPABASE_DB_URL"` and inspect `npx supabase db push --dry-run --remote="$SUPABASE_DB_URL"`. Use the IPv4-compatible Session pooler URL from a secure environment variable; never print or commit it. Apply only after review and approval through the protected production deployment environment.
- Do not use `--include-all`, `migration repair`, dashboard SQL, or any command that changes remote migration history unless the user explicitly approves it after reviewing the exact changes and verified database state.
- The automated production deployment remains disabled until the existing manually applied migration history has been reconciled and the GitHub environment, secrets, and enable flag are configured.
- Database changes must stay within the established blueprint and preserve existing RLS, tenant isolation, and data. Call out destructive or unrelated operations for explicit approval; do not deploy them automatically.
