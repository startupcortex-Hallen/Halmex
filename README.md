# BriquePRO White-Label

Reconstrução funcional do BriquePRO em Flutter + Supabase, com identidade white-label e foco em gestão de revenda, radar de oportunidades, IA, validação de IMEI, documentos e vitrine pública.

## Acesso online

- **Web:** https://startupcortex-hallen.github.io/Brique-web/
- **Manual do cliente:** [docs/MANUAL_CLIENTE.md](docs/MANUAL_CLIENTE.md)

## Status atual

> **05/11/2026:** P0 concluído no Supabase real (schema, buckets, RLS, Edge Functions, Auth, `.env`), APK release assinado e testado no emulador, login/dashboard/produtos/venda reais funcionando. Itens pendentes em `PLANO_IMPLEMENTACAO_BRIQUEPRO.md`.

- Frontend Flutter com Android, Web e iOS (estrutura).
- Design system fiel ao observado (tema escuro, primária `#2bcc7c`, Sora/Outfit/Geist Mono).
- Auth, dashboard, produtos, vendas, fiado, OS, garantias, documentos, relatórios, calculadora, IMEI, Radar, buscas, marketplace, minha loja, anúncios com IA, assinatura, configurações, admin e vitrine pública.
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
   - `GEMINI_API_KEY` (opcional; sem ela o fallback local é usado)
   - `KIWIFY_*` (quando tiver a conta)
   - `INFOSIMPLES_TOKEN` (opcional)
   - `TELEGRAM_*` (opcional)
3. Rode com os `dart-define`:

```powershell
.\scripts\run_web.ps1
```

## Supabase

1. Abra o SQL Editor do projeto `tbckigurtfwpgnuhrapr`.
2. Execute `supabase/migrations/20261104000000_initial_schema.sql`.
3. Publique as Edge Functions:
   ```powershell
   npx supabase functions deploy ai-assistant --project-ref tbckigurtfwpgnuhrapr
   npx supabase functions deploy ai-ad-copy --project-ref tbckigurtfwpgnuhrapr
   npx supabase functions deploy imei-validate --project-ref tbckigurtfwpgnuhrapr
   npx supabase functions deploy kiwify-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
   npx supabase functions deploy telegram-notify --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
   npx supabase functions deploy radar-import --project-ref tbckigurtfwpgnuhrapr
   ```
4. Configure os secrets:
   ```powershell
   npx supabase secrets set GEMINI_API_KEY=... KIWIFY_WEBHOOK_TOKEN=... INFOSIMPLES_TOKEN=... TELEGRAM_BOT_TOKEN=... TELEGRAM_INTERNAL_SECRET=... --project-ref tbckigurtfwpgnuhrapr
   ```
5. Promova seu usuário a admin:
   ```sql
   update public.profiles set is_platform_admin = true where email = 'seu@email.com';
   ```

## IA

- Provedor principal: **Gemini free tier**.
- Modelo padrão: `gemini-2.0-flash`.
- Sem chave, o backend e o app usam **fallback local** (templates/regras), sem custo.
- DeepSeek é opcional e não é necessário para o MVP.

## Kiwify

- Os links de checkout do BriquePRO original **não** foram reutilizados.
- Cadastre seus próprios links em `plans.checkout_url` e `plans.kiwify_offer_id`.
- Configure o webhook para `https://<project-ref>.supabase.co/functions/v1/kiwify-webhook`.
- Use um token longo e aleatório em `KIWIFY_WEBHOOK_TOKEN`.
- A Kiwify não tem sandbox; use “Testar Webhook” e uma loja interna de teste.

## Build

```powershell
.\scripts\build_web.ps1
flutter build appbundle --release --dart-define=APP_ENV=prod
```

iOS requer macOS/CI. A estrutura está pronta.

## Seed opcional de produtos e radar

Depois de configurar o Supabase e fazer login uma vez, execute `supabase/seed/demo_seed.sql` no SQL Editor para popular a loja com 8 produtos, 1 busca programada e 6 oportunidades de demonstração. Use apenas em desenvolvimento/homologação.

## Documentação

- [Auditoria](docs/AUDITORIA_BRIQUEPRO.md)
- [Inventário de telas](docs/INVENTARIO_TELAS.md)
- [Funcionalidades](docs/INVENTARIO_FUNCIONALIDADES.md)
- [APIs](docs/INVENTARIO_APIS.md)
- [Custos](docs/CUSTOS_OPERACIONAIS.md)
- [Regras de negócio](docs/REGRAS_DE_NEGOCIO.md)
- [Arquitetura](docs/ARQUITETURA.md)
- [Banco de dados](docs/BANCO_DE_DADOS.md)
- [Plano de testes](docs/PLANO_DE_TESTES.md)
- [Roadmap](docs/ROADMAP.md)

## Segurança

- Troque a senha da conta de auditoria após o uso.
- Nunca commit `.env`, `.env.audit`, `auth.json` ou chaves.
- Nenhuma `service_role` vai para o Flutter.
- RLS é obrigatória em todas as tabelas privadas.
- Scraping de marketplaces não foi implementado sem autorização.
