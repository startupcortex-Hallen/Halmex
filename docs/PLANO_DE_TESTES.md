# Plano de Testes

## Já executado

- `flutter analyze` — sem erros (08/11/2026).
- `flutter test` — 16 testes unitários passando.
- `flutter build web --release` — build gerado com sucesso.
- Auditoria autenticada com Playwright — 50 capturas.

## Testes unitários

- Formatação monetária e parsing.
- Payload Pix e CRC16.
- Regras de lucro, margem e preço mínimo.
- Luhn de IMEI.
- Fallback local de IA.
- Cálculo de parcelas de fiado.
- Estados de garantia.
- Link público da vitrine (base com subdiretório, sem barra final e base inválida).
- Classificação de resultado de IMEI (regular, irregular e inconclusivo).

## Testes de widget

- Login e cadastro.
- Shell responsivo (mobile/desktop).
- Produtos (lista, filtros, formulário).
- Vendas (formulário e resumo).
- Fiado (lista e recebimento).
- OS (lista e status).
- Empty states e loading.
- Tema claro/escuro.
- Acessibilidade (Semantics, foco, contraste).

## Testes de integração

- Fluxo completo: cadastro → produto → venda à vista → dashboard.
- Fluxo fiado: venda fiada → parcela → recebimento → quitação.
- Fluxo OS: abrir → pronta → entregue.
- Fluxo garantia: venda com garantia → listagem → vencimento.
- Fluxo documento: modelo → preenchimento → PDF.
- Fluxo Radar: busca real Enjoei → `radar-run` → oportunidade → importar/salvar; verificação agendada por `pg_cron` a cada 5 minutos, respeitando a frequência da busca e ignorando buscas manuais.
- Radar executado no emulador: criar busca, executar agora, ver imagens reais, salvar, descartar/reabrir, importar produto, excluir busca e remover oportunidades.
- OLX/Facebook: conectores RapidAPI (planos gratuitos) validados com "bicicleta" em Barreiras; filtro de cidade, imagens HTTP 200, URLs originais e resultados parciais quando uma fonte falha.
- Fluxo assinatura: checkout → webhook → liberação.

## Testes de banco

- Migrations idempotentes.
- RLS com duas lojas: loja A não vê loja B.
- `create_sale` atômico e baixa de estoque.
- `register_fiado_payment` com pagamento parcial/total.
- `consume_quota` concorrente (duas chamadas simultâneas).
- `activate_subscription` idempotente.
- Webhook duplicado não duplica pagamento.
- Leitura pública de loja/produto.
- Leitura privada de documentos.

## Testes de pagamento

- Assinatura HMAC-SHA1 válida/ inválida.
- Evento duplicado.
- Compra aprovada.
- Renovação.
- Reembolso.
- Chargeback.
- Cancelamento.
- Evento de teste sem liberar acesso.

## Testes offline

- Perda de conexão durante venda.
- Replay da outbox.
- Duplicidade por `client_mutation_id`.
- Conflito de estoque.
- Sincronização automática.

## Testes de acessibilidade

- TalkBack (Android).
- VoiceOver (iOS).
- Navegação por teclado (Web).
- Escala de fonte 200%.
- Contraste mínimo.
- Áreas de toque 44/48.
- Redução de animações.

## Testes de responsividade

- 360px, 390px, 768px, 1024px, 1440px, 1920px.
- Sidebar/drawer.
- Tabelas/cards.
- Formulários.
- Modais/bottom sheets.
- Gráficos.

## Critério de conclusão

- `flutter analyze` sem erros.
- `flutter test` verde.
- `flutter build web` e Android.
- Nenhum CRUD incompleto.
- Nenhum botão sem ação.
- RLS testada com duas lojas.
- Webhook idempotente.
- Documentação atualizada.
