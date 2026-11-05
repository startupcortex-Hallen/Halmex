# Auditoria BriquePRO — 05/11/2026

Auditoria executada em modo somente leitura contra o projeto local e a conta autorizada do BriquePRO original.
Nenhuma credencial, token ou senha é registrada neste documento.

## 1. Diagnóstico executivo

O projeto Supabase configurado estava vazio no início da auditoria:

- 0 tabelas no schema `public`
- 0 usuários em `auth.users`
- 0 buckets e 0 objetos no Storage
- 0 funções no schema `public`
- 0 Edge Functions publicadas
- `.env` ausente

O APK release existente foi construído sem `--dart-define` de Supabase e opera em modo demonstração local.
O manifesto principal do Android não declara `INTERNET` e o release usa assinatura debug.

Conclusão: antes da correção, nenhuma operação real persistia. O app apenas demonstrava telas e dados em memória.

## 2. Original verificado ao vivo

- Conta autorizada, plano Avançado/PRO.
- 37 produtos, 37 vendas, 1 busca programada e 60 oportunidades.
- 0 OS, 0 fiados e 0 garantias: detalhes desses módulos não puderam ser testados com dados reais.
- Rotas inexistentes no original (404): `/clientes`, `/compras`, `/financeiro`, `/metas`, `/notificacoes`, `/indicacoes`, `/suporte`, `/admin`, `/dashboard`, `/oportunidades`.
- O original NÃO possui módulos separados de clientes, compras, financeiro ou metas. Não serão criados para paridade.

### Funcionalidades confirmadas no original

| Módulo | Funcionalidades |
|---|---|
| Auth | login, cadastro, recuperação de senha |
| Dashboard | meta mensal, lucro, faturamento, investimento, estoque, vendidos, gráfico, vendas recentes, oportunidades, período |
| Produtos | CRUD, duplicar, excluir, busca, filtros, paginação, foto, custo base + gastos extras, local, categoria com campos específicos, descrição rica, detalhes internos, histórico de vendas, anunciar no marketplace |
| Vendas | à vista, fiado, dinheiro + item, entrega, garantia, data, filtros por período, imagem para redes sociais |
| Fiado | entrada, parcelas, vencimentos, recebimentos, filtros por período |
| OS | cliente/CPF, aparelho/IMEI, serviço, estado de entrada, prazo, valor, status |
| Garantias | cadastro manual, filtros ativas/vencendo/expiradas |
| Documentos | 9 modelos, preenchimento automático por venda/fiado/OS, PDF e envio |
| Relatório | período, produto, investimento, faturamento, lucro, margem |
| Calculadora | custo base, gastos extras, lote, margem desejada, preço praticado, preço mínimo, lucro, margem real, diferença para meta |
| IMEI | consulta, histórico deduplicado por aparelho, cota por plano |
| Radar | buscas por marketplace, termo, faixa de preço, localização/geolocalização, raio, frequência por plano, termos manuais, executar agora, importar oportunidade como produto |
| Marketplace | termos, listagens reais entre revendedores, contato via WhatsApp |
| Minha loja | logo, capa, galeria de 12 fotos, endereço, tema, cores, título, bio, sync de estoque, preview |
| Configurações | perfil, banco/PIX, emissor, tema, push, WhatsApp (em manutenção no original), Telegram, localização, assinatura, suporte |
| IA | assistente com conversas e recomendação estruturada; otimizador de anúncios com dados completos e gerações salvas |
| Assinatura | mensal, trimestral, anual, cotas, Kiwify |
| Planos | comparativo, FAQ, trial de 3 dias |

### Modelo de dados original observado

- Produto: `id`, `nome`, `categoria`, `categoryKey`, `custo`, `precoVendaEstimado`, `estoque`, `status`, `fotoUrl`; detalhe inclui gastos extras, local, descrição rica, campos de categoria e histórico.
- Busca: `marketplace`, `titulo`, `status`, `frequencia`, `valorMaximo`, `lat`, `lng`, `raioKm`, `termoBusca`, `scoringFeedbackMode`, termos manuais, `iniciarAutomaticamente`, `ultimaExecucao`.
- Notificação: texto, subtexto, imagem, lida, data, link do anúncio, `opportunityId`, `scheduledSearchId`, marketplace, data do anúncio.
- Assistente: conversas com mensagens e recomendação contendo âncora, alvo, limite, argumentos, próxima mensagem, riscos, confiança e modelo.
- Armazenamento original de fotos de produto: bucket público, caminho por usuário/produto.

## 3. Matriz de paridade inicial

| Módulo | Original | App antes da correção | Situação |
|---|---|---|---|
| Login/cadastro/reset | Real | demo; produção sem schema/usuários | Quebrada em produção |
| Dashboard | Real | demo; período e meta sem persistência | Parcial |
| Produtos | Completo | CRUD em memória; 1 foto; sem extras/local/categoria/histórico/duplicar/paginação | Parcial/Simulado |
| Vendas | Completo | create em memória; data ignorada no RPC | Parcial |
| Fiado | Completo | memória; período sem efeito | Parcial |
| OS | Completo | memória; sem detalhe/comprovante | Parcial |
| Garantias | Completo | memória; sem detalhe/lembrete | Parcial |
| Documentos | Auto-preenchido | PDF manual | Parcial |
| Relatório | Período + produto | período sem efeito | Quebrada |
| Calculadora | Completo | fórmulas básicas; sem diferença para meta | Parcial |
| IMEI | Oficial + histórico | demo fake; fallback Luhn; sem dedupe | Simulada |
| Radar | Coleta 24h | UI em memória; link quebrado; sem coletor | Visual apenas |
| Marketplace | Real | snackbar fake; WhatsApp fixo | Simulada |
| Minha loja | Completo | logo/capa/básico | Parcial |
| Configurações | Completo | básico; sem Telegram/localização/push | Parcial |
| IA assistente | Conversas reais | respostas fixas; fallback sem persistência | Simulada |
| Otimizador | Completo | salva só em memória | Simulada |
| Assinatura/Kiwify | Ativa | planos demo; sem checkout | Bloqueada |
| Notificações/push/Telegram | Completo | painel demo | Ausente/Parcial |
| Offline/sync | — | código existe; sem sync automático | Parcial |
| APK | PWA | demo; sem INTERNET; debug key | Quebrada |
| Web/PWA | PWA madura | manifest default | Parcial |
| Clientes/Compras/Financeiro/Metas | Não existem | ausentes | Correto |
| Admin | 404 no original | página extra | Extra |

## 4. Problemas críticos encontrados

### Segurança e infraestrutura

1. Supabase vazio: 0 tabelas, 0 buckets, 0 funções, 0 usuários.
2. APK/Web em modo demo por ausência de chave.
3. Manifest release sem `INTERNET`.
4. Release assinado com chave debug.
5. Policies de Storage amplas: qualquer autenticado escrevia/lia qualquer arquivo.
6. `documents` legível por qualquer autenticado.
7. Sem rate limiting, captcha ou auditoria efetiva.
8. Reset de senha sem deep link; `site_url` em localhost.
9. PAT e credenciais de auditoria devem ser rotacionados/revogados.

### Dados e regras

10. `create_sale` ignora a data escolhida (`p_sold_at` não existe; usa `now()`).
11. `create_sale` confia no custo enviado pelo cliente; permite manipular lucro.
12. Sem idempotência no replay offline; risco de venda duplicada.
13. Cotas e frequência de plano não são validadas no servidor.
14. Venda fiada gera receita integral e recebimento gera nova receita; ledger inconsistente.
15. `financial_transactions`, `customers`, `documents`, `ai_generations`, `marketplace_listings`, `notification_preferences`, `referrals`, `app_settings` não são usados pelo app.

### Funcionalidades

16. Filtro de período decorativo em Dashboard, Vendas, Fiado e Relatório.
17. Meta mensal em memória, não persistida.
18. Link `/buscas-programadas//oportunidades` quebrado.
19. “Grupo WhatsApp” sem ação.
20. Marketplace simulado (publicação sem persistência, WhatsApp fixo, termos sem ação).
21. Radar sem coletor, sem agendador e sem importar oportunidade como produto.
22. IA e otimizador sem persistência/estrutura de conversas.
23. Documentos sem preenchimento automático e sem persistência.
24. IMEI demo fake e histórico sem deduplicação.
25. Produto sem extras, local, categoria específica, descrição rica, duplicar, histórico, paginação e remoção de foto.
26. Imagens sem validação real de tamanho/compression; galeria de produto e da loja ausentes.
27. Sem push/Telegram; preferências não usadas.
28. Assinatura sem checkout Kiwify e cotas de IA somadas.
29. Configurações sem perfil real, localização e preferências.
30. Offline sem sync automático e sem conflitos.
31. PWA com manifest/ícones default.
32. Testes insuficientes: sem RLS, integração, storage, checkout, offline ou APK real.

## 5. Auditoria de imagens

- Produto: apenas uma foto; upload via câmera/galeria/URL; sem remoção dedicada; sem validação de 5 MB; `imageQuality: 82` apenas.
- Loja: logo e capa; sem galeria de 12 fotos; sem endereço/tema/cores.
- Demo: imagens Unsplash compartilhadas entre produtos e uploads viram base64 em memória; perdem-se ao reiniciar.
- Produção: buckets não existiam; upload falharia.
- Seed: usa URLs externas do Unsplash, não armazenadas no Supabase.
- Original: foto real por produto em bucket público; importação autorizada pode copiar essas fotos.

## 6. Auditoria do APK

- Artefato: `build/app/outputs/flutter-apk/app-release.apk` (~70 MB).
- Modo demo: sem URL/key embutida.
- Sem `INTERNET` no manifesto principal.
- Assinatura debug.
- Label `brique_pro`.
- Sem FCM/APNs, notificações, localização ou câmera declarada explicitamente.
- Offline não ativo no modo demo.
- Teste anterior documentado foi visual; persistência real não comprovada.

## 7. Itens não verificados no original

- Detalhes operacionais de OS, fiado e garantias com dados reais.
- Marketplace após aceite dos termos.
- Checkout Kiwify e webhook real.
- Consulta oficial de IMEI.
- Push, Telegram e WhatsApp reais.
- Lógica interna/coletor do Radar.
- iOS (requer macOS/CI).

## 8. Critérios para considerar paridade

- Login e dados reais persistindo no Supabase.
- CRUDs completos de produtos, vendas, fiado, OS, garantias, buscas, documentos e marketplace.
- Períodos, metas, custos, margens e cotas validados por testes.
- Fotos armazenadas no Storage e exibidas após reinício.
- RLS testada com duas lojas.
- APK release com rede, assinatura e fluxos principais testados.
- Nenhum botão crítico sem ação.
- Documentação refletindo o estado real.
- Itens bloqueados por credenciais/fonte externa marcados explicitamente.

## 9. Histórico de execução

- [x] Auditoria de leitura do projeto.
- [x] Auditoria ao vivo do original.
- [x] Auditoria do Supabase (projeto vazio).
- [x] Auditoria do APK/build.
- [x] Matriz de paridade e plano.
- [ ] Execução do plano (em andamento).
