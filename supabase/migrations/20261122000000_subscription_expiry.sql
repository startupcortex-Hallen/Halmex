-- Expira assinaturas vencidas.
-- O Mercado Pago neste MVP e cobranca por ciclo (sem preapproval), entao o
-- periodo pago precisa encerrar o acesso automaticamente. Sem isso o status
-- fica 'active' para sempre e o cliente mantem o plano apos o vencimento.

create or replace function public.expire_subscriptions()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  with expired as (
    update public.subscriptions
    set status = 'expired', updated_at = now()
    where status in ('active', 'trialing', 'past_due')
      and current_period_end is not null
      and current_period_end < now()
    returning 1
  )
  select count(*) into v_count from expired;

  return v_count;
end;
$$;

revoke all on function public.expire_subscriptions() from public;
revoke all on function public.expire_subscriptions() from anon;
revoke all on function public.expire_subscriptions() from authenticated;
grant execute on function public.expire_subscriptions() to service_role;

do $$
declare
  v_job record;
begin
  if not exists (select 1 from pg_extension where extname = 'pg_cron') then
    return;
  end if;

  for v_job in
    select jobid from cron.job where jobname = 'halmex-expire-subscriptions'
  loop
    perform cron.unschedule(v_job.jobid);
  end loop;

  perform cron.schedule(
    'halmex-expire-subscriptions',
    '*/15 * * * *',
    'select public.expire_subscriptions()'
  );
end;
$$;
