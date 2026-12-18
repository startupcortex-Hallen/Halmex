# Inventário de Funcionalidades

## Autenticação e conta
- Login com e-mail/senha.
- Cadastro com nome da loja.
- Recuperação de senha.
- Sessão persistente.
- Logout.
- Trial de 3 dias.
- RBAC por loja (`owner`, `manager`, `seller`, `finance`) e admin de plataforma.
- Configurações de perfil, telefone, tema e Pix.

## Dashboard
- Período selecionável.
- Meta mensal.
- Lucro, faturamento, investimento, estoque e vendidos.
- Gráfico de lucro.
- Ações rápidas.
- Vendas recentes e oportunidades.
- Alertas de notificações.

## Produtos e estoque
- CRUD de produtos.
- Imagem por URL ou câmera/galeria (preview local).
- Categoria, condição, marca, modelo, IMEI e série.
- Custo, preço, estoque e estoque mínimo.
- Status disponível/reservado/indisponível/vendido.
- Busca e filtros.
- Venda direta a partir do produto.
- Baixa de estoque em venda.
- Exclusão lógica.
- Movimentos de estoque no banco.

## Vendas
- Venda à vista, fiado e dinheiro + item.
- Entrega presencial ou envio.
- Garantia opcional (0/30/90/personalizada).
- Data da venda.
- Cálculo de lucro e margem.
- Geração automática de fiado e garantia.
- Registro financeiro.
- Notificação de venda.
- Lista com busca, período e estatísticas.

## Fiado e contas a receber
- Cadastro de fiado com entrada e parcelas.
- Parcelas com vencimento.
- Recebimento parcial ou total.
- Status: aberto, parcial, quitado, atrasado, cancelado.
- Saldo, próximo vencimento e atraso.
- Registro financeiro de recebimento.

## Ordens de serviço
- Abertura com cliente, aparelho, IMEI, defeito e serviço.
- Estado de entrada e observações.
- Prazo e valores.
- Status: aberta, pronta, entregue, atrasada, cancelada.
- Ações de status.
- Integração com garantias.

## Garantias
- Cadastro manual.
- Vínculo com venda ou OS no banco.
- Cálculo de vencimento e dias restantes.
- Filtros: ativas, vencendo, expiradas.

## Documentos
- Catálogo de modelos: recibo de compra e venda, termo de garantia, termo de troca, termo de fiado, recibo de quitação, comprovante de entrada, recibo simples, recibo de sinal e declaração de procedência.
- Preenchimento de cliente, descrição, valor e termos.
- Geração de PDF e impressão/compartilhamento.

## Relatórios
- Filtro por período e produto.
- Total de vendas, investimento, faturamento e lucro líquido.
- Margem.
- Detalhamento por venda.

## Calculadora
- Produto opcional.
- Custo base e gastos extras.
- Quantidade do lote.
- Margem desejada.
- Preço praticado.
- Preço mínimo sugerido, lucro por unidade/lote e margem praticada.
- Alerta de preço abaixo do mínimo.

## Validador de IMEI
- Validação de 15 dígitos e dígito verificador.
- Consulta oficial via Infosimples quando configurada.
- Fallback local quando não configurada.
- Histórico de consultas.
- Consumo de cota.

## Radar e buscas
- CRUD de buscas programadas.
- Marketplace: OLX, Facebook e Enjoei.
- Termo, faixa de preço, estado e cidade.
- Frequência: 15/30/60/120 minutos.
- Modo automático ou manual.
- Ativar/pausar.
- Oportunidades com preço, média, desconto, local e tempo.
- Salvar/descartar oportunidade.
- Abrir anúncio original.
- Coletor real do Enjoei via Edge Function `radar-run`, com importação de até 30 anúncios por busca.
- Verificação automática a cada 5 minutos via `pg_cron` + `pg_net`, respeitando a frequência de cada busca (15/30/60/120 min); buscas manuais só rodam sob demanda.
- Importação autorizada via Edge Function `radar-import` como alternativa manual/licenciada.
- OLX e Facebook via RapidAPI (planos gratuitos), busca unificada "Todas" com resultados parciais, chaves server-side e filtro rígido de cidade; sem chave, a fonte falha explicitamente em vez de simular dados.

## Marketplace de revendedores
- Termos e aceite.
- Listagem de produtos disponíveis.
- Contato via WhatsApp.
- Publicação de anúncio a partir do estoque (UI).
- Estrutura de `marketplace_listings` no banco.

## Vitrine pública
- Página pública por slug.
- Capa, logo, descrição, cidade, produtos e WhatsApp.
- Leitura pública de loja e produtos disponíveis.
- SEO limitado por ser Flutter Web; avaliar SSR no futuro.

## IA
- Geração de texto de anúncio.
- Assistente de negociação.
- Gemini free tier como provedor principal.
- Fallback local determinístico sem custo.
- DeepSeek opcional.
- Cotas e registro de uso.
- Segredos somente no backend.

## Assinaturas e pagamentos
- Planos mensal, trimestral, anual e trial.
- Limites centralizados em `plans.limits`.
- Consumo atômico de cotas.
- Checkout Mercado Pago (Checkout Pro) ou Kiwify, por plano.
- Webhook idempotente com HMAC-SHA1 (Kiwify) e `x-signature` (Mercado Pago).
- Validação server-side de plano, valor, moeda e ambiente.
- Ativação, renovação, cancelamento, reembolso e chargeback.
- Reembolso Mercado Pago via API e cancelamento da assinatura vinculada.
- Histórico de pagamentos com provedor, ambiente e método.
- Página pública de planos e botão "Verificar pagamento".

## Notificações
- Painel no app.
- Marcar como lida.
- Notificações de venda, fiado, garantia, OS, oportunidade e sistema.
- Preferências de Telegram/push/e-mail/WhatsApp no banco.
- Edge Function de Telegram.

## Administração
- Rota `/admin` protegida.
- Visão de lojas, assinaturas, planos, oportunidades, cotas e integrações.
- Estrutura preparada para gestão completa de usuários, lojas, pagamentos e inadimplência com credenciais administrativas.

## Offline e sincronização
- Dependências e estrutura preparadas (Drift/SQLite).
- Fila de sincronização e resolução de conflitos documentadas.
- Implementação completa prevista na fase 12 do roadmap.
