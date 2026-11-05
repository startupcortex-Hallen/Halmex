-- Restrict activation to the service role. It must only be called by the payment webhook.
revoke execute on function public.activate_subscription(uuid, text, text, text, timestamptz, text) from public;
revoke execute on function public.activate_subscription(uuid, text, text, text, timestamptz, text) from anon;
revoke execute on function public.activate_subscription(uuid, text, text, text, timestamptz, text) from authenticated;
grant execute on function public.activate_subscription(uuid, text, text, text, timestamptz, text) to service_role;
