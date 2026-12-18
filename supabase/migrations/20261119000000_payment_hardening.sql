-- Endurecimento do fluxo de pagamentos (Mercado Pago em producao).
-- 1) A Lista VIP so libera acesso para compra live aprovada.
-- 2) Impede assinaturas Mercado Pago duplicadas para o mesmo pagamento.
-- 3) Expira sessoes de checkout vencidas.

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
        and provider = 'mercadopago'
        and environment = 'production'
        and paid_at is not null
    );
$$;

comment on function public.vip_suppliers_has_access() is
  'Libera a Lista VIP apenas para admin, modo gratuito ou compra Mercado Pago live aprovada.';

with ranked as (
  select
    id,
    row_number() over (
      partition by provider_subscription_id
      order by created_at desc
    ) as position
  from public.subscriptions
  where provider = 'mercadopago'
    and provider_subscription_id is not null
)
update public.subscriptions as subscriptions
set
  status = 'canceled',
  canceled_at = coalesce(subscriptions.canceled_at, now())
from ranked
where subscriptions.id = ranked.id
  and ranked.position > 1;

create unique index if not exists subscriptions_mercadopago_payment_unique
  on public.subscriptions (provider, provider_subscription_id)
  where provider = 'mercadopago'
    and provider_subscription_id is not null;

update public.checkout_sessions
set status = 'expired'
where status in ('created', 'pending')
  and expires_at is not null
  and expires_at < now();
