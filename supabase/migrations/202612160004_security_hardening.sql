-- Limit invitation reads to the fields needed by the settings UI. The token
-- hash is never required by clients and should not be exposed through PostgREST.
revoke select on public.invitations from authenticated;
grant select (
  id,
  company_id,
  email,
  role_id,
  invited_by,
  status,
  expires_at,
  created_at
) on public.invitations to authenticated;

-- These functions are only invoked by their database triggers. Callers must
-- not be able to execute them directly through PostgREST.
revoke all on function public.handle_new_auth_user() from public, anon, authenticated;
revoke all on function public.protect_owner_membership() from public, anon, authenticated;
