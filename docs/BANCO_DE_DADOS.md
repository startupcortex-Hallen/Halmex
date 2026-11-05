# Banco de Dados

Projeto Supabase: `tbckigurtfwpgnuhrapr`  
Migration principal: `supabase/migrations/20261104000000_initial_schema.sql`

## Grupos de tabelas

### Tenancy
- `profiles`
- `stores`
- `store_members`
- `plans`
- `subscriptions`
- `payments`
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
- `opportunities`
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
