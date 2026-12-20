# Regras de Negócio

## 1. Tenancy e permissões

- Cada loja tem um `owner_id` e membros em `store_members`.
- Papéis: `owner`, `manager`, `seller`, `finance`.
- Um usuário nunca acessa dados de outra loja.
- RLS por `store_id` em todas as tabelas privadas.
- Admin de plataforma acessa via `is_platform_admin`, com auditoria.
- Toda operação privilegiada passa por função `security definer` ou Edge Function.

## 2. Produtos e estoque

- Produto pertence a uma loja.
- `stock_quantity` não pode ser negativo.
- Venda baixa o estoque atomicamente.
- Estoque zero marca o produto como `SOLD`.
- Exclusão é lógica (`deleted_at`), preservando histórico.
- Custo e preço em centavos para evitar erro de ponto flutuante.
- Lucro = preço de venda - custo.
- Margem = lucro / preço de venda.

## 3. Vendas

- Tipos: à vista, fiado e dinheiro + item.
- Venda à vista: status `COMPLETED`.
- Venda fiado: status `PENDING` e criação de `fiados` + parcelas.
- Venda com troca: valor do item recebido reduz o total.
- Garantia opcional: 0, 30, 90 ou personalizada.
- Venda gera transação financeira de entrada.
- Venda gera notificação.
- Toda venda é atômica: sale + itens + estoque + fiado + garantia + financeiro.
- Vendas antigas não são apagadas; cancelamento é status.

## 4. Fiado

- Total, entrada e número de parcelas.
- Parcelas mensais a partir da data do fiado.
- Pagamento pode ser parcial.
- Alocação de pagamento segue a ordem das parcelas.
- Status: aberto, parcial, quitado, atrasado, cancelado.
- Recebimento gera transação financeira.
- Saldo = total - pago.
- Atraso = parcela não paga com vencimento anterior a hoje.

## 5. Ordens de serviço

- OS pertence a uma loja.
- Cliente, aparelho, defeito, serviço e valores.
- Status: aberta, pronta, entregue, atrasada, cancelada.
- OS aberta com previsão vencida é considerada atrasada.
- Entrega registra `delivered_at`.
- Garantia pode ser vinculada à OS.

## 6. Garantias

- Início e fim obrigatórios.
- Status calculado: ativa, vencendo (≤ 7 dias), expirada, cancelada.
- Garantia não é apagada; pode ser cancelada.
- Vinculada a venda ou OS quando aplicável.

## 7. Documentos

- Documentos são gerados a partir de modelos.
- PDF contém dados da loja, cliente, descrição, valor, data e termos.
- Documentos emitidos devem ser preservados para auditoria.
- Dados do emissor vêm das configurações da loja.

## 8. Planos e cotas

- Marketplace HALMEX vende à parte: Curso + Comunidade (R$ 37,00, link de afiliado Kiwify) e Lista VIP de Fornecedores (R$ 107,00, link de afiliado Kiwify).
- Limites ficam em `plans.limits`, não no Flutter.
- Trial: 3 dias grátis sem cartão, 3 buscas, 30 min, 10 IMEI, 30 IA (chat/anúncio), 3 anúncios.
- Mensal: R$ 20,00 — 5 buscas, 60 min, 10 IMEI, 30 IA, 5 anúncios.
- Trimestral: R$ 50,00 (de R$ 60,00, promoção de R$ 10) — 10 buscas, 30 min, 30 IMEI, 100 IA, 10 anúncios.
- Anual: R$ 192,00 (de R$ 240,00, 20% de desconto) — 20 buscas, 15 min, 100 IMEI, 300 IA, 20 anúncios.
- Preço original promocional fica em `plans.compare_at_price_cents`; o app exibe o valor riscado e o percentual de desconto.
- O teste grátis só pode ser usado uma vez por conta (sem loja/assinatura anterior) e expira em 3 dias.
- Consumo é atômico via `consume_quota`.
- Cotas são mensais e reiniciam no primeiro dia do mês.
- IA e IMEI consomem cota antes da chamada externa; falha externa pode ser registrada para suporte.
- Limite excedido retorna erro 429 e mensagem clara.

## 8.1 Cupons de acesso temporário

- Autorização administrativa por UUID em `coupon_admins`, validada no backend; não é herdada de `is_platform_admin`.
- Limite de resgates é global por cupom; cada usuário e cada e-mail normalizado podem resgatar o mesmo cupom uma única vez.
- O resgate é atômico, usa a duração configurada no banco e registra histórico separado em `coupon_redemptions`.
- O acesso promocional usa a assinatura central com `provider = 'coupon'`; assinaturas pagas (InfinitePay) nunca são alteradas por cupom expirado.
- Cupom expirado bloqueia o app e permite escolher plano ou ativar novo cupom; o histórico anterior é preservado.

## 9. Assinaturas e pagamentos

- Provedores: Kiwify (legado) e Mercado Pago (Checkout Pro), escolhidos por `plans.checkout_provider`.
- Eventos Kiwify: compra aprovada, reembolso, chargeback, cancelamento, renovação; webhook valida HMAC-SHA1.
- Eventos Mercado Pago: `payment`; o webhook valida `x-signature` (HMAC-SHA256) e consulta o pagamento na API antes de liberar.
- Eventos são idempotentes por `provider + event_id`; o Mercado Pago usa pagamento + status + data de atualização.
- O servidor valida plano, loja, valor e moeda; nunca confia no payload do cliente.
- Compra aprovada ativa a assinatura e atualiza o plano da loja; o pagamento fica vinculado à assinatura.
- Reembolso/chargeback/cancelamento remove o acesso e cancela a assinatura vinculada.
- Sandbox do Mercado Pago libera acesso apenas para a loja definida em `MERCADOPAGO_TEST_STORE_ID`.
- Eventos de sandbox em produção (ou de produção em teste) são registrados e ignorados.
- Não há sandbox Kiwify; testes usam “Testar Webhook” e uma loja interna marcada como teste.
- Nenhum dado fictício é gravado em lojas reais.

## 10. Radar

- Busca tem marketplace, termo, faixa de preço, local e frequência.
- Frequência mínima depende do plano.
- Oportunidades têm preço, média, desconto, local, URL e status.
- Salvar/descartar não apaga o anúncio original.
- O Enjoei usa endpoint GraphQL do próprio site. OLX e Facebook usam os atores gratuitos da RapidAPI no servidor, com filtro rígido de cidade e cache de localidade do Facebook. O agendador verifica a cada 5 minutos e executa apenas buscas automáticas vencidas (15/30/60/120 min); buscas manuais só rodam em “Executar agora”. Fontes sem chave configurada são ignoradas pelo agendador e retornam erro explícito no “Executar agora”.
- Scraping não autorizado é proibido.

## 11. IA

- Gemini é o provedor gratuito principal.
- Sem chave, usar fallback local determinístico.
- IA não inventa dados; prompts exigem honestidade.
- Consumo registrado em `ai_usage`.
- Segredos somente no backend.
- Rate limit por cota e, futuramente, por IP/usuário.

## 12. IMEI

- IMEI deve ter 15 dígitos e dígito verificador válido.
- Consulta oficial só com provedor autorizado.
- Sem provedor, o app informa que a consulta oficial não está configurada.
- Resultado é registrado em `imei_queries` e consome cota.

## 13. Notificações

- Notificações pertencem à loja.
- Leitura individual ou em massa.
- Canais: app, Telegram, push, e-mail e WhatsApp.
- Preferências por usuário/loja.

## 14. Privacidade e retenção

- Dados pessoais seguem LGPD.
- Exclusão de conta deve preservar obrigações fiscais/auditoria.
- Logs de auditoria não são editáveis pelo cliente.
- Exportação e exclusão sob solicitação.
