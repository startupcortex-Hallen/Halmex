-- ============================================================================
-- HALMEX â€” POST-DEPLOY CHECKS (SOMENTE LEITURA)
-- Rode no SQL Editor do Supabase de producao logo apos aplicar as 3 migrations
-- e antes de publicar Edge Functions/app.
-- ============================================================================

-- 1) Recarregar o cache do PostgREST (seguro, apenas notificacao)
notify pgrst, 'reload schema';

-- 2) Confirmar as 3 migrations registradas (nomes/versoes devem existir)
select version, name
from supabase_migrations.schema_migrations
order by version desc
limit 10;

-- 3) Estrutura nova
select column_name, is_nullable, column_default
from information_schema.columns
where table_schema = 'public' and table_name = 'product_proposals'
  and column_name in ('thread_id', 'parent_proposal_id', 'sender_role', 'offer_round')
order by column_name;

select column_name, is_nullable
from information_schema.columns
where table_schema = 'public' and table_name = 'pending_signups' and column_name = 'password_token';

select table_name from information_schema.tables
where table_schema = 'public' and table_name = 'product_proposal_events';

-- 4) Backfill das propostas existentes: nao pode haver thread_id nulo/orfao
select
  count(*) as total_propostas,
  count(*) filter (where thread_id is null) as sem_thread,
  count(*) filter (where thread_id not in (select id from public.product_proposals)) as threads_invalidos
from public.product_proposals;

select
  (select count(*) from public.product_proposals) as propostas,
  (select count(*) from public.product_proposal_events) as eventos;

-- 5) Funcoes na versao nova
select p.oid::regprocedure::text as signature, p.prosecdef as security_definer, p.proconfig
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'create_sale', 'submit_product_proposal', 'respond_product_proposal',
    'cancel_product_proposal', 'counter_product_proposal', 'validate_product_proposal_offer',
    'vip_suppliers_has_access', 'store_has_active_subscription', 'try_uuid',
    'publish_marketplace_listing', 'consume_quota', 'protect_academy_review_fields'
  )
order by 1;

-- Deve retornar exatamente 1 linha (13 argumentos) para create_sale
select count(*) as create_sale_overloads
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname = 'create_sale';

-- 6) RLS/permissoes aplicadas
select tablename, policyname, cmd, roles
from pg_policies
where schemaname = 'public'
  and tablename in (
    'sales', 'sale_items', 'financial_transactions', 'inventory_movements',
    'notifications', 'marketplace_listings', 'app_settings', 'academy_reviews',
    'products', 'product_proposals', 'product_proposal_events', 'fiado_installments',
    'store_photos', 'ai_usage', 'imei_queries', 'referrals', 'search_runs'
  )
order by tablename, policyname;

-- Nao deve existir policy de escrita direta em sales/sale_items/financial_transactions/inventory_movements
-- Nem marketplace_listings_write / notifications_write / app_settings publico.

-- 7) Trigger de moderacao de reviews ativo
select tgname, tgenabled
from pg_trigger
where tgrelid = 'public.academy_reviews'::regclass
  and tgname = 'protect_academy_review_fields';

-- 8) Storage: policies de product-images com try_uuid
select policyname, cmd from pg_policies
where schemaname = 'storage' and tablename = 'objects'
  and policyname in (
    'product_images_write', 'product_images_update', 'product_images_delete',
    'store_assets_write', 'documents_read', 'documents_write'
  )
order by 1;

-- 9) Comparar com as contagens do pre-deploy (nao deve haver reducao)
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
union all select 'product_proposals', count(*) from public.product_proposals
union all select 'product_proposal_events', count(*) from public.product_proposal_events
order by 1;

-- 9.1) Modulo de cupons preservado apos as migrations
select
  (select count(*) from public.coupon_admins) as coupon_admins,
  (select count(*) from public.coupons) as coupons,
  (select count(*) from public.coupon_redemptions) as coupon_redemptions,
  (select count(*) from public.plans where slug = 'coupon') as coupon_plan,
  (select count(*) from public.plans where slug = 'coupon' and active = true) as coupon_plan_visivel,
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = 'redeem_coupon') as redeem_coupon_fn,
  (select count(*) from information_schema.tables where table_schema = 'public' and table_name in ('coupon_admins','coupons','coupon_redemptions')) as coupon_tables;

select jobname, schedule from cron.job where jobname in ('halmex-expire-coupons', 'halmex-expire-subscriptions', 'brique-radar-scheduler-5m') order by jobname;

-- 10) VIp: garantia de que a funcao voltou a exigir producao
select pg_get_functiondef('public.vip_suppliers_has_access()'::regprocedure) ilike '%production%' as vip_exige_producao;

-- 11) Smoke funcional (executar autenticado como usuario de teste, via app):
--   - login, produtos, vendas (create_sale), fiado, radar, IA, IMEI
--   - produtos da loja ativa com assinatura vigente continuam editaveis
--   - checkout InfinitePay: criar link, pagar em sandbox/homolog e confirmar
--   - negociacao: enviar proposta, contraproposta, aceitar/recusar/cancelar
--   - upload de foto de produto oferecido em proposals/<uid>/
--   - notificacoes PROPOSAL com deep link /propostas/<id>
-- 12) Verificacao da integracao pos-deploy (negociacao/seguranca/cupons/040000)
select
  (select count(*) from information_schema.tables where table_schema='public' and table_name in ('product_proposals','product_proposal_events')) as negotiation_tables,
  (select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in ('submit_product_proposal','respond_product_proposal','counter_product_proposal','cancel_product_proposal','validate_product_proposal_offer')) as negotiation_fns,
  (select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in ('store_access_allowed','session_has_active_subscription','activate_trial_account')) as access_fns,
  (select pg_get_function_result('public.marketplace_feed(integer,integer)'::regprocedure) like '%negotiation_mode%') as feed_has_negotiation,
  (select pg_get_function_result('public.marketplace_feed(integer,integer)'::regprocedure) like '%image_urls%') as feed_has_image_urls,
  (select count(*) from pg_policies where schemaname='public' and tablename in ('sales','sale_items','financial_transactions','inventory_movements') and policyname like '%_write') as direct_write_policies_removed,
  (select count(*) from pg_policies where schemaname='public' and tablename='marketplace_listings' and policyname='marketplace_listings_write') as marketplace_write_policy,
  (select count(*) from pg_policies where schemaname='public' and tablename='notifications' and policyname='notifications_update') as notifications_update_policy,
  (select count(*) from pg_policies where schemaname='public' and tablename='notifications' and policyname='notifications_write') as notifications_write_policy,
  (select count(*) from pg_policies where schemaname='storage' and tablename='objects' and policyname='product_images_write' and coalesce(with_check,'')||coalesce(qual,'') like '%proposals%') as proposal_storage_policy,
  (select count(*) from pg_trigger where tgrelid='public.academy_reviews'::regclass and tgname='protect_academy_review_fields') as review_trigger,
  (select count(*) from information_schema.columns where table_schema='public' and table_name='pending_signups' and column_name='password_token') as password_token_col;

-- 13) RLS aplicada nas tabelas de hardening
select tablename, policyname, cmd, roles
from pg_policies
where schemaname='public'
  and tablename in ('sales','sale_items','financial_transactions','inventory_movements','notifications','marketplace_listings')
order by tablename, policyname;
