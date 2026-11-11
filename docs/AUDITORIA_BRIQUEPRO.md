# Auditoria do BriquePRO

> **Atualização 05/11/2026:** este documento registra a auditoria inicial. O estado atual, a execução do P0 e o que falta estão em `../AUDITORIA_BRIQUEPRO.md` e `../PLANO_IMPLEMENTACAO_BRIQUEPRO.md`.

Data da auditoria: 04/11/2026  
Método: análise de páginas públicas + sessão autenticada autorizada com Playwright  
Conta usada: conta de teste fornecida pelo proprietário  
Limite: nenhuma tentativa de contornar autenticação, acessar dados de outros lojistas ou executar ações destrutivas.

## 1. Stack observada

- Frontend original: Next.js (App Router), React, Tailwind CSS, PWA.
- Backend: Supabase (Auth, Postgres, Storage, Realtime e funções server-side).
- Tema padrão: escuro (`class="dark"`), com tema claro disponível.
- Tipografia: Sora (display), Outfit (números), Geist Mono (mono).
- Marca original: `#2bcc7c`.
- O projeto reconstrói o comportamento e o layout em Flutter, com marca white-label.

## 2. Tokens visuais extraídos

| Token | Valor observado |
|---|---|
| Primária | `#2bcc7c` |
| Hover | `#3ad78d` |
| Ativa | `#22b872` |
| Fundo escuro | `#111111` |
| Superfícies | `#161616`, `#1f1f1f`, `#222222` |
| Texto principal | `#f9fdf9` |
| Texto secundário | `#ccd3cc` |
| Texto muted | `#aab2aa` |
| Borda escura | `#ffffff21` / `#ffffff33` |
| Fundo claro | `#f6f7f5` |
| Raio base | `8px` |
| Toque mínimo | `44px` |
| Botão | `48px` |
| Padding mobile | `20px` |
| Padding desktop | `24px` |
| Duração de animação | `220ms` |
| Fonte display | Sora |
| Fonte numérica | Outfit |
| Fonte mono | Geist Mono |

## 3. Rotas e telas encontradas

### Autenticação
- `/sign-in`
- `/sign-up`
- `/forgot-password`

### App autenticado
- `/` — Visão Geral (dashboard)
- `/produtos`, `/produtos/novo`
- `/vendas`, `/vendas/nova`
- `/fiado`, `/fiado/novo`
- `/ordem-de-servico`, `/ordem-de-servico/nova`
- `/garantias`
- `/documentos`
- `/relatorio`
- `/calculadora`
- `/minha-loja`
- `/monitoramento`
- `/monitoramento/melhores-oportunidades`
- `/monitoramento/ultimas-oportunidades`
- `/buscas-programadas`, `/buscas-programadas/nova`
- `/buscas-programadas/:id/oportunidades`
- `/ferramentas/validador-imei`
- `/ferramentas/validador-imei/historico`
- `/repasses` (Marketplace)
- `/anuncios/otimizar`, `/anuncios/otimizar/novo`
- `/assinatura`
- `/configuracoes`
- `/como-usar`
- `/termos`
- `/politica-de-privacidade`

### Rotas testadas que retornaram 404
`/admin`, `/marketplace`, `/notificacoes`, `/indicacoes`, `/suporte`, `/clientes`, `/compras`, `/financeiro`, `/metas`, `/dashboard`, `/oportunidades`.

Essas rotas não foram inventadas na reconstrução. O painel administrativo foi implementado como extensão interna protegida por `is_platform_admin`.

## 4. Comportamentos observados

- Modal de onboarding “Junte-se ao grupo” no primeiro acesso, com opções “Agora não” e “Entrar no grupo”.
- Sidebar desktop com seções: Ferramentas, Meu negócio, Oportunidades, Configurações, Ajuda.
- Header mobile com menu hamburguer, título central e sino de notificações.
- Botão flutuante “Assistente de negociação”.
- Botão de instalação PWA no mobile.
- Cards de estatística com valores monetários e ícones.
- Tabelas desktop viram cards no mobile.
- Filtros em pills, busca com ícone, seleção de período.
- Empty states com ícone, texto e CTA.
- Modais e bottom sheets para ações rápidas.
- Feedback por toast/snackbar.
- Tema escuro por padrão, com alternância para claro.

## 5. Integrações observadas

| Fornecedor | Uso | Status |
|---|---|---|
| Supabase | Auth, banco, storage, realtime | Confirmado |
| Kiwify | Checkout, assinaturas e webhooks | Confirmado |
| Mixpanel | Analytics e session replay | Confirmado |
| Telegram | Alertas e suporte | Confirmado |
| WhatsApp | Suporte e contato | Confirmado |
| OLX | Fonte do Radar / anúncios | Conector server-side via RapidAPI (plano free, 1.000 chamadas/mês); requer `RAPIDAPI_KEY` |
| Facebook Marketplace | Fonte do Radar | Conector server-side via RapidAPI (plano free, 200 chamadas/mês); valida localidade e cidade |
| Enjoei | Fonte do Radar | Endpoint GraphQL do site validado; coletor real implementado |
| Anatel / Infosimples | Consulta de IMEI | Candidato; fornecedor original não confirmado |
| Gemini | IA de anúncio e negociação | Implementado como alternativa gratuita |
| DeepSeek | IA | Adaptador opcional; não obrigatório |
| FCM/APNs | Push | Planejado para build mobile |

## 6. Limitações e riscos

- O Enjoei usa endpoint GraphQL do site e foi validado com anúncios reais. OLX e Facebook usam os atores gratuitos da RapidAPI, no servidor, com filtro rígido de cidade, cache de localidade do Facebook e chaves fora do APK. Sem `RAPIDAPI_KEY` (ou, no legado, `APIFY_TOKEN` + actors), a fonte falha explicitamente e não simula resultados.
- O validador de IMEI oficial depende de provedor autorizado. Sem `INFOSIMPLES_TOKEN`, o app só valida o dígito verificador e informa que a consulta oficial não está configurada.
- O original usa Kiwify; os links de checkout originais não foram reutilizados. É necessário configurar a conta Kiwify do proprietário.
- O build iOS não é possível nesta máquina Windows; a estrutura está pronta para CI macOS.
- A vitrine pública em Flutter Web tem SEO limitado. Para produção comercial, avaliar vitrine SSR separada.
- Nenhum código-fonte proprietário foi copiado. A reconstrução é white-label, com layout e comportamento equivalentes.

## 7. Terceira rodada — 08/11/2026

- Vitrine pública com RPCs seguras e link compartilhável; `web/404.html` para rotas diretas.
- Offline isolado por conta, limpeza no logout, período e dashboard local.
- Reset de senha com deep link e tela de nova senha.
- Checkout honesto, limites do Radar no banco, IA/IMEI transparentes e Telegram via trigger.
- `flutter analyze` limpo e 16 testes unitários passando.
- Migrations novas ainda precisam ser aplicadas no Supabase; deploy Web/APK e secrets dependem de credenciais.
