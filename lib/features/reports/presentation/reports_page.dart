import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/sale.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/amount_text.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/period_selector.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  String? _productId;

  @override
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(salesProvider);
    final products = ref.watch(productsProvider).valueOrNull ?? [];
    final isMobile = Responsive.isMobile(context);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(title: 'Relatório'),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 760;
                final fields = [
                  const PeriodSelector(),
                  DropdownButtonFormField<String?>(
                    initialValue: _productId,
                    decoration: const InputDecoration(labelText: 'Produto'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todos os produtos')),
                      ...products.map(
                        (product) => DropdownMenuItem(
                          value: product.id,
                          child: Text(product.name, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => _productId = value),
                  ),
                ];
                return wide
                    ? Row(
                        children: [
                          Expanded(child: fields[0]),
                          const SizedBox(width: 12),
                          Expanded(child: fields[1]),
                        ],
                      )
                    : Column(
                        children: [
                          fields[0],
                          const SizedBox(height: 12),
                          fields[1],
                        ],
                      );
              },
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          salesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(child: Text('Erro ao carregar relatório: $error')),
            data: (sales) {
              final filtered = _productId == null
                  ? sales
                  : sales.where((sale) => sale.items.any((item) => item.productId == _productId)).toList();
              final revenue = filtered.fold(0, (sum, sale) => sum + sale.totalCents);
              final cost = filtered.fold(0, (sum, sale) => sum + sale.costCents);
              final profit = revenue - cost;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ResponsiveGrid(
                    mobile: 2,
                    tablet: 2,
                    desktop: 4,
                    children: [
                      StatCard(
                        label: 'Total de vendas',
                        value: '${filtered.length}',
                        footer: 'Transações',
                        icon: LucideIcons.shoppingCart,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Investimento',
                        value: Formatters.currency(cost),
                        footer: 'Custo total',
                        icon: LucideIcons.wallet,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Faturamento',
                        value: Formatters.currency(revenue),
                        footer: 'Receita total',
                        icon: LucideIcons.trendingUp,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Lucro líquido',
                        value: Formatters.currency(profit),
                        footer: revenue == 0 ? '0% de margem' : '${Formatters.percent(profit / revenue * 100)} de margem',
                        icon: LucideIcons.dollarSign,
                        valueColor: context.palette.primary,
                        compact: isMobile,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space5),
                  SectionLabel(label: 'Detalhamento de vendas', icon: LucideIcons.shoppingCart),
                  const SizedBox(height: AppTokens.space2),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.fileText,
                        title: 'Nenhuma venda no período selecionado',
                        message: 'Ajuste os filtros de data ou produto para ver o detalhamento.',
                        actionLabel: 'Ver vendas',
                        onAction: () => context.go('/vendas'),
                      ),
                    )
                  else if (isMobile)
                    Column(
                      children: filtered
                          .map((sale) => Padding(
                                padding: const EdgeInsets.only(bottom: AppTokens.space3),
                                child: _ReportSaleCard(sale: sale),
                              ))
                          .toList(),
                    )
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _ReportTable(sales: filtered),
                    ),
                  const SizedBox(height: AppTokens.space4),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ReportTable extends StatelessWidget {
  const _ReportTable({required this.sales});

  final List<Sale> sales;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTokens.radiusMd)),
          ),
          child: Row(
            children: [
              Expanded(flex: 3, child: _Header('DATA')),
              Expanded(flex: 4, child: _Header('PRODUTO')),
              Expanded(flex: 3, child: _Header('CLIENTE')),
              Expanded(flex: 2, child: _Header('PAGAMENTO')),
              Expanded(flex: 2, child: _Header('RECEITA', align: TextAlign.right)),
              Expanded(flex: 2, child: _Header('LUCRO', align: TextAlign.right)),
            ],
          ),
        ),
        ...sales.map(
          (sale) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(Formatters.date(sale.soldAt), style: Theme.of(context).textTheme.bodySmall),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    sale.items.map((e) => e.productName).join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    sale.customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: StatusBadge(
                      label: sale.paymentType.label,
                      tone: sale.paymentType == SalePaymentType.fiado
                          ? BadgeTone.warning
                          : BadgeTone.success,
                      compact: true,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AmountText(sale.totalCents, fontSize: 14),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AmountText(sale.profitCents, fontSize: 14, color: context.palette.primary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.label, {this.align = TextAlign.left});

  final String label;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textAlign: align,
      style: TextStyle(
        fontFamily: 'Sora',
        fontSize: 9,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _ReportSaleCard extends StatelessWidget {
  const _ReportSaleCard({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  sale.items.map((e) => e.productName).join(', '),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              AmountText(sale.totalCents, fontSize: 15),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${sale.customerName} · ${Formatters.date(sale.soldAt)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              StatusBadge(
                label: sale.paymentType.label,
                tone: sale.paymentType == SalePaymentType.fiado ? BadgeTone.warning : BadgeTone.success,
                compact: true,
              ),
              const Spacer(),
              Text(
                  'Lucro ${Formatters.currency(sale.profitCents)}',
                  style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.palette.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
