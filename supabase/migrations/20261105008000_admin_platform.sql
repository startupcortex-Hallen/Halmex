-- Admin platform metrics and indexes.
create index if not exists idx_profiles_email on public.profiles (lower(email));
create index if not exists idx_stores_name on public.stores (lower(name));
create index if not exists idx_stores_created_at on public.stores (created_at desc);
create index if not exists idx_payments_status_created on public.payments (status, created_at desc);
create index if not exists idx_subscriptions_status_period on public.subscriptions (status, current_period_end);
create index if not exists idx_audit_logs_created on public.audit_logs (created_at desc);
create index if not exists idx_notifications_created on public.notifications (created_at desc);

create or replace function public.admin_overview()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_users integer;
  v_stores integer;
  v_active integer;
  v_trialing integer;
  v_past_due integer;
  v_canceled integer;
  v_mrr integer;
  v_revenue_30d integer;
  v_new_stores_30d integer;
  v_open_fiado integer;
  v_opportunities integer;
  v_failed_webhooks integer;
  v_ai_used integer;
  v_searches integer;
begin
  if not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  select count(*) into v_users from public.profiles;
  select count(*) into v_stores from public.stores where deleted_at is null;
  select count(*) into v_active from public.subscriptions where status = 'active';
  select count(*) into v_trialing from public.subscriptions where status = 'trialing';
  select count(*) into v_past_due from public.subscriptions where status = 'past_due';
  select count(*) into v_canceled from public.subscriptions where status = 'canceled';

  select coalesce(sum(p.price_cents), 0) into v_mrr
  from public.subscriptions s
  join public.plans p on p.id = s.plan_id
  where s.status = 'active' and p.cycle_months = 1;

  select coalesce(sum(amount_cents), 0) into v_revenue_30d
  from public.payments
  where status in ('paid', 'approved', 'active')
    and coalesce(paid_at, created_at) >= now() - interval '30 days';

  select count(*) into v_new_stores_30d
  from public.stores
  where deleted_at is null and created_at >= now() - interval '30 days';

  select coalesce(sum(greatest(total_cents - paid_cents, 0)), 0) into v_open_fiado
  from public.fiados where status not in ('PAID', 'CANCELED');

  select count(*) into v_opportunities from public.opportunities;
  select count(*) into v_failed_webhooks from public.webhook_events where error is not null and processed_at is null;
  select coalesce(sum(used), 0) into v_ai_used from public.usage_counters where feature in ('ai', 'ai_chat', 'ai_ads');
  select count(*) into v_searches from public.radar_searches where deleted_at is null;

  return jsonb_build_object(
    'users', v_users,
    'stores', v_stores,
    'active_subscriptions', v_active,
    'trialing_subscriptions', v_trialing,
    'past_due_subscriptions', v_past_due,
    'canceled_subscriptions', v_canceled,
    'mrr_cents', v_mrr,
    'revenue_30d_cents', v_revenue_30d,
    'new_stores_30d', v_new_stores_30d,
    'open_fiado_cents', v_open_fiado,
    'opportunities', v_opportunities,
    'failed_webhooks', v_failed_webhooks,
    'ai_used', v_ai_used,
    'searches', v_searches
  );
end;
$$;
