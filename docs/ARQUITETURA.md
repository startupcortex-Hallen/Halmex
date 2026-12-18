# Arquitetura

## Visão geral

```
Flutter (Android, iOS, Web/PWA)
  ├── Riverpod (estado)
  ├── go_router (navegação)
  ├── Drift/SQLite (offline, planejado)
  ├── Design system white-label
  └── Supabase SDK
        ├── Auth
        ├── Postgres + RLS
        ├── Storage
        ├── Realtime
        └── Edge Functions
              ├── ai-assistant (Gemini + fallback)
              ├── ai-ad-copy (Gemini + fallback)
              ├── imei-validate (Infosimples + fallback)
              ├── kiwify-webhook
              ├── mercadopago-checkout
              ├── mercadopago-webhook
              ├── telegram-notify
              └── radar-import
```

## Frontend

- Feature-first: `lib/features/<modulo>/{data,domain,presentation}`.
- `lib/core`: configuração, tema, modelos, providers, repositórios, router e utilitários.
- `lib/shared`: componentes reutilizáveis.
- Estado: Riverpod (`StateNotifier` para auth, `FutureProvider` para dados).
- Navegação: `go_router` com `ShellRoute` para o app autenticado.
- Responsividade:
  - mobile: drawer, cards, bottom sheets;
  - tablet/desktop: sidebar fixa, tabelas e grids.
- Tema: tokens escuros/claro inspirados no original; primária configurável.
- Acessibilidade: Semantics, áreas de toque 44/48, contraste, escala de texto.
- White-label: `AppConfig.brandName`, `BRAND_PRIMARY_COLOR` e widget de logo próprio.

## Backend

- Supabase Postgres com RLS por loja.
- Funções `security definer` para operações atômicas:
  - `bootstrap_store`
  - `dashboard_stats`
  - `create_sale`
  - `register_fiado_payment`
  - `consume_quota`
  - `my_usage`
  - `activate_subscription`
- Edge Functions para integrações e segredos.
- Storage buckets:
  - `product-images` (público)
  - `store-assets` (público)
  - `documents` (privado)
- Realtime nas tabelas de produtos, vendas, fiados, OS, notificações e oportunidades.

## IA

- Provedor principal: Gemini free tier (`GEMINI_API_KEY`).
- Modelo configurável (`GEMINI_MODEL`, padrão `gemini-2.0-flash`).
- Fallback local determinístico quando não há chave ou a chamada falha.
- DeepSeek é adaptador opcional, não obrigatório.
- Chamadas somente no backend; o Flutter nunca recebe a chave.
- Cotas via `consume_quota` antes da chamada.
- Uso registrado em `ai_usage`.

## Pagamentos

- Provedor por plano (`plans.checkout_provider`): Mercado Pago Checkout Pro ou Kiwify.
- Mercado Pago: `mercadopago-checkout` cria a preference; `mercadopago-webhook` valida `x-signature`, consulta o pagamento na API e ativa a assinatura.
- Kiwify: checkout externo + webhook HMAC-SHA1.
- Idempotência por `provider + event_id`; valores e moeda são validados no servidor.
- Ativação/cancelamento via RPC `activate_subscription`; pagamento fica vinculado à assinatura.
- Sandbox do Mercado Pago restrito a `MERCADOPAGO_TEST_STORE_ID`; `payments.environment` separa teste de produção.
- Links de checkout do original não são reutilizados.

## Offline (planejado)

- Drift/SQLite com tabelas espelhadas.
- Outbox com `client_mutation_id` UUID.
- Pull/push por `updated_at`.
- Conflitos:
  - last-write-wins para cadastros;
  - servidor autoritativo para estoque, vendas, fiado e pagamentos.
- Sincronização automática ao reconectar e manual sob demanda.
- Testes de perda de conexão, replay e duplicidade.

## Segurança

- RLS em todas as tabelas privadas.
- RBAC por loja e admin de plataforma.
- Funções atômicas para evitar race conditions.
- Validação de entrada no cliente e no servidor.
- Rate limiting por cota; evolução para tabela `rate_limits`.
- Logs de auditoria.
- Segredos em `.env`/Supabase Secrets, nunca no Git.
- Nenhuma `service_role` no Flutter.

## Build e deploy

- Android: `flutter build appbundle`.
- Web: `flutter build web --release`.
- iOS: pendente de macOS/CI.
- Web PWA: manifest e service worker.
- CI recomendado: GitHub Actions com `flutter analyze`, `flutter test`, build web e Android.
