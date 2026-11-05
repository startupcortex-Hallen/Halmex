-- Notification preferences used by the app and future reminder workers.
alter table public.notification_preferences
  add column if not exists push_enabled boolean not null default true,
  add column if not exists telegram_enabled boolean not null default false,
  add column if not exists whatsapp_enabled boolean not null default false,
  add column if not exists email_enabled boolean not null default false;
