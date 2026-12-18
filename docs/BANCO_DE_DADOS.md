# Banco de Dados

Projeto Supabase: `tbckigurtfwpgnuhrapr`  
Migration principal: `supabase/migrations/20261104000000_initial_schema.sql`

## Atualizações de 05/11/2026

Migrations adicionais aplicadas:

- `20261105000000_security_core_fixes.sql`: policies de Storage por loja, `extra_cost_cents`, idempotência de venda, `business_goals`, `create_sale` com data/custo server-side e `dashboard_stats` atualizado.
- `20261105001000_marketplace_real.sql`: termos, feed entre lojas, publicação e limite de anúncios.
- `20261105002000_restrict_rpc.sql`: ativação de assinatura restrita ao service role.
- `20261105003000_product_parity.sql`: local, gastos extras, galeria de URLs, campos específicos e detalhes internos.
- `20261105004000_store_parity.sql`: endereço, tema/cores, título/bio, sync e `store_photos`.
- `20261105005000_import_opportunity.sql`: RPC para importar oportunidade como produto.
- `20261105006000_ai_quota_split.sql`: cotas separadas de IA (`ai_chat`, `ai_ads`) e `my_usage` atualizado.
- `20261105007000_notification_prefs.sql`: preferências de push/Telegram/e-mail/WhatsApp.
- `20261105008000_admin_platform.sql`: RPC `admin_overview`, índices e base do modo admin.
- `20261105009000_radar_complete.sql`: unicidade por busca, RPC idempotente `radar_upsert_opportunities` e índices do Radar.
- `20261105010000_radar_scheduler.sql`: função `run_radar_scheduler()` e job `brique-radar-scheduler-5m` no `pg_cron`.
- `20261105011000_facebook_marketplace_locations.sql`: cache `cidade/UF -> location_id` do Facebook Marketplace (service role).
- Edge Function `admin-api`: CRUD administrativo protegido por `is_platform_admin`, com service role no servidor e auditoria.
- Edge Function `radar-run`: coletor real do Enjoei (GraphQL), importacao de oportunidades e execucao manual por loja.
- Funcao `public.run_radar_scheduler()` + job `brique-radar-scheduler-5m` no `pg_cron`: verifica o Radar a cada 5 minutos via `pg_net`, respeitando a frequencia de cada busca (15/30/60/120 min) e ignorando buscas manuais. Usa o secret `radar_scheduler_secret` no vault.

Buckets reais: `product-images` e `store-assets` (públicos, 5 MB) e `documents` (privado, 20 MB). Escrita limitada ao `store_id` do primeiro segmento do caminho.

## Grupos de tabelas

### Tenancy
- `profiles`
- `stores`
- `store_members`
- `plans` (`checkout_provider`: kiwify, mercadopago ou manual)
- `subscriptions`
- `payments` (`environment`, `livemode`, `external_reference`, `preference_id`)
- `checkout_sessions` (sessão de checkout do Mercado Pago)
- `webhook_events`
- `usage_counters`
- `usage_events`

### Catálogo
- `products`
- `inventory_movements`

### Comercial
- `customers`
- `sales`
- `sale_items`
- `fiados`
- `fiado_installments`
- `financial_transactions`

### Serviços
- `service_orders`
- `warranties`
- `documents`

### Radar e marketplace
- `radar_searches`
- `search_runs`
- `opportunities` (upsert por `store_id, source, external_id`; dados reais do Enjoei)
- `marketplace_listings`

### IA, IMEI e comunicação
- `ai_generations`
- `ai_messages`
- `ai_usage`
- `imei_queries`
- `notifications`
- `notification_preferences`

### Crescimento e governança
- `referrals`
- `audit_logs`
- `app_settings`
- `rate_limits`

## Funções

| Função | Finalidade |
|---|---|
| `bootstrap_store` | Cria loja + membro + trial no primeiro acesso |
| `dashboard_stats` | Agrega métricas do dashboard |
| `create_sale` | Cria venda, itens, baixa estoque, fiado, garantia e financeiro atomicamente |
| `register_fiado_payment` | Aloca pagamento nas parcelas e atualiza o fiado |
| `consume_quota` | Consome cota com lock e validação de plano |
| `my_usage` | Retorna uso e limites do mês |
| `activate_subscription` | Ativa/renova assinatura via webhook |
| `current_store_ids` | IDs das lojas do usuário |
| `has_store_role` | Verifica papel do usuário na loja |
| `is_platform_admin` | Verifica admin de plataforma |
| `set_updated_at` | Trigger de atualização |
| `handle_new_user` | Cria perfil no signup |

## RLS

- Tabelas tenant: `store_id` + `has_store_role`.
- `products`: leitura pública quando loja pública e produto disponível.
- `stores`: leitura pública quando `is_public`.
- `plans`: leitura pública.
- `marketplace_listings`: leitura pública quando `PUBLISHED`.
- `profiles`: cada usuário vê/edita o próprio; admin vê todos.
- `notification_preferences`: somente o próprio usuário.
- `audit_logs`: somente admin.
- `webhook_events`, `payments`, `subscriptions`, `usage_counters`: escrita via service role/funções.
- `checkout_sessions`: leitura por membros da loja/admin; escrita somente via service role.
- `rate_limits`: sem acesso de cliente.

## Storage

| Bucket | Público | Uso |
|---|---|---|
| `product-images` | Sim | Fotos de produtos |
| `store-assets` | Sim | Logo e capa da loja |
| `documents` | Não | PDFs e documentos |

## Seeds

- `trial`, `mensal`, `trimestral`, `anual`.
- Limites em `plans.limits`.
- Checkout Kiwify deve ser preenchido pelo proprietário (`checkout_url` e `kiwify_offer_id`).

## Aplicação

1. Configure `SUPABASE_ACCESS_TOKEN` ou `SUPABASE_DB_URL`.
2. Rode a migration no SQL Editor ou via CLI.
3. Crie os secrets das Edge Functions.
4. Faça deploy das funções.
5. Crie o primeiro usuário e promova-o a admin:
   ```sql
   update public.profiles
   set is_platform_admin = true
   where email = 'seu-email@dominio.com';
   ```
