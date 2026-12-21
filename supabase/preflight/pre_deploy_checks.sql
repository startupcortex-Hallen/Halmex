-- ============================================================================
-- HALMEX — PRE-DEPLOY CHECKS (SOMENTE LEITURA)
-- Rode no SQL Editor do Supabase de producao ANTES de aplicar as migrations.
-- Nenhum comando aqui altera dados ou schema.
-- ============================================================================

-- 1) Versao do Postgres e migrations registradas
select version() as postgres_version;
select version, name
from supabase_migrations.schema_migrations
order by version;

-- 2) Objetos que as migrations novas esperam encontrar / vao criar
select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in ('product_proposals', 'product_proposal_events', 'pending_signups', 'products', 'sales', 'academy_reviews')
order by table_name;

select table_name, column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and (
    (table_name = 'product_proposals')
    or (table_name = 'pending_signups' and column_name in ('password_set_at', 'password_token', 'created_at'))
    or (table_name = 'products' and column_name like 'negotiation%' or table_name = 'products' and column_name like 'trade_%')
  )
order by table_name, ordinal_position;

-- 3) Sobrecargas de create_sale (deve existir 1 apos o deploy; antes podem existir 2)
select p.oid::regprocedure::text as create_sale_signature
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname = 'create_sale';

-- 4) Funcoes que serao criadas/substituidas
select p.oid::regprocedure::text as signature, p.prosecdef as security_definer, p.proconfig
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'create_sale', 'submit_product_proposal', 'respond_product_proposal',
    'cancel_product_proposal', 'counter_product_proposal', 'marketplace_feed',
    'product_negotiation_detail', 'validate_product_proposal_offer',
    'vip_suppliers_has_access', 'store_has_active_subscription', 'try_uuid',
    'publish_marketplace_listing', 'consume_quota', 'my_usage',
    'protect_academy_review_fields'
  )
order by 1;

-- 5) Dependencias que poderiam impedir DROP FUNCTION (create_sale 11 args / marketplace_feed)
select classid::regclass as dependent_class, objid, deptype
from pg_depend
where refobjid in (
  select p.oid from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname in ('create_sale', 'marketplace_feed')
)
and deptype not in ('i', 'a')
limit 50;

-- 6) Politicas atuais nas tabelas afetadas (detecta drift antes do deploy)
select tablename, policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'public'
  and tablename in (
    'products', 'sales', 'sale_items', 'customers', 'fiados', 'fiado_installments',
    'financial_transactions', 'inventory_movements', 'service_orders', 'warranties',
    'documents', 'radar_searches', 'search_runs', 'opportunities', 'ai_generations',
    'ai_messages', 'ai_usage', 'imei_queries', 'notifications', 'referrals',
    'app_settings', 'academy_reviews', 'marketplace_listings', 'marketplace_terms_acceptances',
    'product_proposals', 'product_proposal_events', 'store_photos'
  )
order by tablename, policyname;

-- 7) Politicas de storage que serao atualizadas
select policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'storage' and tablename = 'objects'
  and policyname in (
    'product_images_write', 'product_images_update', 'product_images_delete',
    'store_assets_write', 'store_assets_update', 'store_assets_delete',
    'documents_read', 'documents_write', 'documents_update', 'documents_delete'
  )
order by policyname;

-- 8) Impacto da nova regra de assinatura ativa na escrita (RLS/create_sale/quota).
-- Lojas listadas aqui continuam LEGIVEIS, mas terao escrita bloqueada no banco
-- (o app ja bloqueia essas lojas pela tela de assinatura).
select
  s.id,
  s.name,
  s.slug,
  s.deleted_at,
  p.email as owner_email,
  sub.status as last_sub_status,
  sub.current_period_end as last_sub_end,
  sub.provider as last_sub_provider
from public.stores s
left join public.profiles p on p.user_id = s.owner_id
left join lateral (
  select status, current_period_end, provider
  from public.subscriptions sb
  where sb.store_id = s.id
  order by sb.created_at desc
  limit 1
) sub on true
where s.deleted_at is null
  and not exists (
    select 1 from public.subscriptions a
    where a.store_id = s.id
      and a.status in ('active', 'trialing', 'past_due')
      and (a.current_period_end is null or a.current_period_end > now())
  )
order by s.created_at;

-- 9) Anomalias de assinatura (revisar antes do deploy)
select status, count(*) as total,
       count(*) filter (where current_period_end <= now()) as vencidas,
       count(*) filter (where current_period_end is null) as sem_periodo
from public.subscriptions
group by status
order by status;

select store_id, count(*) as assinaturas_ativas
from public.subscriptions
where status in ('active', 'trialing', 'past_due')
group by store_id
having count(*) > 1;

-- 10) Papeis existentes (finance mantem acesso a produtos nesta versao)
select role, count(*) as membros from public.store_members group by role order by role;

-- 11) Casos que mudam de comportamento (informativo)
-- 11.1 Reviews que estao ocultas/pendentes (continuam preservadas)
select status, count(*) from public.academy_reviews group by status;

-- 11.2 Compras VIP em sandbox/teste que deixarao de liberar acesso (producao continua liberando)
select provider, environment, status, count(*)
from public.vip_supplier_purchases
group by provider, environment, status
order by 1, 2, 3;

-- 11.3 Objetos no bucket product-images fora do padrao <uuid>/... (uploads de proposta usam proposals/<uid>/)
select count(*) as objetos_fora_do_padrao
from storage.objects
where bucket_id = 'product-images'
  and coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and coalesce((storage.foldername(name))[1], '') <> 'proposals';

-- 11.4 Pendentes de checkout em andamento (afeta a janela de rollout do password_token)
select count(*) as pendentes_aguardando_senha
from public.pending_signups
where password_set_at is null and status in ('pending', 'paid');

-- 12) Contagens para comparar com o pos-deploy e com o backup
select 'profiles' as tabela, count(*) from public.profiles
union all select 'stores', count(*) from public.stores
union all select 'store_members', count(*) from public.store_members
union all select 'products', count(*) from public.products
union all select 'sales', count(*) from public.sales
union all select 'sale_items', count(*) from public.sale_items
union all select 'fiados', count(*) from public.fiados
union all select 'subscriptions', count(*) from public.subscriptions
union all select 'payments', count(*) from public.payments
union all select 'academy_courses', count(*) from public.academy_courses
union all select 'academy_enrollments', count(*) from public.academy_enrollments
union all select 'academy_reviews', count(*) from public.academy_reviews
union all select 'academy_certificates', count(*) from public.academy_certificates
union all select 'pending_signups', count(*) from public.pending_signups
union all select 'vip_supplier_purchases', count(*) from public.vip_supplier_purchases
union all select 'marketplace_listings', count(*) from public.marketplace_listings
union all select 'notifications', count(*) from public.notifications
order by 1;

-- Se a tabela product_proposals ja existir, contar (senao retornar 0)
select coalesce((
  select count(*) from public.product_proposals
), 0) as product_proposals;

-- 13) Conferir antes de deployar Edge Functions (fora do SQL):
--   a) academy-video-webhook: precisa de ACADEMY_WEBHOOK_SECRET OU
--      KINESCOPE_WEBHOOK_USER + KINESCOPE_WEBHOOK_PASSWORD configurados
--      (a funcao agora falha fechada sem segredo).
--   b) signup-checkout: opcional SIGNUP_PASSWORD_TOKEN_ENFORCE_AFTER (ISO-8601)
--      = data do deploy + 7 dias. Pedidos com password_token sempre exigem o
--      token (sem graca). A janela vale somente para pedidos legados SEM token.
--   c) HALMEX_INFINITEPAY_* e demais segredos existentes permanecem inalterados.
select name from vault.decrypted_secrets order by name;

-- ============================================================================
-- 14) Modulo de cupons (ja publicado em producao) — conferencia obrigatoria
-- ============================================================================

-- 14.1 Migration de cupons registrada
select version, name
from supabase_migrations.schema_migrations
where version = '20261220030000';

-- 14.2 Tabelas e contagens do modulo de cupons
select 'coupon_admins' as tabela, count(*) from public.coupon_admins
union all select 'coupons', count(*) from public.coupons
union all select 'coupon_redemptions', count(*) from public.coupon_redemptions;

-- 14.3 Plano interno de cupom (deve existir e ficar oculto da vitrine: active = false)
select slug, name, active, limits
from public.plans where slug = 'coupon';

-- 14.4 Funcoes do modulo de cupons
select p.oid::regprocedure::text as signature, p.prosecdef as security_definer, p.proconfig
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'redeem_coupon', 'coupon_precheck', 'is_coupon_admin', 'coupon_is_admin',
    'coupon_generate_unique_code', 'coupon_grant_plan_id', 'coupon_audit',
    'coupon_admin_generate_code', 'coupon_admin_create', 'coupon_admin_update',
    'coupon_admin_set_status', 'coupon_admin_list', 'coupon_admin_redemptions',
    'coupon_admin_stats', 'expire_coupons'
  )
order by 1;

-- 14.5 Status de cupons e resgates (informativo / comparar pos-deploy)
select status, count(*) from public.coupons group by status order by status;
select status, count(*) from public.coupon_redemptions group by status order by status;

-- 14.6 RLS habilitada e policies das tabelas de cupons
select c.relname, c.relrowsecurity
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relname in ('coupon_admins', 'coupons', 'coupon_redemptions')
order by 1;

select tablename, policyname, cmd, roles
from pg_policies
where schemaname = 'public'
  and tablename in ('coupon_admins', 'coupons', 'coupon_redemptions')
order by 1, 2;

-- 14.7 Cron de expiracao de cupons (se pg_cron existir)
select jobname, schedule, command
from cron.job where jobname = 'halmex-expire-coupons';

-- ============================================================================
-- 15) Correcoes de producao 20261220040000 (RLS subscription-aware, email/trial)
-- ============================================================================

-- 15.1 Migration 040000 registrada
select version, name
from supabase_migrations.schema_migrations
where version = '20261220040000';

-- 15.2 Helpers e RPCs introduzidos/substituidos por 040000
select p.oid::regprocedure::text as signature, p.prosecdef as security_definer, p.proconfig
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'try_uuid', 'store_has_active_subscription', 'session_has_active_subscription',
    'store_access_allowed', 'consume_rate_limit', 'request_client_ip',
    'activate_trial_account', 'dashboard_stats', 'set_business_goal', 'get_business_goal',
    'create_sale', 'register_fiado_payment', 'import_opportunity_as_product',
    'marketplace_feed', 'publish_marketplace_listing', 'unpublish_marketplace_listing'
  )
order by 1;

-- 15.3 Retorno atual de marketplace_feed (deve conter negotiation_mode apos nosso deploy)
select pg_get_function_result('public.marketplace_feed(integer,integer)'::regprocedure) as marketplace_feed_columns;

-- 15.4 Policies atuais das tabelas que receberao hardening de escrita
select tablename, policyname, cmd, roles
from pg_policies
where schemaname = 'public'
  and tablename in ('sales', 'sale_items', 'financial_transactions', 'inventory_movements',
                    'notifications', 'marketplace_listings', 'search_runs', 'ai_usage',
                    'imei_queries', 'referrals')
order by tablename, policyname;
