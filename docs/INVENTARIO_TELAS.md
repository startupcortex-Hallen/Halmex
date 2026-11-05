# Inventário de Telas

Legenda de status: **Implementada**, **Parcial**, **Ausente no original**, **Extensão**.

| Tela | Rota Flutter | Status | Observações |
|---|---|---|---|
| Login | `/sign-in` | Implementada | E-mail/senha, mostrar senha, recuperação |
| Cadastro | `/sign-up` | Implementada | Nome da loja, e-mail, senha, trial |
| Recuperar senha | `/forgot-password` | Implementada | Envio de link |
| Visão Geral | `/` | Implementada | Meta, lucro, faturamento, estoque, ações rápidas |
| Produtos | `/produtos` | Implementada | Busca, filtros, tabela/cards, vender, editar, excluir |
| Novo produto | `/produtos/novo` | Implementada | Imagem, dados, custo, estoque, IMEI |
| Editar produto | `/produtos/editar/:id` | Implementada | Reutiliza formulário |
| Vendas | `/vendas` | Implementada | Busca, período, estatísticas, tabela/cards |
| Nova venda | `/vendas/nova` | Implementada | Produto, entrega, pagamento, garantia, fiado |
| Fiado | `/fiado` | Implementada | Filtros, saldo, receber, detalhes |
| Novo fiado | `/fiado/novo` | Implementada | Cliente, entrada, parcelas, descrição |
| Ordens de serviço | `/ordem-de-servico` | Implementada | Filtros, status, ações |
| Nova OS | `/ordem-de-servico/nova` | Implementada | Cliente, aparelho, serviço, prazo, valores |
| Garantias | `/garantias` | Implementada | Filtros, vencimento, nova garantia |
| Documentos | `/documentos` | Implementada | Modelos, geração de PDF |
| Relatório | `/relatorio` | Implementada | Período, produto, totais e detalhamento |
| Calculadora | `/calculadora` | Implementada | Custo, lote, margem, preço mínimo |
| Validador de IMEI | `/ferramentas/validador-imei` | Implementada | Guia, validação, resultado |
| Histórico IMEI | `/ferramentas/validador-imei/historico` | Implementada | Consultas anteriores |
| Monitoramento | `/monitoramento` | Implementada | Cards, ações, buscas recentes |
| Melhores oportunidades | `/monitoramento/melhores-oportunidades` | Implementada | Grid, filtros, salvar/descartar |
| Últimas oportunidades | `/monitoramento/ultimas-oportunidades` | Implementada | Grid por recência |
| Buscas programadas | `/buscas-programadas` | Implementada | CRUD, ativar/pausar, excluir |
| Nova busca | `/buscas-programadas/nova` | Implementada | Marketplace, filtros, frequência, modo |
| Editar busca | `/buscas-programadas/editar/:id` | Implementada | Reutiliza formulário |
| Oportunidades da busca | `/buscas-programadas/:id/oportunidades` | Implementada | Filtro por busca |
| Marketplace | `/repasses` | Implementada | Termos, aceite, anúncios, interesse |
| Minha loja | `/minha-loja` | Implementada | Identidade, dados, Pix, preview |
| Otimizador de anúncios | `/anuncios/otimizar` | Implementada | Histórico de gerações |
| Nova otimização | `/anuncios/otimizar/novo` | Implementada | IA Gemini + fallback local |
| Assinatura | `/assinatura` | Implementada | Plano, uso, planos, checkout |
| Configurações | `/configuracoes` | Implementada | Perfil, tema, Pix, emissor, atalhos |
| Como usar | `/como-usar` | Implementada | Guia por módulo |
| Termos | `/termos` | Implementada | Texto legal |
| Privacidade | `/politica-de-privacidade` | Implementada | Texto LGPD |
| Planos público | `/planos` | Implementada | Página pública de preços |
| Vitrine pública | `/loja/:slug` | Implementada | Loja, produtos, WhatsApp |
| Admin | `/admin` | Extensão | Protegido por `is_platform_admin`; original retorna 404 |
| Checkout retorno | `/checkout/retorno` | Ausente | Pode ser adicionado quando o checkout Kiwify estiver configurado |

## Componentes transversais

- Shell responsivo com sidebar, drawer mobile, header e botão de assistente.
- Painel de notificações.
- Menu do usuário.
- Diálogo QR Code PIX.
- Modal de onboarding.
- Design system (botões, cards, inputs, pills, badges, empty states).
- Tema claro/escuro.
- Acessibilidade por Semantics e áreas de toque de 44/48px.
