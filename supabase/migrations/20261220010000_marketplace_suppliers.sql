-- Marketplace HALMEX: Lista VIP de Fornecedores como produto pago (R$ 107,00)
-- e suporte a compra avulsa via InfinitePay.

update public.vip_supplier_settings
set price_cents = 10700
where id = true;

create or replace function public.vip_suppliers_has_access()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_platform_admin()
    or coalesce(
      (select price_cents <= 0 from public.vip_supplier_settings limit 1),
      false
    )
    or exists (
      select 1
      from public.vip_supplier_purchases
      where user_id = auth.uid()
        and status = 'approved'
        and paid_at is not null
    );
$$;

comment on function public.vip_suppliers_has_access() is
  'Lista VIP liberada para admin, compra avulsa aprovada ou quando o preco for zero.';

alter table public.pending_signups
  drop constraint if exists pending_signups_purchase_type_check;

alter table public.pending_signups
  add constraint pending_signups_purchase_type_check
  check (purchase_type in ('signup', 'renewal', 'course', 'suppliers'));
