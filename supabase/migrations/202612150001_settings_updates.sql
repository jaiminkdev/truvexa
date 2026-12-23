-- Allow authorized workspace managers to update the company profile and the
-- settings already represented by the Stage 1 schema.

create or replace function public.update_company_profile(
  p_name text,
  p_legal_name text default null,
  p_email text default null,
  p_phone text default null,
  p_gstin text default null,
  p_address_line_1 text default null,
  p_address_line_2 text default null,
  p_city text default null,
  p_state text default null,
  p_pincode text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_company_id uuid;
  v_gstin text := nullif(upper(trim(coalesce(p_gstin, ''))), '');
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  select cm.company_id into v_company_id
  from public.company_members cm
  where cm.user_id = v_user_id and cm.status = 'active';

  if v_company_id is null then
    raise exception 'Active company membership required';
  end if;

  if not public.has_company_permission(v_company_id, 'settings.manage') then
    raise exception 'Company settings permission required';
  end if;

  if length(trim(coalesce(p_name, ''))) < 2 then
    raise exception 'Company name must contain at least 2 characters';
  end if;

  if v_gstin is not null and v_gstin !~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$' then
    raise exception 'Enter a valid GSTIN';
  end if;

  update public.companies
  set name = trim(p_name),
      legal_name = nullif(trim(coalesce(p_legal_name, '')), ''),
      email = nullif(trim(coalesce(p_email, '')), ''),
      phone = nullif(trim(coalesce(p_phone, '')), ''),
      gstin = v_gstin,
      address_line_1 = nullif(trim(coalesce(p_address_line_1, '')), ''),
      address_line_2 = nullif(trim(coalesce(p_address_line_2, '')), ''),
      city = nullif(trim(coalesce(p_city, '')), ''),
      state = nullif(trim(coalesce(p_state, '')), ''),
      pincode = nullif(trim(coalesce(p_pincode, '')), ''),
      updated_at = now()
  where id = v_company_id;
end;
$$;

create or replace function public.update_company_preferences(
  p_tax_system text,
  p_invoice_prefix text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_company_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  select cm.company_id into v_company_id
  from public.company_members cm
  where cm.user_id = v_user_id and cm.status = 'active';

  if v_company_id is null then
    raise exception 'Active company membership required';
  end if;

  if not public.has_company_permission(v_company_id, 'settings.manage') then
    raise exception 'Company settings permission required';
  end if;

  if p_tax_system not in ('IN_GST', 'GENERIC', 'NONE') then
    raise exception 'Unsupported tax system';
  end if;

  if length(trim(coalesce(p_invoice_prefix, ''))) = 0 then
    raise exception 'Invoice prefix cannot be empty';
  end if;

  update public.company_settings
  set tax_system = p_tax_system,
      invoice_prefix = trim(p_invoice_prefix),
      updated_at = now()
  where company_id = v_company_id;

  if not found then
    raise exception 'Company settings were not found';
  end if;
end;
$$;

revoke all on function public.update_company_profile(text,text,text,text,text,text,text,text,text,text) from public, anon;
revoke all on function public.update_company_preferences(text,text) from public, anon;
grant execute on function public.update_company_profile(text,text,text,text,text,text,text,text,text,text) to authenticated;
grant execute on function public.update_company_preferences(text,text) to authenticated;
