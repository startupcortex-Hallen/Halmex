# Plano de Implementação BriquePRO — paridade funcional

Atualizado em: 05/11/2026
Legenda: [ ] pendente, [~] em andamento, [x] concluído, [!] bloqueado por credencial/fonte externa.

## P0 — Infraestrutura, segurança e operação real

- [ ] Criar commit inicial e ponto de rollback.
- [ ] Aplicar migration inicial no Supabase vazio (`tbckigurtfwpgnuhrapr`).
- [ ] Criar buckets, planos e policies de Storage.
- [ ] Publicar Edge Functions.
- [ ] Criar `.env` real (Supabase URL + ANON key + APP_ENV=prod), nunca commitado.
- [ ] Configurar Auth: site URL, redirects, confirmação, recuperação de senha e limites.
- [ ] Configurar secrets: Gemini, Kiwify, Infosimples, Telegram.
- [ ] Corrigir manifesto Android: `INTERNET`, label BriquePRO e permissões necessárias.
- [ ] Configurar assinatura release e script de build APK/AAB.
- [ ] Corrigir build Web/PWA e manifest.
- [ ] Migration de segurança: policies de Storage por loja/usuário.
- [ ] Corrigir `create_sale`: data, custo server-side, idempotência.
- [ ] Corrigir consistência financeira de fiado.
- [ ] Validar cotas/limites de plano no servidor.
- [ ] Smoke test real com duas lojas, CRUD, imagens e RLS.
- [ ] Atualizar checklist da auditoria.

### Critérios de aceite P0

- App autentica no Supabase real.
- Cadastro/edição/exclusão persistem após reiniciar.
- Upload de imagem persiste e é exibido.
- Loja A não acessa loja B.
- APK release acessa a rede e não está em modo demo.
- Release não usa chave debug.

## P1 — Paridade funcional

### Período, metas e relatórios

- [ ] `selectedPeriodProvider` aplicado em Dashboard, Vendas, Fiado e Relatório.
- [ ] Série do dashboard respeitando o período.
- [ ] Meta mensal persistida por loja/mês.
- [ ] Relatório com período + produto + totais corretos.
- [ ] Testes de períodos e metas.

### Produtos e imagens

- [ ] Gastos adicionais e custo total.
- [ ] Local do produto.
- [ ] Categoria e campos específicos (marca, modelo, condição, armazenamento, RAM, bateria, dual chip).
- [ ] Descrição rica para vitrine e detalhes internos.
- [ ] Duplicar produto e histórico de vendas.
- [ ] Paginação e filtros.
- [ ] Remover/imagem principal/galeria de fotos.
- [ ] Validação MIME/5 MB, compressão e redimensionamento.
- [ ] Publicar no marketplace a partir do produto.
- [ ] Importar fotos e catálogo original (se autorizado).

### Vendas, fiado, OS, garantias e documentos

- [ ] Data da venda persistida e custo correto.
- [ ] Detalhe da venda, comprovante e imagem para redes.
- [ ] Detalhe do fiado, cobrança/recibo e lembretes.
- [ ] Detalhe da OS, comprovante e lembretes.
- [ ] Detalhe/cancelamento de garantia e aviso de vencimento.
- [ ] Documentos preenchidos por venda/fiado/OS, PDF + compartilhamento, persistência e numeração.

### Radar, marketplace, IA e IMEI

- [ ] Busca com geolocalização/raio, termos manuais, notificar até e frequência por plano.
- [ ] Executar agora, pausar, editar e excluir.
- [ ] Importar oportunidade como produto.
- [ ] Agendador/coletor autorizado de marketplaces.
- [ ] Marketplace real: termos persistidos, listagens entre lojas, contato e limites.
- [ ] Assistente com conversas, recomendação estruturada e persistência.
- [ ] Otimizador com campos completos, rascunhos e gerações salvas.
- [ ] Cotas separadas de IA (assistente/anúncio).
- [ ] IMEI com histórico deduplicado e provedor oficial opcional.

### Loja, configurações e assinatura

- [ ] Galeria de 12 fotos da loja.
- [ ] Endereço, tema e cores da vitrine.
- [ ] Título, bio e sync de estoque.
- [ ] Perfil real, Telegram, localização, push e preferências.
- [ ] Tema persistente.
- [ ] Checkout Kiwify, cotas e webhook idempotente.
- [ ] Push/Telegram e lembretes diários.
- [ ] Offline com sync automático, idempotência e conflitos.
- [ ] Grupos/suporte/“Seja sócio” configurados.

### Critérios de aceite P1

- Todas as operações do original observadas funcionam de ponta a ponta.
- Nenhum botão principal sem ação.
- Dados, imagens e preferências persistem após reinício.
- Regras de negócio validadas por testes.
- Itens bloqueados externamente permanecem claramente marcados.

## P2 — Paridade visual

- [ ] Revisar Dashboard, Produto, Buscas, Marketplace, Minha loja e Documentos.
- [ ] Completar página de planos com comparativo e FAQ.
- [ ] Ajustar estados vazios, loading, feedbacks, tabelas/cards e responsividade.
- [ ] PWA: nome, ícones, splash, tema, SEO e instalação.
- [ ] Acessibilidade e contraste.
- [ ] Testes visuais desktop/mobile.

## P3 — Produção

- [ ] APK/AAB assinado com keystore própria.
- [ ] Deploy Web/PWA com domínio e HTTPS.
- [ ] Backup/restore, monitoramento e alertas.
- [ ] Testes de regressão semanais.
- [ ] Performance, armazenamento e custos.
- [ ] Documentação final atualizada.

## Dependências externas

- [!] Kiwify: conta, checkout URLs e webhook token.
- [!] Gemini/OpenAI: chave de IA.
- [!] Infosimples/Anatel: token oficial de IMEI.
- [!] Telegram/FCM: bot token, chat e projeto Firebase.
- [!] Radar: fonte autorizada/licenciada; sem scraping não autorizado.
- [!] iOS: macOS/CI.
- [!] PAT Supabase expira em 24h; renovar se necessário.

## Decisões do proprietário

- [ ] Autorizar uso do projeto Supabase atual como produção.
- [ ] Autorizar importação do catálogo/vendas/fotos da conta original.
- [ ] Confirmar marca/identidade white-label ou direitos sobre a marca BriquePRO.
- [ ] Definir fonte autorizada do Radar.

## Registro de execução

| Data | Etapa | Resultado |
|---|---|---|
| 05/11/2026 | Auditoria | Concluída; backend vazio identificado |
| 05/11/2026 | Plano | Criado e aprovado para execução |
