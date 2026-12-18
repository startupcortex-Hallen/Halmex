# Custos Operacionais

Valores de referência em 04/11/2026. Câmbio e preços podem mudar.

## Infraestrutura

| Item | Custo | Observação |
|---|---|---|
| Supabase Free | US$ 0 | 500 MB DB, 1 GB storage, pausa após 1 semana de inatividade |
| Supabase Pro | a partir de US$ 25/mês | 8 GB DB, 100 GB storage, backups diários, sem pausa |
| Compute Micro | US$ 10/mês | Incluído nos créditos do Pro |
| PITR | US$ 100/mês por 7 dias | Opcional para produção crítica |
| Domínio | ~R$ 40–60/ano | `.com.br` varia conforme registro |
| Hospedagem Flutter Web | US$ 0–20/mês | Cloudflare Pages/Vercel/Netlify |
| Google Play | US$ 25 único | Conta de desenvolvedor |
| Apple Developer | US$ 99/ano | Necessário para iOS |

## Pagamentos

| Item | Custo |
|---|---|
| Kiwify | 8,99% + R$ 2,49 por venda aprovada |
| Saque Kiwify | R$ 3,67 por saque (conferir na central) |
| Mensalidade Kiwify | R$ 0 |
| Mercado Pago | Taxas vigentes por meio de pagamento (cartão, Pix, boleto); conferir no painel MP |

Exemplo: venda de R$ 29,99 → taxa de aproximadamente R$ 5,18; líquido de aproximadamente R$ 24,81 antes de impostos.

O Mercado Pago não possui mensalidade no Checkout Pro; o custo varia conforme o meio de pagamento e o prazo de recebimento. O sandbox é gratuito.

## IA

### Gemini free tier
- Custo: R$ 0 dentro dos limites gratuitos do Google AI Studio.
- Limites variam por modelo/conta; confirmar no console.
- Fallback local: R$ 0, sem chamadas externas.

### DeepSeek (opcional)
- Flash input cache miss: US$ 0,15–0,30 por 1M tokens.
- Flash output: US$ 0,60–1,20 por 1M tokens.
- Com 30–300 usos/mês, custo típico abaixo de US$ 1.

## IMEI

| Provedor | Custo | Observação |
|---|---|---|
| Infosimples/Anatel | R$ 0,24/consulta (exemplo oficial) | Requer token; RPA |
| Fallback local | R$ 0 | Só valida dígito verificador; não consulta restrições |

Com planos de 10/30/100 consultas/mês, o custo máximo por usuário seria aproximadamente R$ 2,40 / R$ 7,20 / R$ 24,00/mês.

## Telegram e WhatsApp
- Telegram Bot API: gratuito.
- WhatsApp via link `wa.me`: gratuito.
- WhatsApp Business API: por conversa, requer aprovação da Meta; não confirmado no original.

## Analytics
- Mixpanel Free: até 1M eventos/mês.
- Growth: a partir de US$ 0/mês no plano base, com cobrança por volume acima de 1M eventos.
- Sentry: free tier para erros; opcional.

## Marketplaces
- OLX: RapidAPI `best-olx-brazil-scraper-free-1000-calls`; 1.000 chamadas/mês grátis, sem cartão.
- Facebook Marketplace: RapidAPI `best-facebook-scraper-free-200-calls`; 200 chamadas/mês grátis, sem cartão.
- Enjoei: endpoint GraphQL público do site; R$ 0.
- Apify: fallback legado opcional; Free tier descontinuado para este uso.
- Acima dos limites gratuitos, as fontes falham explicitamente; não há cobrança automática.

## Resumo mensal mínimo

| Cenário | Custo aproximado |
|---|---|
| Desenvolvimento/demo | R$ 0 |
| Produção inicial | US$ 25 (Supabase Pro) + domínio + Kiwify por venda |
| Produção com IMEI e IA | adicionar R$ 0,24/consulta e custo do provedor de IA |
| Produção com dados de marketplace | a orçar conforme provedor licenciado |
