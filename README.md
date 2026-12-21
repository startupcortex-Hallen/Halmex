# HALMEX White-Label

Reconstrução funcional do HALMEX em Flutter + Supabase, com identidade white-label e foco em gestão de revenda, radar de oportunidades, IA, validação de IMEI, documentos e vitrine pública.

## Acesso online

- **Web:** https://halmex.app.br/
- **Manual do cliente:** [docs/MANUAL_CLIENTE.md](docs/MANUAL_CLIENTE.md)

## Status atual

> **08/11/2026:** terceira rodada concluída: vitrine pública com RPC segura, cache offline isolado por conta, link público com fallback de rota, reset de senha com deep link, limites do Radar no banco, fallback de IA/IMEI transparente e scripts de build atualizados. Itens que dependem de credenciais (Kiwify, FCM, Infosimples e Telegram) continuam bloqueados; veja `PLANO_IMPLEMENTACAO_HALMEX.md`.

- Frontend Flutter com Android, Web e iOS (estrutura).
- Design system fiel ao observado (tema escuro, primária `#2bcc7c`, Sora/Outfit/Geist Mono).
- Auth, dashboard, produtos, vendas, fiado, OS, garantias, documentos, relatórios, calculadora, IMEI, Radar, buscas, marketplace, minha loja, anúncios com IA, assinatura, configurações, admin e vitrine pública.
- Academy completa: catálogo, filtros, cursos gratuitos/pagos, detalhes, player HLS com progresso, materiais, quizzes, certificados verificáveis, checkout simulado e painel administrativo em `/admin/cursos`.
- Backend SQL com RLS, funções atômicas, seeds de planos e buckets de storage.
- Edge Functions: Gemini + fallback local, IMEI, Kiwify, Telegram e importação de Radar.
- `flutter analyze` sem erros; `flutter test` verde; `flutter build web` funcionando.

## Modo demonstração

Sem `SUPABASE_ANON_KEY`, o app roda em modo local de demonstração. Qualquer e-mail/senha entra e os dados ficam em memória. **Não use esse modo em produção.**

```powershell
flutter run -d chrome
```

## Configuração

1. Copie `.env.example` para `.env`.
2. Preencha:
   - `SUPABASE_ANON_KEY`
   - `PUBLIC_APP_URL` (URL pública usada para gerar o link da vitrine; em produção, `https://halmex.app.br/`)
   - `AUTH_REDIRECT_URL` (opcional; vazio usa a URL atual no Web e `briquepro://reset-password` no mobile)
   - `GEMINI_API_KEY` (opcional; sem ela o fallback local é usado)
   - `RAPIDAPI_KEY` (opcional; Radar OLX/Facebook no plano gratuito)
   - `KIWIFY_*` (quando tiver a conta)
   - `INFOSIMPLES_TOKEN` (opcional)
   - `TELEGRAM_*` (opcional)
3. Rode com os `dart-define`:

```powershell
.\scripts\run_web.ps1
```

O `scripts/prepare_dart_defines.ps1` gera `.dart_tool/dart_defines.json` com apenas as chaves públicas; use esse arquivo para rodar pelo Android Studio/VS Code sem cair no modo demo.

## Supabase

1. Abra o SQL Editor do projeto `tbckigurtfwpgnuhrapr`.
2. Aplique as migrations em ordem, incluindo as novas:
   - `20261108000000_public_storefront_security.sql`
   - `20261108001000_radar_plan_limits.sql`
   - `20261108002000_telegram_notifications.sql`
   - `20261112000000_academy_schema.sql`
   - `20261112001000_academy_functions.sql`
   - `20261112002000_academy_storage.sql`
3. Publique as Edge Functions:
   ```powershell
   npx supabase functions deploy ai-assistant --project-ref tbckigurtfwpgnuhrapr
   npx supabase functions deploy ai-ad-copy --project-ref tbckigurtfwpgnuhrapr
   npx supabase functions deploy imei-validate --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy kiwify-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy mercadopago-checkout --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy mercadopago-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy telegram-notify --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
   npx supabase functions deploy radar-import --project-ref tbckigurtfwpgnuhrapr
   npx supabase functions deploy radar-run --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
   npx supabase functions deploy admin-api --project-ref tbckigurtfwpgnuhrapr
   npx supabase functions deploy academy-api --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
   npx supabase functions deploy academy-video-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
   npx supabase functions deploy academy-video-auth --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
   ```
4. Configure os secrets:
   ```powershell
   npx supabase secrets set GEMINI_API_KEY=... RAPIDAPI_KEY=... KIWIFY_WEBHOOK_TOKEN=... INFOSIMPLES_TOKEN=... TELEGRAM_BOT_TOKEN=... TELEGRAM_INTERNAL_SECRET=... --project-ref tbckigurtfwpgnuhrapr
   ```
5. Promova seu usuário a admin:
   ```sql
   update public.profiles set is_platform_admin = true where email = 'seu@email.com';
   ```

### Reset de senha

- Em **Authentication > URL Configuration**, defina o Site URL como a URL pública do app (`https://halmex.app.br/`).
- Adicione às Redirect URLs:
  - `https://halmex.app.br/`
  - `https://halmex.app.br/**`
  - `https://www.halmex.app.br/`
  - `briquepro://reset-password`
- O app já registra o scheme `briquepro` no Android e no iOS e abre a tela de nova senha após o link.

### Cadastro e confirmação de e-mail

- Em produção a confirmação de e-mail é obrigatória (`mailer_autoconfirm = false`): cadastro com cupom e teste grátis só são ativados depois que o usuário confirma o e-mail. O SMTP integrado envia pouquíssimos e-mails por hora; ao exceder, o cadastro retorna `429 over_email_send_rate_limit`.
- Para testar rápido em ambiente local/isolado: **Authentication > Providers > Email**, desative **Confirm email** e salve. Nunca desative essa opção em produção.
- Para produção: configure um SMTP próprio (Resend, Brevo, SendGrid ou Gmail) em **Authentication > SMTP Settings** e ajuste os limites em **Authentication > Rate Limits**.

### Telegram

- Cadastre `TELEGRAM_BOT_TOKEN` e `TELEGRAM_INTERNAL_SECRET` nos secrets das Functions.
- No SQL Editor, crie o segredo interno usado pelo banco:
  ```sql
  select vault.create_secret('o-mesmo-TELEGRAM_INTERNAL_SECRET', 'telegram_internal_secret');
  ```
- A partir daí, notificações internas são entregues aos usuários que ativarem Telegram e informarem o Chat ID.

### Vitrine pública

- O link é gerado a partir de `PUBLIC_APP_URL` e usa rota em hash (`#/loja/slug`), compatível com GitHub Pages.
- O arquivo `web/404.html` redireciona rotas diretas para o roteador do app.
- Dados públicos são lidos por RPC (`public_storefront` e `public_storefront_products`); custo, IMEI e notas internas não são expostos.

### Checkout

- O HALMEX usa **exclusivamente InfinitePay Checkout Integrado** (Pix e cartão) nos fluxos de compra: cadastro pay-first, renovação/assinatura e cursos pagos da Academy.
- Os campos legados `checkout_url`/`kiwify_offer_id` e os provedores antigos não são mais oferecidos ao cliente; veja a seção de pagamentos abaixo.

## Academy

- Menu **Cursos** com catálogo, meus cursos e certificados.
- Player integrado com retomada, velocidade, tela cheia, próxima/anterior, materiais e buffering.
- Certificados verificáveis em `/certificado/:code`.
- Painel administrativo em `/admin/cursos` (exclusivo para administradores da plataforma).
- Checkout pago em modo demonstração (`PAYMENT_MODE=simulation`), bloqueado quando `APP_ENV=prod`.
- Vídeos são enviados direto ao provedor; o Supabase guarda apenas metadados.
- Provedor inicial: **Kinescope Free** (100 min/200 GB por mês). Alternativa com URLs assinadas: **Bunny Stream**.
- Detalhes em [docs/ACADEMY_DEPLOY.md](docs/ACADEMY_DEPLOY.md) e [docs/ACADEMY_VIDEO_PROVIDER.md](docs/ACADEMY_VIDEO_PROVIDER.md).

## IA

- Provedor principal: **Gemini free tier**.
- Modelo padrão: `gemini-2.0-flash`.
- Sem chave, o backend e o app usam **fallback local** (templates/regras), sem custo.
- DeepSeek é opcional e não é necessário para o MVP.

## Radar (fontes gratuitas)

- OLX e Facebook usam os atores gratuitos da RapidAPI: 1.000 e 200 chamadas/mês, sem cartão.
- Crie a chave em [rapidapi.com](https://rapidapi.com), assine os planos free e cadastre `RAPIDAPI_KEY` em **Painel admin > Integrações**.
- Sem `RAPIDAPI_KEY`, o Radar continua funcionando com o Enjoei (grátis). Os campos `APIFY_*` permanecem como fallback legado.

## Kiwify (legado — desativado para novas compras)

- O webhook `kiwify-webhook` permanece apenas para conciliar eventos históricos de assinaturas antigas.
- Nenhum botão, link ou opção de checkout Kiwify é exibido no app; novos planos usam InfinitePay.

## Mercado Pago (legado — criação desativada)

- Os botões de pagamento Mercado Pago foram removidos do cadastro, assinatura e Academy.
- `mercadopago-checkout` responde `410 Pagamento disponivel exclusivamente via InfinitePay` para novas criações; apenas `action=verify` e o webhook `mercadopago-webhook` continuam para conciliar/reembolsar pagamentos históricos.
- Secrets e funções legadas podem ser removidos quando não houver mais sessões/pagamentos antigos pendentes.
- O ambiente é detectado pelo token: `TEST-...` = sandbox e `APP_USR-...` = produção. `MERCADOPAGO_ENV` é apenas confirmação/fallback; uma divergência gera aviso e o token define o ambiente real.
- Configure os secrets (valores ficam apenas no servidor):

```powershell
npx supabase secrets set `
  MERCADOPAGO_ACCESS_TOKEN=... `
  MERCADOPAGO_WEBHOOK_SECRET=... `
  MERCADOPAGO_WEBHOOK_URL_TOKEN=... `
  MERCADOPAGO_PUBLIC_KEY=... `
  MERCADOPAGO_ENV=production `
  PUBLIC_APP_URL=https://halmex.app.br/ `
  BRAND_NAME=HALMEX `
  --project-ref tbckigurtfwpgnuhrapr
```

- Aplique as migrations antes do deploy:

```powershell
npx supabase db push --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy mercadopago-checkout --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy mercadopago-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
```

- Webhook no painel do Mercado Pago: `https://<project-ref>.supabase.co/functions/v1/mercadopago-webhook`.
- Preferencial: gere o `MERCADOPAGO_WEBHOOK_SECRET` no painel de Webhooks e use o mesmo valor no Supabase (validação `x-signature`). Sem ele, use `MERCADOPAGO_WEBHOOK_URL_TOKEN`; o checkout anexa `?token=...` à `notification_url` e o webhook exige esse token.
- Em sandbox, a liberação só ocorre para a loja definida em `MERCADOPAGO_TEST_STORE_ID`. Em produção essa variável é ignorada.
- O `MERCADOPAGO_ACCESS_TOKEN` nunca vai para o app. A public key só é necessária se usarmos Checkout Bricks no futuro.
- Assinaturas vencidas são encerradas pelo job `halmex-expire-subscriptions` (migration `20261122000000_subscription_expiry.sql`) e o app também respeita `current_period_end`.
- Retorno web: `PUBLIC_APP_URL/checkout-return.html`, que redireciona para `#/assinatura?checkout=...`.
- Teste: em sandbox use um usuário de teste do Mercado Pago como **comprador**; em produção faça uma compra real de baixo valor e reembolse para validar o ciclo.

## Cadastro pago (pay-first) e InfinitePay

- O cadastro oferece **teste grátis de 3 dias sem cartão** (conta criada via Supabase Auth com confirmação de e-mail; após confirmar e entrar, o app chama a RPC `activate_trial_account`, que exige e-mail confirmado e aplica rate limit por IP) ou a assinatura paga pay-first: `/sign-up` escolhe o plano, cria um checkout em `pending_signups` (sem usuário/loja) e só cria a conta após a confirmação do pagamento.
- Durante o teste, um dialog diário mostra a data/hora de término e o tempo restante; ao expirar, o app fica bloqueado na tela de assinatura até a contratação de um plano.
- Preços atuais: Mensal R$ 20,00; Trimestral R$ 50,00 (de R$ 60,00, R$ 10 de desconto); Anual R$ 192,00 (de R$ 240,00, 20% de desconto). O preço original fica em `plans.compare_at_price_cents` (migration `20261220000000_trial_and_pricing.sql`).
- Provedor disponível em todos os fluxos de compra: **InfinitePay** (Pix e cartão). O backend rejeita novos checkouts de outros provedores e a UI não exibe outras opções.
- Funções novas: `signup-checkout` (pública: `create`/`verify`/`set_password`) e `halmex-infinitepay-webhook` (pública). O slug evita colisão com `infinitepay-webhook` do app BOM PA POXA, que compartilha o projeto Supabase.
- O webhook da InfinitePay não tem assinatura: todo aviso é confirmado em `POST /payment_check`, exigindo `success=true`, `paid=true` e `amount` exatamente igual ao valor do pedido (`isInfinitepayPaymentConfirmed`), usando `transaction_nsu` como idempotência. O retorno web passa por `signup-return.html` → `#/signup-return` e a senha inicial é definida uma única vez revalidando o pagamento.
- No Marketplace HALMEX, a Lista VIP de Fornecedores custa R$ 107,00 e o Curso + Comunidade custa R$ 37,00; ambos redirecionam para links de afiliado da Kiwify (`SUPPLIERS_PRODUCT_URL` e `COURSE_COMMUNITY_URL`). Cursos pagos da Academy continuam compra única e não recorrente, mas só podem ser comprados e acessados com plano ativo.
- Configure os secrets (nunca no app):

```powershell
npx supabase secrets set `
  HALMEX_INFINITEPAY_API_KEY=inchk_... `
  HALMEX_INFINITEPAY_WEBHOOK_TOKEN=... `
  PUBLIC_APP_URL=https://halmex.app.br/ `
  --project-ref tbckigurtfwpgnuhrapr
```

- Deploy:

```powershell
npx supabase db push --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy signup-checkout --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy halmex-infinitepay-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy mercadopago-checkout --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy mercadopago-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy academy-api --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy academy-video-auth --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
```

- O formulário de assinatura pede **nome da loja, e-mail, senha e confirmação**. A conta de autenticação é pré-criada com a senha (confirmada) e o login é mantido; a loja/assinatura só são provisionadas após o pagamento confirmado. Ao voltar da InfinitePay o cliente já entra logado na conta ativada. Contas antigas sem senha ainda usam `set_password` uma única vez.
- **Trava de assinatura:** usuários autenticados sem assinatura ativa (expirada ou pré-conta aguardando pagamento) ficam bloqueados na tela de renovação, com opção de continuar/verificar pagamento pendente e contratar plano via InfinitePay. Admins da plataforma não são bloqueados.
- A InfinitePay não tem sandbox: valide com uma compra real de R$ 1,00 e estorne pelo app ou pela Conta Web.

## Cupons de acesso temporário

- Migration: `supabase/migrations/20261220030000_coupons_access.sql`.
- Tabelas: `coupon_admins` (autorização por UUID), `coupons` e `coupon_redemptions` (histórico promocional).
- O resgate é transacional via RPC `redeem_coupon`, cria/atualiza a loja e registra uma assinatura central em `subscriptions` com `provider = 'coupon'` e período igual à duração configurada no cupom.
- O cadastro com cupom usa `supabase.auth.signUp` com confirmação de e-mail do Supabase (não confirma e-mail artificialmente) e ativa o cupom automaticamente após o login confirmado.
- Painel `/admin/cupons` ("Gerenciador de Cupons") só aparece e funciona para UUIDs ativos em `coupon_admins`; não é liberado automaticamente para `is_platform_admin`.
- Edge Function: `coupon-signup` (limpeza segura de conta criada sem loja quando a ativação falha).
- Autorizar uma conta no SQL Editor:
  ```sql
  insert into public.coupon_admins (user_id, note)
  values ('<UUID_DO_USUARIO>', 'Conta autorizada a gerenciar cupons')
  on conflict (user_id) do update set active = true, note = excluded.note;
  ```
  Para revogar: `update public.coupon_admins set active = false where user_id = '<UUID>';`.

## Build

```powershell
.\scripts\build_web.ps1
.\scripts\build_apk.ps1
```

O build web copia `web/404.html` para o pacote, permitindo abrir links diretos da vitrine no GitHub Pages. iOS requer macOS/CI. A estrutura está pronta.

## Offline

- O cache local (produtos, vendas e fiado) é separado por conta; ao sair, os dados daquele usuário são removidos do aparelho.
- O filtro de período é respeitado no fallback offline e o dashboard calcula uma visão local quando as vendas/produtos estão em cache.
- Conflitos de sincronização continuam pendentes.

## Notificações

- Painel interno de notificações funciona.
- Telegram é entregue quando o bot e o segredo interno estiverem configurados.
- Push, e-mail e WhatsApp automáticos continuam indisponíveis e aparecem como “Em breve” nas configurações.

## Seed opcional de produtos e radar

Depois de configurar o Supabase e fazer login uma vez, execute `supabase/seed/demo_seed.sql` no SQL Editor para popular a loja com 8 produtos, 1 busca programada e 6 oportunidades de demonstração. Use apenas em desenvolvimento/homologação.

## Documentação

- [Auditoria](docs/AUDITORIA_HALMEX.md)
- [Inventário de telas](docs/INVENTARIO_TELAS.md)
- [Funcionalidades](docs/INVENTARIO_FUNCIONALIDADES.md)
- [APIs](docs/INVENTARIO_APIS.md)
- [Custos](docs/CUSTOS_OPERACIONAIS.md)
- [Regras de negócio](docs/REGRAS_DE_NEGOCIO.md)
- [Arquitetura](docs/ARQUITETURA.md)
- [Banco de dados](docs/BANCO_DE_DADOS.md)
- [Plano de testes](docs/PLANO_DE_TESTES.md)
- [Roadmap](docs/ROADMAP.md)
- [Academy — Arquitetura](docs/ACADEMY_ARQUITETURA.md)
- [Academy — Banco](docs/ACADEMY_DATABASE.md)
- [Academy — Segurança](docs/ACADEMY_SECURITY.md)
- [Academy — Vídeo](docs/ACADEMY_VIDEO_PROVIDER.md)
- [Academy — Admin](docs/ACADEMY_ADMIN.md)
- [Academy — Deploy](docs/ACADEMY_DEPLOY.md)
- [Academy — Testes](docs/ACADEMY_TESTS.md)

## Segurança

- Troque a senha da conta de auditoria após o uso.
- Nunca commit `.env`, `.env.audit`, `auth.json` ou chaves.
- Nenhuma `service_role` vai para o Flutter.
- RLS é obrigatória em todas as tabelas privadas.
- Scraping de marketplaces não foi implementado sem autorização.
