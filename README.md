# HALMEX White-Label

Reconstrução funcional do HALMEX em Flutter + Supabase, com identidade white-label e foco em gestão de revenda, radar de oportunidades, IA, validação de IMEI, documentos e vitrine pública.

## Acesso online

- **Web:** https://startupcortex-hallen.github.io/Brique-web/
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
   - `PUBLIC_APP_URL` (URL pública usada para gerar o link da vitrine; no GitHub Pages, `https://startupcortex-hallen.github.io/Brique-web/`)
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

- Em **Authentication > URL Configuration**, defina o Site URL como a URL pública do app.
- Adicione às Redirect URLs:
  - `https://startupcortex-hallen.github.io/Brique-web/`
  - `briquepro://reset-password`
- O app já registra o scheme `briquepro` no Android e no iOS e abre a tela de nova senha após o link.

### Cadastro e confirmação de e-mail

- Por padrão o Supabase exige confirmação de e-mail (`mailer_autoconfirm = false`) e o SMTP integrado envia pouquíssimos e-mails por hora; ao exceder, o cadastro retorna `429 over_email_send_rate_limit`.
- Para testar rápido: **Authentication > Providers > Email**, desative **Confirm email** e salve. O cadastro passa a entrar direto, sem enviar e-mail.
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

- Os planos vêm sem `checkout_url`. Até a conta Kiwify ser configurada, os botões mostram “Checkout em configuração” em vez de prometer uma compra que não existe.
- Para liberar, cadastre `checkout_url` e `kiwify_offer_id` em cada plano pelo Painel admin e configure o webhook.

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

## Kiwify

- Os links de checkout do HALMEX original **não** foram reutilizados.
- Cadastre seus próprios links em `plans.checkout_url` e `plans.kiwify_offer_id`.
- Configure o webhook para `https://<project-ref>.supabase.co/functions/v1/kiwify-webhook`.
- Use um token longo e aleatório em `KIWIFY_WEBHOOK_TOKEN`.
- A Kiwify não tem sandbox; use “Testar Webhook” e uma loja interna de teste.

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
