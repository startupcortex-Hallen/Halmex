-- Endurecimento de privilegios em profiles/stores.
--
-- 1) Usuarios autenticados nao podem criar lojas diretamente via REST; lojas
--    sao criadas apenas pelo backend (provision_paid_signup/admin).
-- 2) Triggers de protecao cobrem INSERT e UPDATE, impedindo autopromocao de
--    papel/admin ou plano na criacao de registros.

drop policy if exists stores_insert on public.stores;

create or replace function public.protect_profile_privileges()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_jwt_role text := coalesce(auth.role(), '');
begin
  if tg_op = 'INSERT' then
    if v_jwt_role = '' or v_jwt_role = 'service_role' then
      return new;
    end if;
    if public.is_platform_admin() then
      return new;
    end if;
    if coalesce(new.is_platform_admin, false)
       or coalesce(new.role, 'owner') <> 'owner' then
      raise exception 'not allowed to set protected profile fields'
        using errcode = '42501';
    end if;
    return new;
  end if;

  if new.is_platform_admin is distinct from old.is_platform_admin
     or new.role is distinct from old.role
     or new.email is distinct from old.email then
    if v_jwt_role = 'service_role' then
      return new;
    end if;
    if v_jwt_role <> '' and not public.is_platform_admin() then
      raise exception 'not allowed to change protected profile fields'
        using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists protect_profile_privileges on public.profiles;
create trigger protect_profile_privileges
  before insert or update on public.profiles
  for each row execute function public.protect_profile_privileges();

create or replace function public.protect_store_plan_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_jwt_role text := coalesce(auth.role(), '');
begin
  if tg_op = 'INSERT' then
    if v_jwt_role = '' or v_jwt_role = 'service_role' then
      return new;
    end if;
    if public.is_platform_admin() then
      return new;
    end if;
    if coalesce(new.plan_slug, 'trial') <> 'trial'
       or coalesce(new.plan_name, 'Trial') <> 'Trial' then
      raise exception 'not allowed to set protected store fields'
        using errcode = '42501';
    end if;
    return new;
  end if;

  if new.plan_slug is distinct from old.plan_slug
     or new.plan_name is distinct from old.plan_name
     or new.owner_id is distinct from old.owner_id then
    if v_jwt_role = '' or v_jwt_role = 'service_role' then
      return new;
    end if;
    if not public.is_platform_admin() then
      raise exception 'not allowed to change protected store fields'
        using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists protect_store_plan_fields on public.stores;
create trigger protect_store_plan_fields
  before insert or update on public.stores
  for each row execute function public.protect_store_plan_fields();
