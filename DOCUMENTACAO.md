# DOCUMENTAÇÃO — HALMEX White-Label

**Projeto:** reconstrução funcional do HALMEX em Flutter + Supabase  
**Diretório:** `D:\aplicativos\brique`  
**Data:** 05/11/2026  
**Tipo:** white-label, com marca e ativos próprios, sem cópia de código-fonte proprietário.

> **Estado em 05/11/2026:** o P0 foi executado no Supabase real: schema, buckets, planos, RLS, 6 Edge Functions, Auth, `.env` e builds Web/APK. O APK release autentica, persiste dados e foi validado no emulador Pixel_8. Consulte `AUDITORIA_HALMEX.md` e `PLANO_IMPLEMENTACAO_HALMEX.md` para o que ainda falta (Radar real, documentos automáticos, galerias, push/Telegram, Kiwify, offline e importação do catálogo original).

---

## 1. Visão geral

O projeto entrega uma base funcional e comercializável de um sistema de gestão para revendedores de celulares, com:

- Gestão de produtos, estoque, vendas, fiado, ordens de serviço, garantias e documentos.
- Radar de oportunidades com buscas programadas e importação autorizada.
- Assistente de negociação e geração de anúncios com IA.
- Validador de IMEI.
- Marketplace de revendedores.
- Vitrine pública por loja.
- Assinaturas com Mercado Pago (Checkout Pro) e Kiwify (legado).
- Painel administrativo protegido.
- App Flutter para Android, Web e estrutura para iOS.
- Backend Supabase com RLS, funções atômicas e Edge Functions.

O layout foi reconstruído com fidelidade ao observado no original: tema escuro, primária `#2bcc7c`, tipografia Sora/Outfit/Geist Mono, cards com gradiente, sidebar, tabelas responsivas e versão mobile com drawer.

---

## 2. Estado da entrega

### Validado

| Item | Resultado |
|---|---|
| `flutter analyze` | **No issues found** |
| `flutter test` | **12 testes passando** |
| `flutter build web --release` | **Sucesso** |
| `flutter build apk --release` | **Sucesso** |
| APK gerado | `build/app/outputs/flutter-apk/app-release.apk` |
| Build Web gerado | `build/web` |
| Auditoria autenticada | 50 capturas + HTML + rede |
| App web em execução local | Canvas renderizado, sem erros de console |

### Pendente de credenciais externas

| Item | O que falta |
|---|---|
| Supabase | **Configurado** em 05/11/2026; falta apenas definir domínio de produção para redirects de Auth |
| Gemini | `GEMINI_API_KEY` (free tier) — sem ela, o fallback local funciona |
| Kiwify | Conta, links de checkout e `KIWIFY_WEBHOOK_TOKEN` |
| IMEI | `INFOSIMPLES_TOKEN` (opcional) |
| Telegram | `TELEGRAM_BOT_TOKEN` e `TELEGRAM_INTERNAL_SECRET` |
| iOS | macOS ou CI com runner macOS |

---

## 3. Stack

### Frontend
- Flutter 3.41.7 / Dart 3.11.5.
- Riverpod 2.6.1.
- go_router 17.5.0.
- Drift 2.34.1 (estrutura offline preparada).
- fl_chart, pdf, printing, qr_flutter, image_picker, cached_network_image, url_launcher, shared_preferences, flutter_secure_storage, connectivity_plus, uuid, crypto, intl.
- Fontes locais: Sora, Outfit, Geist Mono.
- Ícones: Lucide.

### Backend
- Supabase PostgreSQL.
- Supabase Auth.
- Supabase Storage.
- Supabase Realtime.
- Supabase Edge Functions (Deno).
- RLS.
- Funções atômicas.

### IA
- Gemini free tier como provedor principal.
- Fallback local determinístico (sem custo) quando não há chave ou quando a chamada falha.
- DeepSeek opcional, não obrigatório.

### Pagamentos
- Kiwify (checkout + webhook HMAC-SHA1), mantido como legado.
- Mercado Pago Checkout Pro (Edge Functions + webhook `x-signature`), escolhido por `plans.checkout_provider`.
- Links de checkout do HALMEX original **não** foram reutilizados.
- Sandbox do Mercado Pago libera acesso apenas para `MERCADOPAGO_TEST_STORE_ID`.
- O access token do Mercado Pago fica exclusivamente nos secrets do Supabase.

---

## 4. Estrutura do projeto

```
brique/
├─ lib/
│  ├─ core/
│  │  ├─ ai/local_ai.dart
│  │  ├─ config/app_config.dart
│  │  ├─ data/demo_data.dart
│  │  ├─ errors/app_exception.dart
│  │  ├─ models/
│  │  ├─ providers/
│  │  ├─ repositories/
│  │  ├─ router/
│  │  ├─ theme/
│  │  └─ utils/
│  ├─ features/
│  │  ├─ admin/
│  │  ├─ ads/
│  │  ├─ auth/
│  │  ├─ calculator/
│  │  ├─ dashboard/
│  │  ├─ documents/
│  │  ├─ fiado/
│  │  ├─ help/
│  │  ├─ imei/
│  │  ├─ marketplace/
│  │  ├─ products/
│  │  ├─ radar/
│  │  ├─ reports/
│  │  ├─ sales/
│  │  ├─ service_orders/
│  │  ├─ settings/
│  │  ├─ shell/
│  │  ├─ store/
│  │  ├─ subscription/
│  │  └─ warranties/
│  ├─ shared/widgets/
│  ├─ app.dart
│  └─ main.dart
├─ supabase/
│  ├─ config.toml
│  ├─ migrations/20261104000000_initial_schema.sql
│  └─ functions/
│     ├─ _shared/
│     ├─ ai-assistant/
│     ├─ ai-ad-copy/
│     ├─ imei-validate/
│     ├─ kiwify-webhook/
│     ├─ telegram-notify/
│     └─ radar-import/
├─ docs/
│  ├─ AUDITORIA_HALMEX.md
│  ├─ INVENTARIO_TELAS.md
│  ├─ INVENTARIO_FUNCIONALIDADES.md
│  ├─ INVENTARIO_APIS.md
│  ├─ CUSTOS_OPERACIONAIS.md
│  ├─ REGRAS_DE_NEGOCIO.md
│  ├─ ARQUITETURA.md
│  ├─ BANCO_DE_DADOS.md
│  ├─ PLANO_DE_TESTES.md
│  └─ ROADMAP.md
├─ scripts/
│  ├─ run_web.ps1
│  └─ build_web.ps1
├─ tools/audit/ (Playwright)
├─ .env.example
├─ README.md
└─ DOCUMENTACAO.md
```

---

## 5. Configuração

### 5.1 Variáveis de ambiente

Copie `.env.example` para `.env` e preencha:

```env
SUPABASE_URL=https://tbckigurtfwpgnuhrapr.supabase.co
SUPABASE_ANON_KEY=

SUPABASE_ACCESS_TOKEN=
SUPABASE_DB_URL=

KIWIFY_CLIENT_SECRET=
KIWIFY_ACCOUNT_ID=
KIWIFY_WEBHOOK_TOKEN=
KIWIFY_OFFER_MENSAL=
KIWIFY_OFFER_TRIMESTRAL=
KIWIFY_OFFER_ANUAL=

MERCADOPAGO_ACCESS_TOKEN=
MERCADOPAGO_WEBHOOK_SECRET=
MERCADOPAGO_WEBHOOK_URL_TOKEN=
MERCADOPAGO_PUBLIC_KEY=
MERCADOPAGO_ENV=production
MERCADOPAGO_TEST_STORE_ID=

GEMINI_API_KEY=
GEMINI_MODEL=gemini-2.0-flash

INFOSIMPLES_TOKEN=

TELEGRAM_BOT_TOKEN=
TELEGRAM_INTERNAL_SECRET=

MIXPANEL_TOKEN=

BRAND_NAME=
BRAND_LOGO_URL=
BRAND_PRIMARY_COLOR=#2bcc7c
SUPPORT_WHATSAPP=
SUPPORT_TELEGRAM=
SUPPORT_EMAIL=
```

> Nunca commit `.env`, `.env.audit`, `auth.json` ou chaves. O `.gitignore` já cobre esses arquivos.

### 5.2 Rodar em modo demonstração

Sem `SUPABASE_ANON_KEY`, o app entra em modo demo local. Qualquer e-mail/senha entra e os dados ficam em memória.

```powershell
flutter run -d chrome
```

Ou:

```powershell
.\scripts\run_web.ps1
```

### 5.3 Rodar com Supabase

1. Preencha `SUPABASE_ANON_KEY` no `.env`.
2. Aplique a migration no SQL Editor do projeto `tbckigurtfwpgnuhrapr`.
3. Publique as Edge Functions.
4. Configure os secrets.
5. Rode com `.\scripts\run_web.ps1`.

### 5.4 Aplicar migration

Arquivo:

```text
supabase/migrations/20261104000000_initial_schema.sql
supabase/migrations/20261122000000_subscription_expiry.sql
supabase/migrations/20261122001000_profile_privilege_hardening.sql
```

Opções:
- Colar no SQL Editor do Supabase.
- Ou usar `npx supabase db push` com `SUPABASE_ACCESS_TOKEN` e `SUPABASE_DB_URL`.

### 5.5 Publicar Edge Functions

```powershell
npx supabase functions deploy ai-assistant --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy ai-ad-copy --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy imei-validate --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy kiwify-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy mercadopago-checkout --project-ref tbckigurtfwpgnuhrapr
npx supabase functions deploy mercadopago-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy telegram-notify --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy radar-import --project-ref tbckigurtfwpgnuhrapr
```

### 5.6 Secrets

```powershell
npx supabase secrets set GEMINI_API_KEY=... KIWIFY_WEBHOOK_TOKEN=... MERCADOPAGO_ACCESS_TOKEN=... MERCADOPAGO_WEBHOOK_SECRET=... MERCADOPAGO_WEBHOOK_URL_TOKEN=... MERCADOPAGO_PUBLIC_KEY=... MERCADOPAGO_ENV=production PUBLIC_APP_URL=https://halmex.app.br/ BRAND_NAME=HALMEX INFOSIMPLES_TOKEN=... TELEGRAM_BOT_TOKEN=... TELEGRAM_INTERNAL_SECRET=... --project-ref tbckigurtfwpgnuhrapr
```

### 5.7 Promover admin

```sql
update public.profiles
set is_platform_admin = true
where email = 'seu-email@dominio.com';
```

---

## 6. Banco de dados

Migration principal: `supabase/migrations/20261104000000_initial_schema.sql`.

### Grupos de tabelas

- **Tenancy:** `profiles`, `stores`, `store_members`, `plans`, `subscriptions`, `payments`, `webhook_events`, `usage_counters`, `usage_events`.
- **Catálogo:** `products`, `inventory_movements`.
- **Comercial:** `customers`, `sales`, `sale_items`, `fiados`, `fiado_installments`, `financial_transactions`.
- **Serviços:** `service_orders`, `warranties`, `documents`.
- **Radar/marketplace:** `radar_searches`, `search_runs`, `opportunities`, `marketplace_listings`.
- **IA/IMEI/comunicação:** `ai_generations`, `ai_messages`, `ai_usage`, `imei_queries`, `notifications`, `notification_preferences`.
- **Governança:** `referrals`, `audit_logs`, `app_settings`, `rate_limits`.

### Funções principais

| Função | Finalidade |
|---|---|
| `bootstrap_store` | Cria loja, membro owner e trial no primeiro acesso |
| `dashboard_stats` | Agrega métricas do dashboard |
| `create_sale` | Venda atômica: itens, estoque, fiado, garantia e financeiro |
| `register_fiado_payment` | Aloca pagamento nas parcelas |
| `consume_quota` | Consome cota com lock e validação de plano |
| `my_usage` | Uso e limites do mês |
| `activate_subscription` | Ativa/renova assinatura via webhook |
| `has_store_role` | RBAC por loja |
| `is_platform_admin` | Admin de plataforma |
| `handle_new_user` | Cria perfil no signup |

### RLS

- Todas as tabelas privadas têm RLS.
- Isolamento por `store_id` via `store_members`.
- Leitura pública de lojas públicas, produtos disponíveis, planos e anúncios publicados.
- Escrita de pagamentos/assinaturas/quotas via service role ou funções `security definer`.
- Admin de plataforma com acesso auditado.

### Storage

| Bucket | Público | Uso |
|---|---|---|
| `product-images` | Sim | Fotos de produtos |
| `store-assets` | Sim | Logo e capa |
| `documents` | Não | PDFs e documentos |

---

## 7. Edge Functions

### `ai-assistant`
- Autentica usuário.
- Valida vínculo com a loja.
- Consome cota `ai`.
- Busca histórico.
- Chama Gemini (free tier) ou fallback local.
- Grava mensagens e uso.

### `ai-ad-copy`
- Gera texto de anúncio com Gemini ou fallback local.
- Consome cota `ai`.
- Grava geração e uso.

### `imei-validate`
- Valida 15 dígitos e Luhn.
- Consome cota `imei`.
- Consulta Infosimples/Anatel se `INFOSIMPLES_TOKEN` existir.
- Sem token, informa que a consulta oficial não está configurada.
- Grava histórico.

### `kiwify-webhook`
- Valida HMAC-SHA1 do corpo bruto.
- Deduplica por `order_id + webhook_event_type`.
- Registra `webhook_events`.
- Resolve o plano por `kiwify_offer_id` ou `metadata.plan_slug`; ignora eventos sem plano.
- Atualiza pagamento, vincula `subscription_id` e preserva `paid_at`.
- Ativa, renova, cancela, reembolsa e trata chargeback.
- Eventos de teste não liberam acesso real.

### `mercadopago-checkout`
- Exige JWT do usuário.
- Valida loja, plano, provedor e preço no servidor.
- Cria `checkout_sessions`, preference e retorna `init_point`/`sandbox_init_point`.
- Aplica rate limit por loja.

### `mercadopago-webhook`
- Valida `x-signature` (HMAC-SHA256) e consulta o pagamento na API do Mercado Pago.
- Deduplica por pagamento + status + data de atualização.
- Valida valor, moeda, ambiente (`test`/`production`) e loja de teste.
- Ativa a assinatura, registra pagamento com `environment`/`livemode` e trata reembolso/chargeback.

### `telegram-notify`
- Envia mensagem via Bot API.
- Protegida por `TELEGRAM_INTERNAL_SECRET`.

### `radar-import`
- Importação autorizada de oportunidades.
- Não faz scraping.
- Atualiza `last_run_at` da busca.
- Deduplica por `store_id + source + external_id`.

---

## 8. Módulos

### Autenticação
- Login, cadastro, recuperação de senha.
- Sessão persistente.
- Trial de 3 dias.
- RBAC e admin.

### Dashboard
- Meta mensal, lucro, faturamento, investimento, estoque e vendidos.
- Gráfico, ações rápidas, vendas recentes e oportunidades.

### Produtos
- CRUD, imagem, categoria, condição, IMEI, custo, preço, estoque e status.
- Busca, filtros, venda direta, exclusão lógica.
- Upload para `product-images`.

### Vendas
- À vista, fiado e dinheiro + item.
- Entrega, garantia, data, lucro e margem.
- Geração automática de fiado, garantia, financeiro e notificação.

### Fiado
- Entrada, parcelas, vencimentos, recebimento parcial/total.
- Status, saldo, atraso e histórico.

### Ordens de serviço
- Cliente, aparelho, IMEI, defeito, serviço, prazo e valores.
- Status aberta/pronta/entregue/atrasada.

### Garantias
- Cadastro, vínculo com venda/OS, vencimento e filtros.

### Documentos
- Modelos de recibos, termos e declarações.
- Geração de PDF e impressão/compartilhamento.

### Relatórios
- Período, produto, totais, margem e detalhamento.

### Calculadora
- Custo, lote, margem, preço mínimo, lucro e alerta.

### IMEI
- Validação local de Luhn.
- Consulta oficial opcional.
- Histórico e cotas.

### Radar
- Buscas programadas, filtros, frequência, modo automático/manual.
- Oportunidades com desconto, local e link.
- Importação autorizada.

### Marketplace
- Termos, aceite, anúncios e contato via WhatsApp.

### Vitrine
- Página pública por slug, capa, logo, produtos e WhatsApp.

### IA
- Assistente de negociação.
- Otimizador de anúncios.
- Gemini free tier + fallback local.

### Assinatura
- Planos trial, mensal, trimestral e anual.
- Limites centralizados.
- Checkout por plano: Mercado Pago (Checkout Pro) ou Kiwify (link externo).
- Webhook idempotente com validação de assinatura e conciliação via API.
- Botão "Verificar pagamento" e retorno web atualizam a assinatura.

### Configurações
- Perfil, telefone, tema, Pix, emissor de documentos.
- Upload de logo/capa.

### Admin
- Rota protegida.
- Visão de planos, cotas, integrações e oportunidades.

---

## 9. Integrações e custos

| Item | Custo de referência |
|---|---|
| Supabase Free | US$ 0 |
| Supabase Pro | a partir de US$ 25/mês |
| Kiwify | 8,99% + R$ 2,49 por venda |
| Mercado Pago | Taxas vigentes por meio de pagamento (conferir painel MP) |
| Gemini free tier | R$ 0 dentro dos limites |
| Fallback local | R$ 0 |
| DeepSeek | US$ 0,15–1,32 por 1M tokens (entrada) e US$ 0,60–3,96 por 1M (saída) |
| Infosimples/Anatel | R$ 0,24/consulta (exemplo) |
| Telegram | Gratuito |
| Mixpanel Free | até 1M eventos/mês |
| FCM/APNs | Gratuito |

Detalhes em `docs/CUSTOS_OPERACIONAIS.md` e `docs/INVENTARIO_APIS.md`.

---

## 10. Segurança

- RLS em todas as tabelas privadas.
- Isolamento por loja.
- RBAC.
- Funções atômicas para vendas, fiado e cotas.
- Webhook com HMAC-SHA1.
- Idempotência de pagamentos.
- Validação de entrada no cliente e no servidor.
- Segredos somente no backend.
- Nenhuma `service_role` no Flutter.
- Exclusão lógica para preservar histórico.
- Logs de auditoria previstos.
- Recomendação: trocar a senha da conta de auditoria após o uso.

---

## 11. Offline e sincronização

A estrutura e as dependências estão preparadas (Drift/SQLite), mas a fila de sincronização completa ainda não foi implementada. O plano está em `docs/ARQUITETURA.md` e `docs/ROADMAP.md`:

- Outbox com `client_mutation_id`.
- Pull/push por `updated_at`.
- Last-write-wins para cadastros.
- Servidor autoritativo para estoque, vendas, fiado e pagamentos.
- Resolução manual de conflitos críticos.
- Testes de perda de conexão, replay e duplicidade.

---

## 12. Testes executados

```text
flutter analyze  → No issues found
flutter test     → 12 testes passando
flutter build web --release → sucesso
flutter build apk --release → sucesso
```

Testes unitários atuais:
- Formatação monetária e parsing.
- Payload Pix com CRC16.

Testes de auditoria:
- 50 capturas desktop/mobile.
- Rotas, estados, formulários, tabelas e chamadas de rede.
- Comparação visual com o original.

Plano completo em `docs/PLANO_DE_TESTES.md`.

---

## 13. Builds

### Web
```powershell
.\scripts\build_web.ps1
```
Saída: `build/web`.

### Android
```powershell
flutter build apk --release
```
Saída: `build/app/outputs/flutter-apk/app-release.apk`.

### iOS
Requer macOS/CI. Estrutura presente em `ios/`.

---

## 14. Limitações e pendências

1. **Credenciais reais** ainda não foram colocadas no `.env`.
2. **Migration** aplicada no Supabase em 05/11/2026.
3. **Edge Functions** publicadas em 05/11/2026; dependem de secrets para IA/IMEI/Kiwify/Telegram.
4. **Kiwify** precisa dos links e token do proprietário.
5. **Gemini** é opcional; sem chave, o fallback local funciona.
6. **IMEI oficial** depende de provedor autorizado.
7. **Marketplaces**: OLX e Facebook usam atores gratuitos da RapidAPI (`RAPIDAPI_KEY`); Enjoei usa o endpoint GraphQL público. Apify permanece como fallback legado.
8. **Offline/sync** está planejado, não concluído.
9. **Admin CRUD completo** de usuários/lojas/pagamentos depende de credenciais administrativas.
10. **Push notifications** mobile (FCM/APNs) não implementado.
11. **iOS** não compilado nesta máquina.
12. **Vitrine pública** em Flutter Web tem SEO limitado; avaliar SSR no futuro.
13. **Links de checkout** do HALMEX original não foram usados.
14. **Scraping** não foi implementado sem autorização.

---

## 15. Roadmap

Consulte `docs/ROADMAP.md`. Próximas fases recomendadas:

1. Aplicar migration e testar RLS com duas lojas.
2. Publicar Edge Functions e configurar Gemini/Kiwify/IMEI/Telegram.
3. Implementar offline/sync com Drift.
4. Completar admin CRUD.
5. Adicionar FCM/APNs.
6. Testes de widget, integração, RLS, concorrência e pagamentos.
7. Build iOS via CI.
8. Deploy Web + Android.

---

## 16. Documentos relacionados

- `docs/AUDITORIA_HALMEX.md`
- `docs/INVENTARIO_TELAS.md`
- `docs/INVENTARIO_FUNCIONALIDADES.md`
- `docs/INVENTARIO_APIS.md`
- `docs/CUSTOS_OPERACIONAIS.md`
- `docs/REGRAS_DE_NEGOCIO.md`
- `docs/ARQUITETURA.md`
- `docs/BANCO_DE_DADOS.md`
- `docs/PLANO_DE_TESTES.md`
- `docs/ROADMAP.md`
- `README.md`

---

## 17. Avisos legais e de segurança

- O projeto é **white-label**: não copie logo, marca ou ativos do HALMEX sem autorização.
- Não reutilize os links de checkout Kiwify do HALMEX original; use a conta do proprietário.
- Não faça scraping de marketplaces sem autorização e análise de termos de uso.
- Não exponha `service_role`, `GEMINI_API_KEY`, `KIWIFY_CLIENT_SECRET`, `INFOSIMPLES_TOKEN` ou `TELEGRAM_BOT_TOKEN` no Flutter ou no Git.
- Troque a senha da conta de auditoria usada durante a engenharia reversa.
- Preserve dados e obrigações fiscais/auditáveis; use exclusão lógica quando necessário.

---

## 18. Conclusão

O P0 da reconstrução white-label do HALMEX está concluído: banco, RLS, buckets, Edge Functions, Auth, builds Web/APK e testes reais. O APK release autentica e persiste dados. A paridade funcional ainda depende dos itens listados em `PLANO_IMPLEMENTACAO_HALMEX.md`, principalmente documentos automáticos, galerias da loja, Radar autorizado, push/Telegram, Kiwify, offline com conflitos e importação do catálogo original.

---

## 19. Última validação no emulador (Pixel_8_Fresh)

Emulador Android iniciado com AVD `Pixel_8_Fresh`. APK release instalado via `adb install -r`.

Fluxos validados visualmente:

- Tela de login com marca, campos, botão e aviso de modo demonstração.
- Login com e-mail/senha de demonstração.
- Cadastro de nova conta com nome da loja.
- Dashboard mobile com meta, lucro, período, cards e gráfico.
- Menu lateral (drawer) com seções Ferramentas, Meu Negócio, Oportunidades, Configurações e Ajuda.
- Produtos com 8 itens de demonstração, busca, filtros e cards.
- Buscas Programadas com 1 busca ativa e 8 oportunidades.
- Melhores Oportunidades com filtros por marketplace e ordenação.
- Diálogo de QR Code PIX com chave, recebedor e botão de copiar.
- Formulário de novo produto com campos de imagem, custos, estoque, IMEI e descrição.
- Título mobile sem duplicação e subtítulo com nome da loja após cadastro.`r`n- APK final reinstalado no emulador e tela de login validada após o build final.

Observação: as imagens de produtos/oportunidades não carregaram no emulador porque ele estava sem rede; em produção, com internet, as URLs são carregadas normalmente. O app usa fallback visual quando a imagem falha.

## 20. Seed opcional para Supabase real

Arquivo: `supabase/seed/demo_seed.sql`.

Como usar:

1. Faça login uma vez no app com o Supabase configurado para o `bootstrap_store` criar a loja.
2. Abra o SQL Editor do Supabase.
3. Execute `supabase/seed/demo_seed.sql`.
4. Recarregue o app.

O script insere 8 produtos, 1 busca programada e 6 oportunidades na primeira loja encontrada. Ele é idempotente por loja: se já existirem produtos, não duplica. Use somente em desenvolvimento/homologação.

## 21. Offline e sincronização (estado final desta entrega)

Implementado:

- Banco local Drift (`lib/core/offline/offline_database.dart`) com tabelas de outbox e caches de produtos, vendas e fiados, todas isoladas por `user_id`.
- Serviço de sincronização (`lib/core/offline/offline_sync_service.dart`) com enfileiramento, cache, replay e tentativas com backoff.
- `SupabaseRepository` usa cache local em falhas de rede para produtos, vendas e fiados, respeitando o período selecionado e a conta logada.
- Ao sair, os dados locais daquele usuário são apagados.
- O dashboard monta uma visão local com vendas/produtos/fiados em cache quando o RPC não responde.
- Escritas de produto, venda, fiado e recebimento são enfileiradas quando a rede falha.
- Indicador de pendências no header com botão de sincronização manual.
- No Web, a camada offline fica desativada (`kIsWeb`) porque o Drift Web exige configuração de `sqlite3.wasm`/worker; Android usa a camada local.

Ainda recomendado:

- Resolução manual de conflitos críticos.
- Testes de perda de conexão e replay.
- Configuração do Drift Web, se offline no navegador for requisito.

## 22. Comandos finais executados

```powershell
flutter analyze
flutter test
flutter build web --release
flutter build apk --release
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

Resultados:

- `flutter analyze`: No issues found.
- `flutter test`: 16 testes passando.
- Web: `build/web`.
- Android: `build/app/outputs/flutter-apk/app-release.apk` (66.8 MB).
- Emulador: `Pixel_8_Fresh` com APK instalado e fluxos principais validados.