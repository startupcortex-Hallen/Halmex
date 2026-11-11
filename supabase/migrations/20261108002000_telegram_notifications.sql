-- Deliver in-app notifications to Telegram when the user opted in.
-- Requires TELEGRAM_BOT_TOKEN and TELEGRAM_INTERNAL_SECRET on the Edge
-- Function, plus a Vault secret named telegram_internal_secret so the
-- database can authenticate the internal call.

create extension if not exists pg_net with schema extensions;

create or replace function public.notify_telegram_on_notification()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_secret text;
  v_pref record;
  v_text text;
begin
  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'telegram_internal_secret'
  limit 1;

  if v_secret is null then
    return new;
  end if;

  v_text := '<b>' || replace(replace(replace(new.title, '&', '&amp;'), '<', '&lt;'), '>', '&gt;') || '</b>'
    || E'\n'
    || replace(replace(replace(new.body, '&', '&amp;'), '<', '&lt;'), '>', '&gt;');

  for v_pref in
    select user_id, telegram_chat_id
    from public.notification_preferences
    where store_id = new.store_id
      and telegram_enabled
      and telegram_chat_id is not null
      and length(trim(telegram_chat_id)) > 0
  loop
    perform net.http_post(
      url := 'https://tbckigurtfwpgnuhrapr.supabase.co/functions/v1/telegram-notify',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-internal-secret', v_secret
      ),
      body := jsonb_build_object(
        'chat_id', v_pref.telegram_chat_id,
        'text', v_text
      )
    );
  end loop;

  return new;
exception when others then
  -- A missing Vault secret or pg_net must never block the in-app notification.
  return new;
end;
$$;

revoke all on function public.notify_telegram_on_notification() from public;

drop trigger if exists notify_telegram_on_notification on public.notifications;
create trigger notify_telegram_on_notification
  after insert on public.notifications
  for each row execute function public.notify_telegram_on_notification();
