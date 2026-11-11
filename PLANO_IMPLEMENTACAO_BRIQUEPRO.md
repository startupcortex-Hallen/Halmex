# Plano de Implementação BriquePRO

Atualizado em: 05/11/2026
Legenda: [ ] pendente, [~] em andamento, [x] concluído, [!] bloqueado por credencial/fonte externa.

## P0 — Infraestrutura, segurança e operação real

- [x] Commit inicial de rollback.
- [x] Aplicar migration inicial no Supabase vazio.
- [x] Criar buckets, planos e policies de Storage.
- [x] Publicar as 6 Edge Functions.
- [x] Criar `.env` real (URL + ANON key + APP_ENV=prod), não commitado.
- [x] Configurar Auth: site URL, redirects e confirmação de e-mail.
- [~] Configurar secrets externos: Gemini, Kiwify, Infosimples e Telegram (sem credenciais ainda).
- [x] Corrigir manifesto Android: INTERNET, permissões e label BriquePRO.
- [x] Configurar assinatura release e script de build APK.
- [x] Corrigir build Web/PWA e manifest.
- [x] Migration de segurança: Storage por loja/usuário.
- [x] Migration de segurança da vitrine: RPC pública sem custo/IMEI/notas internas.
- [x] Corrigir `create_sale`: data, custo server-side e idempotência.
- [x] Corrigir consistência financeira inicial de fiado.
- [x] Validar cotas/limites de plano no servidor (marketplace, IA, IMEI e agora Radar).
- [x] Smoke test real com duas lojas, CRUD, imagens, venda, meta, marketplace e RLS.
- [x] `flutter analyze`, `flutter test` e builds Web/APK.
- [x] Testar APK real no emulador.
- [x] Limpar usuários/dados de teste.

## P1 — Paridade funcional

### Período, metas e relatórios

- [x] `selectedPeriodProvider` aplicado em Dashboard, Vendas, Fiado e Relatório.
- [x] Série do dashboard respeitando o período.
- [x] Meta mensal persistida por loja/mês.
- [x] Relatório com período + produto + totais corretos.
- [ ] Testes de widget/integração de períodos e metas.

### Produtos e imagens

- [x] Gastos adicionais e custo total.
- [x] Local do produto.
- [x] Campos específicos (marca, modelo, condição, armazenamento, RAM, bateria e dual chip).
- [~] Categoria dinâmica por tipo; hoje é texto livre com campos específicos fixos.
- [~] Descrição rica para vitrine; detalhes internos implementados, editor rico pendente.
- [x] Duplicar produto e histórico de vendas.
- [x] Paginação (10 por página) e filtros de produtos.
- [~] Galeria múltipla no formulário; exibição na vitrine pública pendente.
- [x] Validação de 5 MB por imagem.
- [ ] Compressão/redimensionamento adicional de imagens.
- [x] Botão de publicar no marketplace dentro do produto.
- [ ] Importar catálogo/fotos original (aguardando autorização).

### Vendas, fiado, OS, garantias e documentos

- [x] Data da venda persistida e custo correto.
- [ ] Detalhe da venda, comprovante e imagem para redes.
- [~] Fiado: criação, recebimento e período; detalhe/cobrança/recibo pendentes.
- [~] OS: criação/status; detalhe/comprovante/lembretes pendentes.
- [~] Garantias: criação/filtros; detalhe/cancelamento/aviso pendentes.
- [x] Documentos automáticos por venda/fiado/OS, persistência da emissão e compartilhamento em PDF.

### Radar, marketplace, IA e IMEI

- [~] Busca com geolocalização/raio, termos manuais, notificar até e frequência por plano.
- [x] Link “Ver oportunidades” corrigido.
- [~] Executar agora, pausar, editar e excluir.
- [x] Importar oportunidade como produto (RPC + UI) e teste real no Supabase.
- [!] Agendador/coletor autorizado de marketplaces.
- [x] Marketplace real com termos, feed entre lojas, contato e limite.
- [~] Assistente: Edge Function publicada; fallback local; conversas estruturadas pendentes.
- [x] Otimizador com gerações salvas no Supabase.
- [x] Cotas separadas de IA (assistente/anúncio).
- [x] IMEI com histórico deduplicado; provedor oficial opcional.

### Loja, configurações e assinatura

- [x] Galeria de até 12 fotos da loja.
- [x] Endereço, tema e cores da vitrine.
- [x] Título, bio e sync de estoque.
- [~] Perfil real, Telegram, localização, push e preferências: preferências de notificação e tema persistente implementados; Telegram com entrega via trigger e Vault; push/e-mail/WhatsApp aparecem como “Em breve”.
- [x] Tema persistente.
- [~] Checkout Kiwify e cotas/webhook testados (funções prontas; sem credenciais; UI mostra “Checkout em configuração”).
- [~] Push/Telegram e lembretes diários (Telegram implementado no servidor; FCM/e-mail/WhatsApp bloqueados por credencial).
- [~] Offline: outbox, sync manual e sync automático ao reconectar; cache isolado por conta, período e dashboard local; conflitos pendentes.
- [x] Links “Grupo WhatsApp” e “Seja sócio” com ação configurável; ocultos quando não configurados.
- [x] Link público da vitrine com copiar/compartilhar/abrir e fallback `404.html`.
- [x] Reset de senha com deep link (`briquepro://reset-password`) e tela de nova senha.

## P2 — Paridade visual

- [ ] Revisar Dashboard, Produto, Buscas, Marketplace, Minha loja e Documentos.
- [ ] Página de planos com comparativo e FAQ.
- [~] Estados vazios, loading, feedbacks, tabelas/cards e responsividade.
- [x] PWA: nome, ícones, splash, tema e meta tags.
- [ ] SEO da vitrine pública.
- [ ] Acessibilidade e contraste completos.
- [ ] Testes visuais desktop/mobile.

## P3 — Produção

- [x] APK release assinado.
- [~] Deploy Web/PWA com domínio e HTTPS (build pronto; deploy pendente).
- [ ] Backup/restore, monitoramento e alertas.
- [ ] Testes de regressão semanais.
- [ ] Performance, armazenamento e custos.
- [~] Documentação final atualizada.


## Extensão Admin (não existe no original)

- [x] Edge Function `admin-api` com validação de `is_platform_admin`, service role no servidor e auditoria.
- [x] RPC `admin_overview` e índices administrativos.
- [x] Rota `/admin` restrita a administradores; entrada na sidebar apenas para admins.
- [x] Aba Visão geral com métricas reais.
- [x] CRUD de usuários: listar, criar, editar, promover/remover admin, banir, resetar senha e excluir.
- [x] CRUD de lojas: listar, criar, editar, suspender e restaurar.
- [x] CRUD de planos: criar, editar, ativar/desativar e excluir.
- [x] CRUD de assinaturas: criar manual, editar status/plano/vencimento, cancelar e reativar.
- [x] Pagamentos: listar, criar manual, reembolsar e visualizar payload.
- [x] Uso e cotas: listar, ajustar e zerar.
- [x] Radar: listar, ativar/pausar e excluir buscas.
- [x] Marketplace: listar, aprovar, pausar, rejeitar e excluir anúncios.
- [x] Indicações: listar, criar, alterar status e excluir.
- [x] Broadcast de notificações com histórico.
- [x] Webhooks: listar e inspecionar.
- [x] Auditoria: listar e detalhar antes/depois.
- [x] Integrações: status de configuração sem expor secrets.
- [x] Configurações: CRUD de `app_settings`.
- [x] Teste de segurança: usuário comum recebe 403 no `admin-api`.
- [x] Teste real do `admin-api`: overview, usuários, planos, lojas, assinatura, uso, pagamento e auditoria.
- [x] UI admin renderizada no emulador com dados reais.
- [x] Detalhe da loja com abas de resumo, membros, assinatura, pagamentos e uso.
- [x] CRUD de membros pela UI (adicionar/remover).
- [x] Exportação CSV nas listagens principais do admin.
- [x] Exclusão de webhooks e auditoria pela UI (com confirmação e auditoria da exclusão).
- [x] Cadastro write-only de secrets de integração pela UI; valores nunca são exibidos.
- [!] Edição de payload de webhook e de registros de auditoria: mantida bloqueada por integridade; exclusão disponível.
## Dependências externas

- [!] Kiwify: conta, checkout URLs e webhook token.
- [!] Gemini/OpenAI: chave de IA.
- [!] Infosimples/Anatel: token oficial de IMEI.
- [!] Telegram/FCM: bot token, chat e projeto Firebase.
- [x] Radar Enjoei real: coletor GraphQL, imagens, filtros de status, importação como produto, contagem por busca e anti-duplicidade.
- [x] Agendador: verificação a cada 5 minutos, frequência por busca e modo manual sem execução automática.
- [x] Conectores OLX e Facebook via RapidAPI (planos gratuitos) implementados no servidor, com filtro rígido de cidade, chaves fora do APK e busca unificada "Todas". Apify mantido como fallback legado.
- [x] Validado ao vivo: "bicicleta" em Barreiras retornou 45 anúncios reais (OLX 2, Facebook 25, Enjoei 18), todos na cidade, com imagens e URLs originais; resultado parcial e agendador também testados.
- [!] Mercado Livre: o ator fornecido não aceita termo/cidade; fora do Radar por cidade até haver ator compatível.
- [!] iOS: macOS/CI.
- [!] PAT Supabase expira em 24h; renovar se necessário.

## Decisões do proprietário

- [x] Autorizar uso do projeto Supabase atual.
- [ ] Autorizar importação do catálogo/vendas/fotos da conta original.
- [ ] Confirmar marca/identidade white-label ou direitos sobre BriquePRO.
- [ ] Validar em produção cidades adicionais do Facebook (o resolvedor de localidade usa cache e busca autorizada).

## Registro de execução

| Data | Etapa | Resultado |
|---|---|---|
| 05/11/2026 | Auditoria | Backend vazio, demo e falhas críticas identificados |
| 05/11/2026 | P0 | Schema, buckets, funções, Auth, APK release e smoke test concluídos |
| 05/11/2026 | P1 parcial | Período, meta, produto/extras, marketplace, IA persistente, IMEI dedupe e sync automático |
| 05/11/2026 | Testes | Analyze limpo, 11 testes, Web/APK e emulador Pixel_8 com CRUD real |
| 05/11/2026 | Segunda rodada | Documentos automáticos, galeria/endereço/tema, comprovantes, importar oportunidade, cotas de IA e preferências |
| 05/11/2026 | Testes extras | 12 testes unitários; smoke de documentos/Storage, importação de oportunidade, store_photos e cotas |
| 05/11/2026 | Limpeza | Contas/dados de teste removidos; app final na tela de login |
| 08/11/2026 | Terceira rodada | Vitrine pública segura, offline por conta, deep link de reset, checkout honesto, limites do Radar, IA/IMEI transparentes, Telegram e link público |

## Terceira rodada — 08/11/2026

Concluído no código:

- Migration `20261108000000_public_storefront_security.sql`: RPCs públicas `public_storefront` e `public_storefront_products`, remoção da leitura anônima direta de `stores`/`products` e helper para fotos da vitrine.
- Migration `20261108001000_radar_plan_limits.sql`: limite de buscas simultâneas e frequência mínima por plano no banco.
- Migration `20261108002000_telegram_notifications.sql`: entrega de notificações via Telegram usando Vault + `pg_net`.
- Cache/outbox offline com `user_id`, limpeza no logout, filtro de período nos fallbacks e dashboard offline calculado localmente.
- Reset de senha com `redirectTo`, intent filter Android, URL scheme iOS e tela `/reset-password`.
- Checkout sem URL agora exibe estado honesto; planos públicos não usam mais dados de demonstração.
- Link público da vitrine em Minha loja (copiar, compartilhar e abrir) e `web/404.html` para rotas diretas.
- IA e IMEI não engolem mais erro de cota; o IMEI usa o campo `regular` e informa quando a consulta é local.
- Contatos de suporte vazios deixam de gerar links falsos.
- `scripts/prepare_dart_defines.ps1` para rodar pelo IDE com as chaves públicas.
- Testes unitários novos para link público e resultado de IMEI.

Ainda depende de aplicação/credenciais:

- Aplicar as três migrations no Supabase de produção (`supabase db push` ou SQL Editor).
- Configurar Redirect URLs no Supabase Auth (`PUBLIC_APP_URL` e `briquepro://reset-password`).
- Publicar `radar-run`, `admin-api`, `telegram-notify` e demais Functions alteradas.
- Cadastrar `RAPIDAPI_KEY`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_INTERNAL_SECRET` e o segredo `telegram_internal_secret` no Vault.
- Cadastrar checkout Kiwify dos planos.
- Rebuildar e republicar Web (com `PUBLIC_APP_URL`) e APK.
- Testes de widget/integração/RLS automatizados e resolução de conflitos offline continuam pendentes.

