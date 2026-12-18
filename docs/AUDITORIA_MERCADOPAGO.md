# Auditoria — Mercado Pago (Checkout Pro)

Data: 13/11/2026
Escopo: integração de pagamento de teste, revisão do fluxo de assinaturas e validação no emulador.

> As seções 1 a 8 são o registro histórico de 13/11/2026 (sandbox). O estado
> atual de produção, as correções e o deploy de 22/11/2026 estão na seção 0.

---

## 0. Auditoria de produção — 22/11/2026

Escopo: validar o fluxo completo com credenciais de produção, confirmar que a
assinatura chega corretamente e reforçar a segurança das chaves.

### 0.1 Situação encontrada

- O token de produção informado foi validado diretamente na API do Mercado Pago
  (`GET /users/me`): conta `2208450235`, site `MLB`, produção. Nenhum valor do
  token foi gravado no repositório, no app, no site ou em logs persistentes.
- A função `mercadopago-checkout` já está publicada e respondeu
  `environment=production` em um checkout real de teste. A preference foi criada
  na conta de produção com `amount=29.99`, `statement_descriptor=HALMEX`,
  `external_reference`/`metadata` da sessão e `notification_url` assinada por
  token de URL.
- A função `mercadopago-webhook` está publicada e rejeita chamadas sem token
  (`401 Token do webhook invalido`), aceitando somente o token configurado nos
  secrets do Supabase. O fallback por token de URL está ativo porque
  `MERCADOPAGO_WEBHOOK_SECRET` ainda não está configurado no painel do Mercado
  Pago.
- Planos conferidos no banco: `mensal` (R$ 29,99 / 1 mês), `trimestral`
  (R$ 79,90 / 3 meses) e `anual` (R$ 239,90 / 12 meses), todos com
  `checkout_provider=mercadopago`. O plano `trial` está inativo.
- Teste de checkout de produção realizado com um usuário descartável
  `audit.pagamento.1795360076@example.com` e loja `auditoria-pagamento`. A
  sessão `00882f03-134b-4223-afd0-354be9487b06` ficou pendente (sem pagamento).
  Reutilização da sessão pendente retornou `reused=true`; a verificação
  retornou `found=false`/`pending`, como esperado sem pagamento.
- O primeiro PAT do Supabase informado retornou **HTTP 401** no Management API.
  Um novo PAT válido foi fornecido e usado para aplicar as migrations, publicar
  as funções e ajustar os secrets. O deploy foi concluído com sucesso.
- As funções `mercadopago-checkout` (v31), `mercadopago-webhook` (v31) e
  `admin-api` (v42) estão **ACTIVE** em produção, com `verify_jwt` true/true/
  false respectivamente. A migration de expiração criou o job
  `halmex-expire-subscriptions`; a primeira execução automática às 15:45 UTC
  retornou `succeeded`.

### 0.2 Correções aplicadas no código

1. **Ambiente do Mercado Pago inferido pelo token** (`_shared/mercadopago.ts`).
   Tokens `TEST-` sempre rodam em sandbox e tokens `APP_USR-` sempre rodam em
   produção. Se `MERCADOPAGO_ENV` divergir do token, o runtime usa o tipo real
   do token e registra aviso; `assertMercadoPagoEnvironment` falha de forma
   explícita em qualquer divergência. Isso impede o cenário grave de um token
   live ser tratado como sandbox (pagamento aprovado seria ignorado).
2. **Checkout e verificação filtram o ambiente** (`mercadopago-checkout`).
   Sessões e compras pendentes de VIP agora são buscadas por `provider` e
   `environment`, evitando reutilizar ou verificar registros de sandbox em
   produção.
3. **Expiração de assinaturas** (`20261122000000_subscription_expiry.sql`).
   O MVP cobra por ciclo (sem preapproval). Agora um job `pg_cron` a cada 15
   minutos marca como `expired` assinaturas com `current_period_end` vencido,
   e o app passou a considerar `current_period_end` em `Subscription.isActive`.
   Sem isso o cliente mantinha o plano para sempre após o vencimento.
4. **Teste de vazamento de chaves** (`test/payment_secrets_test.dart`).
   O CI local falha se `lib/` ou `web/` contiverem padrões de token live,
   PAT do Supabase, `service_role`, `sb_secret_` ou JWT de service role.
5. **Documentação de ambiente** (`.env.example`): incluído
   `MERCADOPAGO_WEBHOOK_URL_TOKEN` e explicação da detecção automática de
   ambiente pelo prefixo do token.
6. **CRÍTICO — escalada de privilégio em `profiles`**
   (`20261122001000_profile_privilege_hardening.sql`). A policy original
   permitia que qualquer usuário autenticado atualizasse o próprio registro
   inteiro, inclusive `is_platform_admin=true`. O teste controlado confirmou a
   falha antes da correção e reverteu o valor imediatamente. Depois da
   migration, o mesmo teste passou a retornar **403** (`42501 not allowed to
   change protected profile fields`). O novo trigger bloqueia alterações de
   `is_platform_admin`, `role` e `email` por usuários comuns (service
   role/admin continuam podendo) e a policy de insert exige
   `is_platform_admin=false`. Também protege `stores.plan_slug`, `plan_name` e
   `owner_id` contra alteração direta pelo dono da loja; o caminho service role
   foi testado e continua liberando a ativação de assinatura.
7. **Robustez do webhook e do retorno web**. O token da URL agora é extraído
   mesmo se o Mercado Pago anexar `?data.id=...` depois do `?token=...`
   (`extractUrlToken`). O `checkout-return.html` não trata mais status
   desconhecido como sucesso: desconhecido/pendente vai para `pending` e
   rejeitado/cancelado vai para `failure`.
8. **Status de integração no admin**. O painel passa a mostrar o webhook do
   Mercado Pago como configurado quando existe o secret HMAC **ou** o token de
   URL, e o ambiente exibido é o ambiente real inferido do token.

### 0.3 Chaves e exposição

- `MERCADOPAGO_ACCESS_TOKEN`, `MERCADOPAGO_PUBLIC_KEY`,
  `MERCADOPAGO_WEBHOOK_SECRET`, `MERCADOPAGO_WEBHOOK_URL_TOKEN` e
  `SUPABASE_SERVICE_ROLE_KEY` devem existir **somente** nos secrets das Edge
  Functions. Nenhum deles é lido pelo Flutter (`AppConfig` só expõe URL e anon
  key públicas).
- `.env` local contém apenas configuração pública (`SUPABASE_URL`,
  `SUPABASE_ANON_KEY`, `APP_ENV`, marca, URLs). `.env*` está no `.gitignore` e
  o histórico do Git não contém `APP_USR`, `sbp_` ou `MERCADOPAGO_ACCESS_TOKEN`
  com valor real.
- A public key de produção **não é necessária** para o Checkout Pro e não foi
  colocada no app. Ela pode permanecer como secret para uso futuro de Checkout
  Bricks.
- O arquivo local `.env.audit` contém e-mail/senha de auditoria em texto puro
  (a senha atual não autenticou). Ele está no `.gitignore`, mas deve ser
  removido/rotacionado e nunca deve ser copiado para builds ou pacotes.
- O token de URL do webhook foi **rotacionado** após a auditoria: o valor
  antigo passou a retornar `401` e o novo (somente no secret) retornou
  `payment_not_found`. Novos checkouts já usam o token novo.
- Recomendação: rotacionar o access token de produção do Mercado Pago e o PAT
  que foram enviados por chat depois de concluir a validação, pois mensagens e
  logs de ferramentas podem reter o valor. A troca deve ser feita primeiro nos
  secrets do Supabase, sem tocar no app.

### 0.4 Evidências de teste desta rodada

| Verificação | Resultado |
|---|---|
| `GET /users/me` com token de produção | Conta `2208450235` / `MLB` autenticada |
| Checkout público sem JWT | `401 Entre novamente para pagar.` |
| Webhook sem token de URL | `401 Token do webhook invalido` |
| Webhook com token errado | `401 Token do webhook invalido` |
| Webhook com token correto + pagamento inexistente | `200 payment_not_found` |
| Checkout de produção (plano mensal) | `environment=production`, `init_point` live, R$ 29,99 |
| Metadados da preference | `session_id`, `store_id`, `plan_id`, `HALMEX`, token de webhook |
| Reuso de sessão pendente | `reused=true`, mesma sessão |
| Verificação sem pagamento | `found=false`, `pending` |
| Plano `trial` no checkout | `409 Plano inativo` |
| Checkout de curso pago via `academy-api` (bypass de simulação) | `400 Checkout online ainda nao habilitado` (simulação bloqueada) |
| Escalada de privilégio em `profiles` | `PATCH is_platform_admin=true` retornou 200 (falha confirmada) e foi revertido no mesmo teste |
| `node --test mercadopago_test.ts` | 18 testes passando |
| `flutter analyze` | 0 erros / 0 warnings; 18 infos pré-existentes |
| `flutter test` | 46 testes passando |
| Deploy das Edge Functions | checkout v31, webhook v31, admin-api v42 — `ACTIVE` |
| Escalada de privilégio após a migration | `PATCH is_platform_admin=true` retornou **403** |
| Trigger de `stores` com service role | `activate_subscription` executou em transação de teste |
| Job `halmex-expire-subscriptions` | Primeira execução automática `succeeded`; 26 assinaturas expiradas |
| `admin-api integrations.status` | Mercado Pago e webhook configurados, ambiente `production` |
| `admin-api integrations.set_secret` | `{"ok":true}` após corrigir `ADMIN_MANAGEMENT_TOKEN` |
| Rotação do token de URL do webhook | token antigo `401`; token novo `payment_not_found` |
| Checkout final após rotação/secrets | `environment=production`, preferência live, verificação `pending` |
| Migrations antigas faltantes | storefront, radar limits e telegram aplicadas |
| Baseline do histórico | 26 versões em `supabase_migrations.schema_migrations` |
| Revisão das funções `infinitepay-*` | app separado "BOM PA POXA"; não alteradas |
| Limpeza dos usuários de auditoria | 0 usuários `audit.*` restantes; 0 lojas/sessões de auditoria |

### 0.5 Pendências restantes

1. **Recomendado**: configurar `MERCADOPAGO_WEBHOOK_SECRET` no painel de
   Webhooks do Mercado Pago e repetir o mesmo valor nos secrets do Supabase.
   Isso exige acesso ao painel do Mercado Pago; o fallback por token de URL
   continua ativo e funcional.
2. Fazer um pagamento real de baixo valor e reembolsar para validar o ciclo
   completo em produção (webhook + ativação + reembolso). Exige um portador
   real/cartão; o checkout, a verificação, a ativação por RPC e o rollback
   foram validados, mas nenhuma cobrança real foi executada.
3. Rotacionar o access token de produção do Mercado Pago e o PAT do Supabase
   que foram enviados por chat. Exige os painéis do Mercado Pago e do Supabase.
   Se rotacionar o PAT, atualizar também `ADMIN_MANAGEMENT_TOKEN`. O token de
   URL do webhook já foi rotacionado nesta auditoria.
4. As funções `infinitepay-*` foram revisadas: pertencem a outro app
   ("BOM PA POXA") que compartilha este projeto Supabase (`cardapio_exemplo_*`).
   Não foram removidas para não quebrar esse app. Recomenda-se separar os
   projetos ou remover a integração se ela estiver descontinuada.
5. Implementar preapproval/assinatura recorrente se a cobrança automática for
   necessária; o modelo atual é pagamento por ciclo.

### 0.5.1 Itens concluídos após a primeira versão deste relatório

- Histórico de migrations baselined em `supabase_migrations.schema_migrations`
  com as 26 versões do repositório. Antes disso, foram aplicadas as três
  migrations que estavam faltando: `20261108000000_public_storefront_security`,
  `20261108001000_radar_plan_limits` e
  `20261108002000_telegram_notifications`, além da correção local de
  `20261112001000_academy_functions`.
- Token de URL do webhook rotacionado e validado.
- Secrets `MERCADOPAGO_ENV=production` e `ADMIN_MANAGEMENT_TOKEN` atualizados.
- Dados de auditoria limpos.

### 0.6 Riscos residuais

- **Médio**: sem `MERCADOPAGO_WEBHOOK_SECRET`, a autenticação do webhook usa o
  token de URL (funciona, porém é mais fraco que HMAC e aparece na URL).
- **Médio**: nenhuma cobrança real de produção foi executada nesta auditoria;
  o ciclo aprovação → webhook → ativação foi validado em sandbox e por teste
  transacional da RPC, mas não com dinheiro real.
- **Médio**: não há cobrança recorrente automática (preapproval). O acesso
  expira ao fim do ciclo e o cliente precisa pagar novamente.
- **Médio**: não há conciliação agendada de pagamentos pendentes; o webhook e o
  botão "Verificar pagamento" cobrem o fluxo principal.
- **Médio**: o projeto Supabase é compartilhado com outro app
  ("BOM PA POXA") que mantém as funções `infinitepay-*` e tabelas
  `cardapio_exemplo_*`. Elas não são usadas pelo HALMEX e foram deixadas
  intactas; idealmente os projetos devem ser separados.
- **Médio**: `ADMIN_MANAGEMENT_TOKEN` guarda um PAT do Supabase; a rotação desse
  PAT exige atualizar o secret para o painel admin não perder a gravação de
  secrets.
- **Baixo**: o rate limit do checkout é por loja/usuário, não por IP.

### 0.7 Deploy executado (22/11/2026, ~15:40 UTC)

- Migrations aplicadas via Management API (`POST /v1/projects/<ref>/database/query`):
  `20261122001000_profile_privilege_hardening.sql` e
  `20261122000000_subscription_expiry.sql`.
- Na conferência final, três migrations antigas estavam faltando e foram
  aplicadas: `20261108000000_public_storefront_security.sql`,
  `20261108001000_radar_plan_limits.sql` e
  `20261108002000_telegram_notifications.sql`. A correção local de
  `20261112001000_academy_functions.sql` também foi aplicada.
- O histórico foi baselined em `supabase_migrations.schema_migrations` com as
  **26 versões** do repositório (`created_by = manual-baseline-2026-11-22`).
- As funções `infinitepay-*` foram baixadas e revisadas; pertencem ao app
  "BOM PA POXA" e foram deixadas intactas.
- Funções publicadas com Supabase CLI 3.2.0 e PAT novo:
  ```powershell
  npx supabase@latest functions deploy mercadopago-checkout --remote=tbckigurtfwpgnuhrapr --yes
  npx supabase@latest functions deploy mercadopago-webhook --remote=tbckigurtfwpgnuhrapr --no-verify-jwt --yes
  npx supabase@latest functions deploy admin-api --remote=tbckigurtfwpgnuhrapr --yes
  ```
- Secrets confirmados por nome: `MERCADOPAGO_ACCESS_TOKEN`,
  `MERCADOPAGO_PUBLIC_KEY`, `MERCADOPAGO_WEBHOOK_URL_TOKEN`,
  `MERCADOPAGO_ENV` e `ADMIN_MANAGEMENT_TOKEN`. `MERCADOPAGO_WEBHOOK_SECRET`
  continua ausente (fallback por token de URL ativo).
- `ADMIN_MANAGEMENT_TOKEN` foi atualizado para o PAT novo e
  `MERCADOPAGO_ENV=production` foi gravado; o painel admin voltou a conseguir
  gravar secrets (`{"ok":true}`).
- `MERCADOPAGO_WEBHOOK_URL_TOKEN` foi rotacionado; o token antigo retornou
  `401` e o novo respondeu `payment_not_found`. O valor novo não foi exposto no
  repositório nem no app.
- Usuários/lojas/sessões de auditoria foram removidos; não restam registros
  `audit.*`. Sessões de checkout antigas já estavam `expired`/`refunded`.

---

## 1. Resumo executivo

A integração do Mercado Pago foi implementada com Checkout Pro, mantendo a Kiwify como legado. O servidor cria a preference, valida o pagamento na API do Mercado Pago e libera a assinatura apenas quando o pagamento é aprovado. O sandbox só libera acesso para a loja definida em `MERCADOPAGO_TEST_STORE_ID`.

Status do código: **aprovado** em análise estática, testes automatizados, build web, APK e emulador.
Status do deploy: **aplicado** no projeto Supabase (migration, funções e secrets). O token live foi removido e substituído pelo token de teste da aplicação.
Status do E2E: **concluído em sandbox**. Pagamento aprovado (`live_mode=false`), webhook ativou a assinatura, app exibiu “Plano Mensal ativo”, reenvio do webhook foi idempotente e o reembolso cancelou a assinatura.

## 2. Credenciais e segurança

- O access token enviado inicialmente era **live/produção**: a API respondeu `Unauthorized use of live credentials` ao tentar pagar com cartão de teste.
- O `test_access_token` correto foi obtido em `GET /applications/{id}` e configurado no Supabase como `MERCADOPAGO_ACCESS_TOKEN` (`TEST-...`). O token live foi removido.
- O token de teste fica somente nos secrets do Supabase; nunca no Flutter, APK, Git ou logs.
- A public key de produção não serve para cartões sandbox. Para a API de cartões, use `POST /v1/card_tokens` com `Authorization: Bearer TEST-...`; o token gerado retorna `live_mode=false`.
- A conta `TESTUSER...` é compradora no checkout, não login do app. O código de 6 dígitos é sensível e não deve ser salvo no repositório.
- `MERCADOPAGO_WEBHOOK_SECRET` ainda não foi configurado. Em teste o webhook aceita evento sem assinatura; em produção falha fechado sem o secret.
- O token live e o PAT do Supabase foram expostos na conversa e devem ser rotacionados.

## 3. O que foi implementado

### Banco

- `plans.checkout_provider` (`kiwify`, `mercadopago`, `manual`).
- `payments`: `external_reference`, `preference_id`, `payment_method`, `environment`, `livemode`, `updated_at`.
- Unicidade trocada de `provider_order_id` para `(provider, provider_order_id)`.
- Nova `checkout_sessions` com RLS de leitura por loja/admin e escrita apenas via service role.
- Índices para sessões, referência e ambiente.

### Edge Functions

- `mercadopago-checkout` (JWT obrigatório):
  - valida usuário, loja, plano ativo, provedor e preço;
  - aplica rate limit de sessões por loja;
  - cria `checkout_sessions` e preference;
  - retorna `init_point`/`sandbox_init_point`;
  - usa `PUBLIC_APP_URL/checkout-return.html` como retorno.
- `mercadopago-webhook` (público):
  - valida `x-signature` (HMAC-SHA256);
  - consulta o pagamento na API (não confia no payload);
  - deduplica por pagamento + status + atualização;
  - valida valor, moeda, live mode e loja de teste;
  - ativa assinatura, vincula pagamento, registra ambiente;
  - trata reembolso/chargeback e cancela a assinatura vinculada.
- `_shared/mercadopago.ts`: cliente da API, assinatura, URLs de retorno, datas e centavos.
- Testes Deno/Node para HMAC, manifesto, adulteração, URLs, valores e datas.

### Flutter

- `Plan`: `checkoutProvider`, `usesMercadoPago`, `hasLegacyCheckout`.
- `CheckoutSession`: seleção de URL sandbox/produção.
- `PaymentRepository`: invoca a função, valida HTTPS e traduz erros.
- `startPlanCheckout`: autenticação, loading, abertura externa, diálogo de retorno e “Verificar pagamento”.
- Páginas pública e autenticada de planos com botão “Pagar com Mercado Pago”.
- Banner de retorno em `/assinatura?checkout=...`.
- Retorno web estático em `web/checkout-return.html`.

### Admin

- Seletor de provedor no plano.
- Badge do provedor na lista de planos.
- Status do Mercado Pago em Integrações (checkout, webhook, sandbox e ambiente).
- Secrets write-only do Mercado Pago.
- Filtro por provedor e status, badge de sandbox e colunas de ambiente/método.
- Reembolso Mercado Pago via API com cancelamento da assinatura.

### Correções de auditoria no legado Kiwify

- `onConflict` atualizado para `(provider, provider_order_id)` após a nova unicidade.
- `paid_at` preservado entre eventos.
- Plano resolvido por `kiwify_offer_id` ou `metadata.plan_slug`; evento sem plano é ignorado.
- `subscription_id` vinculado ao pagamento.
- Reembolso/cancelamento prioriza a assinatura vinculada.
- `environment` e `livemode` gravados.

## 4. Evidências de teste

| Verificação | Resultado |
|---|---|
| `flutter analyze` | Sem erros/warnings novos; restam apenas 18 infos pré-existentes em outros módulos |
| `flutter test` | Todos os testes passando (42 no momento, incluindo o módulo VIP fora do escopo de pagamentos) |
| `node --test mercadopago_test.ts` | 12 testes passando |
| `deno test mercadopago_test.ts` | 12 testes passando |
| `deno check` das funções | Sem erros de tipo |
| `flutter build web --release` | Build concluído; `checkout-return.html` presente |
| `flutter build apk --debug` | APK instalado no emulador Pixel 8 (API 31) |
| Emulador Pixel 8 (API 31) | App autenticou, dashboard, drawer e `/assinatura` renderizaram sem erro |
| Emulador: botão Mercado Pago | Plano Mensal exibiu o botão; app criou a preference e abriu o sandbox no Chrome |
| Sandbox no emulador | Página “Plano Mensal R$ 29,99”, seleção de cartão/boleto e login do `TESTUSER...` funcionaram |
| Webhook implantado (assinatura) | `x-signature` válida → 200 `payment_not_found`; inválida → 401 |
| Webhook implantado (sem secret) | Teste em `MERCADOPAGO_ENV=test` aceita evento sem assinatura e registra aviso |
| Retorno web | `checkout-return.html?status=success` redirecionou para `#/assinatura?checkout=success` |
| Pagamento sandbox | **Aprovado**: `payment_id=1355341233`, `live_mode=false`, R$ 29,99 |
| Webhook de ativação | `payments` aprovado, `checkout_sessions` aprovada e `subscriptions` ativa com `provider=mercadopago` |
| Vínculo pagamento/assinatura | `payments.subscription_id` preenchido e período até 16/12/2026 |
| App após pagamento | “ASSINATURA ATIVA — Plano Mensal ativo — Vence em 16/12/2026” |
| Idempotência | Reenvio do webhook retornou `duplicate:true`; nenhum pagamento/assinatura duplicado |
| Reembolso | `refund approved`; `payments.status=refunded`, `subscriptions.status=canceled` e sessão `refunded` |
| App após reembolso | “SEM ASSINATURA ATIVA”, confirmando a atualização após o cancelamento |
| Emulador fresh (`Pixel_8_Fresh`) | Instalação limpa, login com usuário isolado “Sandbox Fresh” e dashboard zerado |
| Checkout no fresh | Botão Mercado Pago criou nova preference e abriu `sandbox.mercadopago.com.br` com “Plano Mensal R$ 29,99” |
| Menu do usuário | Contexto do bottom sheet corrigido e conteúdo rolável; erro de widget desativado não reapareceu |
| Gate sandbox multi-loja | `MERCADOPAGO_TEST_STORE_ID` aceita lista separada por vírgula; webhook publicado com a mudança |

Capturas: `docs/auditoria/mp-plan-button.png`, `docs/auditoria/mp-sandbox-checkout.png`, `docs/auditoria/mp-assinatura-ativa.png`, `docs/auditoria/mp-assinatura-cancelada.png`, `docs/auditoria/mp-fresh-usuario.png`, `docs/auditoria/mp-fresh-sandbox.png` e `docs/auditoria/mp-live-credential-error.png`.

## 4.1 Teste no emulador fresh

Foi criado um usuário temporário `sandbox@brique.com` e uma loja isolada `Sandbox Fresh` para o teste:

- O app foi instalado do zero no AVD `Pixel_8_Fresh`.
- Login, dashboard e navegação de assinatura funcionaram sem dados antigos.
- O plano Mensal exibiu “Pagar com Mercado Pago” e abriu o checkout sandbox com uma nova preference.
- O pagamento não foi repetido nessa loja porque o test user do Mercado Pago ainda estava com o limite sandbox pós-reembolso (`error_pricing`). O ciclo completo de pagamento/ativação/reembolso já havia sido validado na loja original.
- O usuário/loja temporários foram removidos após o teste e `MERCADOPAGO_TEST_STORE_ID` foi restaurado para a loja principal de teste.

## 5. Diagnóstico e solução das credenciais

O access token enviado era live. Evidências:

- `POST /v1/payments` retornou `401 Unauthorized use of live credentials` com cartão de teste.
- O checkout sandbox abria e o login do usuário de teste funcionava, mas o cartão era recusado.

Solução aplicada:

- `GET /applications/5522559566985092` revelou o `test_access_token` (`TEST-...`), que foi configurado no Supabase.
- O cartão de teste API deve ser criado com `POST /v1/card_tokens` usando `Authorization: Bearer TEST-...` (sem public key). O retorno traz `live_mode=false`.
- O cartão Mastercard `5031 4332 1540 6351` (CVV 123, 11/30, titular APRO) foi aprovado.
- O cartão Visa `4235 6477 2802 0553` retorna `luhn_validation=false` e não deve ser usado.
- Após o reembolso, novas tentativas de pagamento retornaram `error_pricing` (10107), provavelmente limite/ saldo do usuário de teste sandbox. O ciclo completo já foi validado antes do reembolso.

## 6. Pendências e próximos passos

> Nota: esta seção é histórica (auditoria de 13/11/2026). O estado atual de
> produção e as pendências vigentes estão na seção 0.

1. Configurar `MERCADOPAGO_WEBHOOK_SECRET` no painel de Webhooks e no Supabase antes de produção.
2. Rotacionar o access token live e o PAT do Supabase expostos na conversa.
3. Baselinar o histórico de migrations (`supabase migration repair`), pois `supabase_migrations.schema_migrations` não existia e a migration nova foi aplicada via SQL.
4. Para produção, trocar o token de teste pelo token live e validar `live_mode=true`; remover ou revisar `MERCADOPAGO_TEST_STORE_ID`.
5. O teste do reembolso deixou a loja de teste sem assinatura ativa. Para vê-la ativa novamente, faça outro pagamento sandbox quando o limite do usuário de teste permitir ou use um novo test user.
6. O plano `mensal` está como `mercadopago` e o token de teste está configurado; a loja de teste é `6cfe4aee-1824-4efd-ba69-05b1f5aec954`.

## 7. Riscos residuais

- **Alto**: token live e PAT do Supabase expostos na conversa; rotacionar antes de produção.
- **Médio**: token de teste permanece nos secrets do Supabase; é sandbox, mas deve ser removido/trocado no lançamento.
- **Médio**: Kiwify continua sem validação de assinatura por HMAC-SHA256 (usa SHA-1) e sem sandbox; é legado.
- **Médio**: não há conciliação agendada de pagamentos pendentes; o botão “Verificar pagamento” e o webhook cobrem o fluxo principal.
- **Médio**: não há assinatura recorrente automática (preapproval); o MVP cobra por ciclo.
- **Baixo**: o usuário de teste sandbox passou a retornar `error_pricing` após o reembolso; use um novo test user/reset de saldo para novos testes.
- **Baixo**: Pix no sandbox pode não estar disponível para todos os usuários de teste.
- **Baixo**: rate limit do checkout é por loja, não por IP.
- **Baixo**: o retorno no mobile abre a versão web; o usuário volta ao app e usa “Verificar pagamento”.

## 8. Recomendações

1. Rotacionar o token live e o PAT; manter o token de teste no Supabase apenas enquanto o ambiente for sandbox.
2. Ativar o secret de webhook antes de habilitar planos reais.
3. Configurar um job de conciliação para pagamentos pendentes com mais de 30 minutos.
4. Implementar preapproval quando a recorrência automática for necessária.
5. Revisar as taxas do Mercado Pago e o prazo de repasse no painel antes do lançamento.
6. Para um novo teste após o reembolso, usar um test user novo ou resetar o limite sandbox no painel.
