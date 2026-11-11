# Auditoria BriquePRO — 05/11/2026

Auditoria executada contra o projeto local e a conta autorizada do BriquePRO original.
Nenhuma credencial ou token é registrada neste documento.

## 1. Diagnóstico inicial

Antes da execução, o projeto Supabase configurado estava vazio:

- 0 tabelas no schema `public`
- 0 usuários em `auth.users`
- 0 buckets e 0 objetos no Storage
- 0 funções no schema `public`
- 0 Edge Functions publicadas
- `.env` ausente

O APK release existente rodava em modo demonstração, sem `INTERNET` no manifesto principal e assinado com chave debug.
Nenhuma operação real persistia.

## 2. Original verificado ao vivo

Conta autorizada, plano Avançado/PRO, com:

- 37 produtos
- 37 vendas
- 1 busca programada
- 60 oportunidades
- 0 OS, 0 fiados e 0 garantias no momento da auditoria

Rotas inexistentes no original (404): `/clientes`, `/compras`, `/financeiro`, `/metas`, `/notificacoes`, `/indicacoes`, `/suporte`, `/admin`, `/dashboard`, `/oportunidades`.
Esses módulos não devem ser criados para paridade.

### Funcionalidades confirmadas no original

| Módulo | Funcionalidades |
|---|---|
| Auth | login, cadastro, recuperação de senha |
| Dashboard | meta, lucro, faturamento, investimento, estoque, vendidos, gráfico, período, vendas recentes, oportunidades |
| Produtos | CRUD, duplicar, excluir, busca, filtros, paginação, foto, custo base + gastos extras, local, categoria com campos específicos, descrição rica, detalhes internos, histórico de vendas, anunciar no marketplace |
| Vendas | à vista, fiado, dinheiro + item, entrega, garantia, data, filtros por período, imagem para redes |
| Fiado | entrada, parcelas, vencimentos, recebimentos, período |
| OS | cliente/CPF, aparelho/IMEI, serviço, estado de entrada, prazo, valor, status |
| Garantias | cadastro manual, filtros ativas/vencendo/expiradas |
| Documentos | 9 modelos, preenchimento automático por venda/fiado/OS, PDF e envio |
| Relatório | período, produto, investimento, faturamento, lucro, margem |
| Calculadora | custo base, extras, lote, margem, preço praticado, preço mínimo, lucro, margem real, diferença para meta |
| IMEI | consulta, histórico deduplicado, cota por plano |
| Radar | marketplace, termo, faixa de preço, localização/geolocalização, raio, frequência por plano, termos manuais, executar agora, importar como produto |
| Marketplace | termos, listagens entre revendedores, contato via WhatsApp |
| Minha loja | logo, capa, galeria de 12 fotos, endereço, tema, cores, título, bio, sync de estoque |
| Configurações | perfil, banco/PIX, emissor, tema, push, WhatsApp (em manutenção), Telegram, localização, assinatura, suporte |
| IA | assistente com conversas/recomendação estruturada; otimizador com gerações salvas |
| Assinatura | mensal, trimestral, anual, cotas e Kiwify |

## 3. Matriz de paridade inicial

| Módulo | Antes da correção | Situação |
|---|---|---|
| Login/cadastro/reset | demo; produção sem schema/usuários | Quebrada em produção |
| Dashboard | demo; período/meta sem persistência | Parcial |
| Produtos | CRUD em memória; 1 foto; sem extras/local/categoria/histórico | Parcial/Simulado |
| Vendas | memória; data ignorada no RPC | Parcial |
| Fiado | memória; período sem efeito | Parcial |
| OS | memória; sem detalhe/comprovante | Parcial |
| Garantias | memória; sem detalhe/lembrete | Parcial |
| Documentos | PDF manual | Parcial |
| Relatório | período sem efeito | Quebrada |
| Calculadora | fórmulas básicas; sem diferença para meta | Parcial |
| IMEI | demo fake; fallback Luhn; sem dedupe | Simulada |
| Radar | UI em memória; link quebrado; sem coletor | Visual apenas |
| Marketplace | snackbar fake; WhatsApp fixo | Simulada |
| Minha loja | logo/capa/básico | Parcial |
| Configurações | básico; sem Telegram/localização/push | Parcial |
| IA assistente | respostas fixas; fallback sem persistência | Simulada |
| Otimizador | salvava só em memória | Simulada |
| Assinatura/Kiwify | planos demo; sem checkout | Bloqueada |
| Notificações/push/Telegram | painel demo | Ausente/Parcial |
| Offline/sync | código existente; sem sync automático | Parcial |
| APK | demo; sem INTERNET; debug key | Quebrada |
| Web/PWA | manifest default | Parcial |

## 4. Problemas críticos encontrados

### Segurança e infraestrutura

1. Supabase vazio.
2. APK/Web em modo demo por ausência de chave.
3. Manifest release sem `INTERNET`.
4. Release assinado com chave debug.
5. Policies de Storage amplas: qualquer autenticado podia escrever/ler arquivos de outra loja.
6. Bucket `documents` legível por qualquer autenticado.
7. Sem rate limiting, captcha ou auditoria efetiva.
8. Reset de senha sem deep link; `site_url` em localhost.
9. PAT e credenciais de auditoria devem ser rotacionados.

### Dados e regras

10. `create_sale` ignorava a data escolhida.
11. `create_sale` confiava no custo enviado pelo cliente.
12. Sem idempotência no replay offline.
13. Cotas/limites de plano não eram validados no servidor.
14. Venda fiada gerava receita integral e recebimento gerava nova receita.
15. Tabelas `financial_transactions`, `documents`, `ai_generations`, `marketplace_listings`, `notification_preferences`, `referrals`, `app_settings` não eram usadas pelo app.

### Funcionalidades

16. Filtro de período decorativo.
17. Meta mensal em memória.
18. Link `/buscas-programadas//oportunidades` quebrado.
19. “Grupo WhatsApp” sem ação.
20. Marketplace simulado.
21. Radar sem coletor/agendador.
22. IA/otimizador sem persistência.
23. Documentos sem preenchimento automático/persistência.
24. IMEI demo fake e histórico sem dedupe.
25. Produto sem extras, local, campos específicos, descrição rica, duplicar, histórico, paginação e remoção de foto.
26. Imagens sem validação real/compressão; galerias ausentes.
27. Sem push/Telegram.
28. Assinatura sem checkout Kiwify.
29. Configurações incompletas.
30. Offline sem sync automático.
31. PWA default.
32. Testes insuficientes.

## 5. Auditoria de imagens

- Produto originalmente com uma foto, sem galeria múltipla.
- Upload via câmera/galeria/URL, sem validação de 5 MB.
- Loja sem galeria de 12 fotos, endereço, tema e cores.
- Demo usava fotos genéricas do Unsplash e uploads em base64 na memória.
- Produção sem buckets antes da correção.
- Seed com URLs externas, não armazenadas no Supabase.

## 6. Auditoria do APK inicial

- Artefato ~70 MB.
- Modo demo.
- Sem `INTERNET`.
- Assinatura debug.
- Label `brique_pro`.
- Sem FCM/APNs, notificações ou localização.
- Offline inativo no demo.

## 7. Itens não verificados no original

- Detalhes operacionais de OS/fiado/garantias com dados.
- Marketplace após aceite.
- Kiwify/webhook real.
- IMEI oficial.
- Push/Telegram/WhatsApp.
- [x] Coletor interno do Radar (Enjoei real + agendamento via pg_cron).
- iOS.

## 8. Estado após a execução do P0

### Funcionando de ponta a ponta

- Login/cadastro no Supabase real.
- Dashboard com dados reais e período.
- Meta mensal persistida por mês.
- Produtos com gastos extras, custo total, local e campos específicos.
- Upload de foto e galeria múltipla no formulário.
- Venda atômica com data, custo server-side, idempotência e estoque.
- Fiado e recebimento (backend/telas existentes).
- Buckets e policies de Storage por loja.
- Marketplace real com termos, feed entre lojas e limite de plano.
- IMEI com histórico deduplicado.
- Otimizador salvando gerações.
- Offline com sync manual e automático ao reconectar.
- APK release real, Web build e PWA atualizada.

### Testes reais executados

- Duas lojas criadas; Loja B não leu loja A/produto A (RLS).
- Upload na loja A retornou 200; upload cruzado da loja B retornou 400.
- Venda repetida com o mesmo `client_mutation_id` retornou a mesma venda e não baixou estoque duas vezes.
- Venda manteve `sold_at=2026-01-15`, `cost_cents=1100` e estoque 4.
- Meta mensal retornou 500000 após RPC.
- Marketplace: anúncio da loja A apareceu no feed da loja B.
- APK no Pixel_8: login real, dashboard, produto criado pela UI, venda de R$ 20 registrada, estoque/dashboard atualizados e marketplace real exibido.
- Contas/dados de teste removidos ao final.

### Builds e assinatura

- `flutter analyze`: sem issues.
- `flutter test`: 11 testes passando.
- `flutter build web --release`: sucesso.
- `flutter build apk --release`: sucesso (67,0 MB).
- `aapt`: `INTERNET`, `POST_NOTIFICATIONS`, localização, câmera e rede.
- `apksigner`: certificado BriquePRO, não debug.
- APK final reinstalado no Pixel_8 e app limpo na tela de login.

## 9. O que ainda falta

- Documentos auto-preenchidos por venda/fiado/OS, com persistência e compartilhamento.
- Galeria de 12 fotos da loja, endereço, tema/cores e sync da vitrine.
- Descrição rica, duplicar produto, histórico de vendas e paginação completa.
- Detalhes/comprovantes de venda, fiado, OS e garantias.
- [x] Radar com coletor real do Enjoei, agendamento por frequencia (15/30/60/120 min), imagens reais, filtros de status, importacao como produto e protecao contra duplicidade. OLX/Facebook dependem de fonte autorizada.
- Push/Telegram, preferências e lembretes diários.
- Checkout Kiwify e chaves de IA/IMEI.
- Offline com resolução de conflitos.
- Importação autorizada do catálogo/fotos original.
- Testes de widget/integração, RLS automatizado e regressão visual.
- CSP/rate limit/captcha e auditoria de operações.

## 9.1 Atualizações da segunda rodada

Implementado e compilado:

- Documentos com seleção de venda/fiado/OS, preenchimento automático, geração de PDF, compartilhamento e registro em `documents` + Storage privado.
- Loja com galeria de até 12 fotos, endereço, título, bio, tema, cor de destaque e sync de estoque; vitrine pública usa os campos e filtra estoque.
- Produto com galeria múltipla, gastos extras, local, campos específicos, detalhes internos, duplicar, histórico de vendas e paginação de 10 por página.
- Comprovantes rápidos em Vendas, Fiado, OS e Garantias via PDF compartilhável.
- Importar oportunidade como produto via RPC e UI; teste real confirmou produto criado no Supabase.
- Cotas de IA separadas (`ai_chat` e `ai_ads`), `my_usage` com 5 linhas e funções atualizadas.
- Builds finais: analyze limpo, 12 testes passando, Web e APK (67,9 MB) gerados e APK reinstalado no Pixel_8.
- Preferências de notificação persistidas em `notification_preferences` e tema persistido via `shared_preferences`.
- Documento de teste: upload 200 no bucket privado e registro em `documents`.
- Oportunidade importada como produto e `my_usage` com 5 linhas (busca, IMEI, IA chat, IA anúncio, anúncios).
- Nenhum usuário/loja/produto de teste restante no banco.

Testes adicionais executados no Supabase:

- `store_photos` inserida e lida com RLS.
- Oportunidade importada como produto com custo/preço.
- `my_usage` retornou Busca, IMEI, IA de negociação, IA de anúncio e Anúncios.
- Usuário de teste removido ao final.

Ainda pendente/bloqueado:

- Push/Telegram reais e lembretes diários dependem de bot token/FCM.
- OLX/Facebook dependem de fonte autorizada; coletor Enjoei e agendador estao implementados e testados.
- Checkout Kiwify depende de conta e URLs.
- Offline com resolução manual de conflitos.
- Importação do catálogo/fotos original.
- Testes de widget/integração/regressão visual automatizados.
- Tema persistente e preferências de notificação: implementados; envio real de push/Telegram continua dependente de FCM/bot.

## 9.2 Extensão Admin (não existe no original)

O original não expõe `/admin` (404). Foi criado um módulo próprio, restrito a `profiles.is_platform_admin`:

- Edge Function `admin-api` com validação do admin no banco, service role somente no servidor e auditoria de ações.
- RPC `admin_overview` e índices administrativos.
- Entrada “Painel admin” na sidebar apenas para admins.
- Abas: Visão geral, Usuários, Lojas, Planos, Assinaturas, Pagamentos, Uso e cotas, Radar, Marketplace, Indicações, Notificações/Broadcast, Webhooks, Auditoria, Integrações e Configurações.
- CRUD real: usuários (criar/editar/promover/banir/resetar/excluir), lojas (criar/editar/suspender/restaurar), planos, assinaturas, pagamentos manuais/estornos, cotas, buscas, anúncios, indicações, broadcasts e `app_settings`.
- Webhooks e auditoria podem ser excluidos com confirmacao e novo registro de auditoria; secrets sao write-only e nunca exibidos.
- Teste de segurança: usuário comum recebe **403** no `admin-api`.
- Teste real: overview, usuários, criação/edição/exclusão de plano, criação de usuário + loja, assinatura trial, ajuste de cota, pagamento manual e auditoria.
- UI do admin validada no emulador com dados reais (visão geral, usuários e planos).
- Builds finais: analyze limpo, 12 testes passando, Web e APK release (67,9 MB).
- Teste de segurança: usuário comum recebeu 403 no `admin-api`; contas de teste removidas ao final.

Completado depois da primeira versão do admin:

- Detalhe da loja com abas Resumo, Membros, Assinatura, Pagamentos e Uso.
- CRUD de membros pela UI.
- Exportação CSV em usuários, lojas, planos, assinaturas, pagamentos, uso, radar, indicações e auditoria.
- Exclusão de webhooks e registros de auditoria com confirmação e novo registro de auditoria.
- Cadastro write-only de secrets de integração pela UI, sem exibir valores.
- Radar real para Enjoei com importação de anúncios, imagens corrigidas, filtros de status e agendamento via `pg_cron` + `pg_net` a cada 5 minutos, respeitando a frequência de cada busca.
- Teste real do Radar: 30 anúncios do Enjoei importados por execução, imagens HTTP 200, status preservado entre execuções, importação para o estoque e exclusão de busca removendo suas oportunidades.
- Agendador testado: busca vencida executou, busca recente e busca manual foram ignoradas; cron `brique-radar-scheduler-5m` ativo.
- Teste real "bicicleta" em Barreiras: OLX 2, Facebook 25 e Enjoei 18 anúncios após filtro; 0 fora de Barreiras, 0 sem URL e imagens válidas (HTTP 200). Resultado parcial confirmado com Facebook inválido: OLX/Enjoei continuaram e o erro ficou isolado.
- Agendador executou a busca "Todas" com 49 itens e status DONE; cron `brique-radar-scheduler-5m` ativo.

OLX e Facebook Marketplace possuem conectores reais implementados no servidor: OLX via `best-olx-brazil-scraper-free-1000-calls` e Facebook via `best-facebook-scraper-free-200-calls`, ambos no plano gratuito da RapidAPI, com filtro rígido de cidade e cache de localidade do Facebook. Cadastre `RAPIDAPI_KEY` em Painel admin > Integrações; sem a chave, a busca falha de forma explícita e o agendador ignora a fonte. `APIFY_TOKEN`/`OLX_ACTOR_ID`/`FACEBOOK_ACTOR_ID` seguem como fallback legado. O ator do Mercado Livre fornecido não aceita palavra-chave/cidade e ficou fora do Radar por cidade. Kiwify e demais secrets também dependem de credenciais válidas.

## 10. Critério de paridade

A paridade só poderá ser declarada quando os itens acima estiverem implementados e testados, com evidências de persistência, RLS, imagens, cálculos, APK e Web.

## 11. Terceira rodada — 08/11/2026

Correções aplicadas no código nesta rodada:

- Vitrine pública passou a usar RPCs (`public_storefront` e `public_storefront_products`) que não expõem custo, IMEI, notas internas, PIX ou banco; a leitura anônima direta de `stores`/`products` foi removida.
- Cache e outbox offline agora são isolados por `user_id` e apagados no logout; período e dashboard offline foram corrigidos.
- Reset de senha ganhou `redirectTo`, deep link Android/iOS e tela de nova senha.
- Links de suporte deixam de apontar para números placeholder: ficam ocultos até serem configurados.
- Checkout sem URL mostra “Checkout em configuração” em vez de erro; planos públicos não usam mais dados de demonstração.
- Minha loja ganhou link público com copiar/compartilhar/abrir, e `web/404.html` cobre rotas diretas no GitHub Pages.
- Limites de buscas simultâneas e frequência do Radar são impostos por trigger no banco.
- IA e IMEI não mascaram mais cota esgotada; o IMEI usa o campo `regular` e indica quando é verificação local.
- Telegram recebe notificações por trigger/`pg_net` quando o bot e o Vault estão configurados; push/e-mail/WhatsApp aparecem como “Em breve”.
- `flutter analyze` sem issues e `flutter test` com 16 testes passando.

Pendências que dependem de aplicação/credenciais:

- Aplicar as migrations `20261108000000`, `20261108001000` e `20261108002000` no Supabase real.
- Configurar Redirect URLs no Auth, publicar Functions e cadastrar secrets (RapidAPI, Telegram, Kiwify).
- Rebuildar e republicar Web/APK com `PUBLIC_APP_URL`.
- Conflitos offline e testes de widget/integração/RLS automatizados.

## 12. Verificação da terceira rodada

- `flutter analyze`: No issues found.
- `flutter test`: 16 testes passando.
- `flutter build web --release`: gerado em `build/web` com `404.html`.
- Nenhuma migration foi aplicada automaticamente porque o ambiente não possui `SUPABASE_ACCESS_TOKEN` nem `SUPABASE_DB_URL`; os arquivos SQL estão prontos para `supabase db push`.

