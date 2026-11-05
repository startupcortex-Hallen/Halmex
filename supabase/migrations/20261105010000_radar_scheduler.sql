-- Agendador do Radar: executa a cada 5 minutos e deixa o Edge decidir quais buscas estão vencidas.
create extension if not exists pg_cron with schema extensions;
create extension if not exists pg_net with schema extensions;

create or replace function public.run_radar_scheduler()
returns void
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_secret text;
begin
  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'radar_scheduler_secret'
  limit 1;

  if v_secret is null then
    return;
  end if;

  perform net.http_post(
    url := 'https://tbckigurtfwpgnuhrapr.supabase.co/functions/v1/radar-run',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-radar-secret', v_secret),
    body := '{}'::jsonb
  );
end;
$$;

revoke all on function public.run_radar_scheduler() from public;
revoke all on function public.run_radar_scheduler() from anon;
revoke all on function public.run_radar_scheduler() from authenticated;

do $$
declare
  v_job record;
begin
  for v_job in
    select jobid from cron.job
    where jobname in ('brique-radar-enjoei-30m', 'brique-radar-scheduler-5m')
  loop
    perform cron.unschedule(v_job.jobid);
  end loop;

  perform cron.schedule(
    'brique-radar-scheduler-5m',
    '*/5 * * * *',
    'select public.run_radar_scheduler()'
  );
end;
$$;
