-- Permite definir a senha inicial uma unica vez apos o pagamento pay-first.

alter table public.pending_signups
  add column if not exists password_set_at timestamptz;
