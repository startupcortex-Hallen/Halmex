-- Impede escalada de privilegio via profiles/stores.
--
-- A policy original de profiles permitia que qualquer usuario atualizasse o
-- proprio registro inteiro, incluindo is_platform_admin. Como is_platform_admin
-- libera admin-api (secrets, reembolsos, pagamentos), academy e a Lista VIP,
-- isso era uma falha critica.

create or replace function public.protect_profile_privileges()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_jwt_role text := coalesce(auth.role(), '');
begin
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
  before update on public.profiles
  for each row execute function public.protect_profile_privileges();

drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles
  for insert with check (
    user_id = auth.uid() and is_platform_admin = false
  );

-- stores.plan_slug/plan_name sao controlados pelo backend (webhook/admin).
-- O dono da loja nao pode se autopromover para outro plano pela API REST.
create or replace function public.protect_store_plan_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_jwt_role text := coalesce(auth.role(), '');
begin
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
  before update on public.stores
  for each row execute function public.protect_store_plan_fields();

