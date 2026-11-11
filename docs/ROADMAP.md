# Roadmap

## Fase 0 — Fundação
- [x] Projeto Flutter criado.
- [x] Git inicializado.
- [x] Dependências.
- [x] `.gitignore` e `.env.example`.
- [x] Auditoria com Playwright.

## Fase 1 — Auditoria
- [x] Público.
- [x] Autenticado.
- [x] Screenshots e rede.
- [x] Rotas e estados.

## Fase 2 — Inventário
- [x] Telas.
- [x] Funcionalidades.
- [x] Rotas 404 documentadas.

## Fase 3 — APIs e custos
- [x] Matriz de integrações.
- [x] Custos.
- [x] Itens não confirmados.

## Fase 4 — Regras de negócio
- [x] Vendas, fiado, estoque, OS, garantias, planos, cotas, IA e IMEI.

## Fase 5 — Arquitetura
- [x] Documento de arquitetura.
- [x] Design system.
- [x] Router.
- [x] Providers.

## Fase 6 — Banco
- [x] Migration inicial.
- [x] RLS.
- [x] Funções atômicas.
- [x] Seeds de planos.
- [x] Aplicar no projeto Supabase (validado em 05/11/2026).

## Fase 7 — Auth e segurança
- [x] Login/cadastro/recuperação.
- [x] Sessão.
- [x] RBAC.
- [x] RLS no SQL.
- [ ] Testes de RLS no projeto real.
- [ ] Rate limiting adicional por IP.

## Fase 8 — Interfaces
- [x] Design system.
- [x] Shell responsivo.
- [x] Dashboard.
- [x] Auth.
- [x] Produtos.
- [x] Vendas.
- [x] Fiado.
- [x] OS.
- [x] Garantias.
- [x] Documentos.
- [x] Relatório.
- [x] Calculadora.
- [x] IMEI.
- [x] Radar.
- [x] Marketplace.
- [x] Minha loja.
- [x] Anúncios.
- [x] Assinatura.
- [x] Configurações.
- [x] Ajuda/legal.
- [x] Admin.
- [x] Vitrine pública.
- [x] Planos público.

## Fase 9 — CRUDs e regras
- [x] Produtos.
- [x] Vendas.
- [x] Fiado.
- [x] OS.
- [x] Garantias.
- [x] Buscas.
- [x] Oportunidades.
- [x] Configurações.
- [ ] Compras (não observado no original).
- [ ] Clientes como módulo separado (não observado no original).
- [ ] Financeiro como módulo separado (não observado no original).

## Fase 10 — Integrações
- [x] Gemini + fallback local.
- [x] DeepSeek opcional (adaptador previsto).
- [x] Kiwify webhook.
- [x] IMEI Infosimples + fallback.
- [x] Telegram.
- [x] Radar import.
- [ ] Conector licenciado de marketplaces.
- [ ] FCM/APNs no mobile.

## Fase 11 — Admin
- [x] Página protegida.
- [x] Visão geral.
- [x] Planos, cotas e integrações.
- [x] CRUD completo de usuários/lojas/pagamentos com credenciais administrativas.

## Fase 12 — Offline
- [x] Drift + outbox.
- [x] Sync pull/push parcial (produtos, vendas e fiado).
- [x] Cache isolado por conta e limpeza no logout.
- [~] Resolução de conflitos.
- [~] Testes.

## Fase 13 — Testes
- [x] Analyze.
- [x] Testes unitários iniciais.
- [x] Build web.
- [ ] Testes de widget/integração completos.
- [ ] Testes de RLS.
- [ ] Testes de concorrência.
- [ ] Testes de pagamentos.
- [ ] Testes de acessibilidade.
- [ ] Testes de responsividade.

## Fase 14 — Builds
- [x] Web.
- [x] Android assinado.
- [ ] iOS via CI macOS.
- [~] Deploy.
- [x] Ícones/splash finais.
