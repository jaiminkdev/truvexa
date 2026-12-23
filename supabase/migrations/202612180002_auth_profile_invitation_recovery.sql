-- Repair missing profile rows for existing Auth users without allowing a
-- caller to create or modify another user's profile.
create or replace function public.ensure_my_profile()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  insert into public.profiles (id, full_name)
  select u.id, nullif(u.raw_user_meta_data ->> 'full_name', '')
  from auth.users u
  where u.id = v_user_id
  on conflict (id) do nothing;

  if not found and not exists (
    select 1 from public.profiles p where p.id = v_user_id
  ) then
    raise exception 'Authenticated user profile could not be restored';
  end if;

  return true;
end;
$$;

revoke all on function public.ensure_my_profile() from public, anon;
grant execute on function public.ensure_my_profile() to authenticated;

-- Let invitation holders check whether a link is still usable before creating
-- an Auth account. This returns no company or invitee information; possession
-- of the high-entropy token is required, and acceptance revalidates everything.
create or replace function public.is_company_invitation_valid(p_token text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    return false;
  end if;

  return exists (
    select 1
    from public.invitations i
    where i.token_hash = public.invitation_token_hash(pg_catalog.lower(p_token))
      and i.status = 'pending'
      and i.expires_at > pg_catalog.now()
  );
end;
$$;

revoke all on function public.is_company_invitation_valid(text) from public;
grant execute on function public.is_company_invitation_valid(text) to anon, authenticated;

notify pgrst, 'reload schema';
