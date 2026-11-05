# Inventário de APIs e Integrações

Classificação: **Confirmado**, **Planejado**, **Não confirmado**.

| Fornecedor | Finalidade | Endpoint/Domínio observado | Autenticação | API pública | Custo | Limites | Status |
|---|---|---|---|---|---|---|---|
| Supabase | Auth, banco, storage, realtime, edge functions | `*.supabase.co` | JWT/anon key | Sim | Free / Pro US$ 25+/mês | Conforme plano | Confirmado |
| Kiwify | Checkout, assinaturas, webhooks | `pay.kiwify.com.br`, `public-api.kiwify.com` | OAuth + HMAC webhook | Sim | 8,99% + R$ 2,49/venda | 100 req/min; token 96h | Confirmado |
| Gemini API | IA de anúncio e negociação | `generativelanguage.googleapis.com` | API key | Sim | Free tier com limites | Conforme conta Google | Planejado |
| DeepSeek | IA alternativa | `api.deepseek.com` | Bearer | Sim | US$ 0,15–0,30/1M input; US$ 0,60–1,20/1M output | 2.500 concorrência | Planejado/opcional |
| Telegram Bot API | Alertas e suporte | `api.telegram.org` | Bot token | Sim | Gratuito | 30 msg/s padrão | Confirmado |
| WhatsApp | Suporte e contato | `wa.me` | — | Link | Gratuito | — | Confirmado |
| Mixpanel | Analytics | `api-js.mixpanel.com`, `cdn.mxpnl.com` | Token | Sim | Free até 1M eventos/mês | Conforme plano | Confirmado |
| OLX | Fonte do Radar | Actor autorizado no Apify | `APIFY_TOKEN` + `OLX_ACTOR_ID` | Sim | Conforme plano Apify | 30 itens/busca | Implementado no servidor |
| Facebook Marketplace | Fonte do Radar | `apify/facebook-marketplace-scraper` | `APIFY_TOKEN` + `FACEBOOK_ACTOR_ID` | Sim | Conforme plano Apify | 30 itens/busca | Validado com dados reais |
| Enjoei | Fonte do Radar | Endpoint GraphQL do site | Validado | Real | Gratuito | 30 itens/busca | Funcional |
| Anatel / Infosimples | Consulta de IMEI | `api.infosimples.com` | Token | Sim (RPA) | R$ 0,24/consulta no exemplo | Conforme plano | Candidato |
| FCM/APNs | Push mobile | — | Credenciais do projeto | Sim | Gratuito | — | Planejado |
| Supabase Storage | Imagens e documentos | `*.supabase.co/storage` | JWT | Sim | Incluído no plano | 1 GB free / 100 GB Pro | Confirmado |
| PDF | Recibos e documentos | Interno | — | — | Custo de compute | — | Implementado |
| Resend/SMTP | E-mail transacional | — | API key/SMTP | Sim | Variável | — | Não confirmado |
| Sentry | Monitoramento de erros | — | DSN | Sim | Free tier | — | Não confirmado |
| Scraping/RPA | Coleta de marketplaces | — | — | — | A orçar | — | Não implementado sem autorização |

## Observações críticas

1. **Kiwify**: os links de checkout do BriquePRO original não foram reutilizados. Configure a conta Kiwify do proprietário e cadastre `kiwify_offer_id` em `plans`.
2. **Marketplaces**: o Enjoei usa o endpoint GraphQL do site. OLX e Facebook usam atores Apify — `solidcode/olx-brazil-scraper` e `apify/facebook-marketplace-scraper` — com coleta server-side, filtro rígido de cidade e sem expor chaves no APK. Cadastre `APIFY_TOKEN`, `OLX_ACTOR_ID` e `FACEBOOK_ACTOR_ID` em Painel admin > Integrações. O Facebook resolve a cidade para um location ID e mantém cache; sem as chaves, a fonte falha explicitamente.
3. **IMEI**: sem `INFOSIMPLES_TOKEN`, o app valida apenas o dígito verificador e informa que a consulta oficial não está configurada. Não há promessa de consulta oficial sem provedor.
4. **IA**: Gemini é o provedor gratuito principal. Sem `GEMINI_API_KEY`, o backend usa templates locais. DeepSeek é opcional.
5. **Nenhuma integração foi inventada**: o que não foi confirmado está marcado como Não confirmado.

## Variáveis de ambiente

- `SUPABASE_URL`, `SUPABASE_ANON_KEY`
- `SUPABASE_ACCESS_TOKEN`, `SUPABASE_DB_URL` (migrations)
- `KIWIFY_CLIENT_SECRET`, `KIWIFY_ACCOUNT_ID`, `KIWIFY_WEBHOOK_TOKEN`
- `GEMINI_API_KEY`, `GEMINI_MODEL`
- `INFOSIMPLES_TOKEN`
- `TELEGRAM_BOT_TOKEN`, `TELEGRAM_INTERNAL_SECRET`
- `MIXPANEL_TOKEN`
