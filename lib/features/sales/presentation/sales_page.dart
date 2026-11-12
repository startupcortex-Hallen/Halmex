import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/sale.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/receipt_actions.dart';
import '../../../shared/widgets/amount_text.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/period_selector.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/search_input.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class SalesPage extends ConsumerStatefulWidget {
  const SalesPage({super.key});

  @override
  ConsumerState<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends ConsumerState<SalesPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(salesProvider);
    final search = ref.watch(saleSearchProvider);
    final isMobile = Responsive.isMobile(context);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Vendas',
            actions: [
              GradientButton(
                label: 'Nova venda',
                icon: LucideIcons.plus,
                onPressed: () => context.go('/vendas/nova'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          salesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(child: Text('Erro ao carregar vendas: $error')),
            data: (sales) {
              final filtered = sales.where((sale) {
                final normalized = search.trim().toLowerCase();
                return normalized.isEmpty ||
                    sale.customerName.toLowerCase().contains(normalized) ||
                    sale.items.any((item) => item.productName.toLowerCase().contains(normalized));
              }).toList();
              final revenue = filtered.fold(0, (sum, sale) => sum + sale.totalCents);
              final profit = filtered.fold(0, (sum, sale) => sum + sale.profitCents);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 720) {
                        return Column(
                          children: [
                            SearchInput(
                              controller: _searchController,
                              hintText: 'Buscar por produto ou cliente...',
                              onChanged: (value) =>
                                  ref.read(saleSearchProvider.notifier).state = value,
                              onClear: () => ref.read(saleSearchProvider.notifier).state = '',
                            ),
                            const SizedBox(height: AppTokens.space3),
                            const Align(alignment: Alignment.centerLeft, child: PeriodSelector()),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(
                            child: SearchInput(
                              controller: _searchController,
                              hintText: 'Buscar por produto ou cliente...',
                              onChanged: (value) =>
                                  ref.read(saleSearchProvider.notifier).state = value,
                              onClear: () => ref.read(saleSearchProvider.notifier).state = '',
                            ),
                          ),
                          const SizedBox(width: AppTokens.space3),
                          const PeriodSelector(),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppTokens.space4),
                  ResponsiveGrid(
                    mobile: 2,
                    tablet: 2,
                    desktop: 4,
                    children: [
                      StatCard(
                        label: 'Faturamento',
                        value: Formatters.currency(revenue),
                        footer: 'Total vendido no período',
                        icon: LucideIcons.trendingUp,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Lucro',
                        value: Formatters.currency(profit),
                        footer: 'Resultado líquido',
                        icon: LucideIcons.dollarSign,
                        valueColor: context.palette.primary,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Vendas',
                        value: '${filtered.length}',
                        footer: 'Transações concluídas',
                        icon: LucideIcons.shoppingCart,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Ticket médio',
                        value: Formatters.currency(filtered.isEmpty ? 0 : revenue ~/ filtered.length),
                        footer: 'Por venda',
                        icon: LucideIcons.receipt,
                        compact: isMobile,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    filtered.isEmpty
                        ? 'Nenhuma venda'
                        : '${filtered.length} venda${filtered.length == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.space2),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.shoppingCart,
                        title: 'Nenhuma venda neste período',
                        message: 'Ajuste o período ou registre uma nova venda.',
                        actionLabel: 'Nova venda',
                        onAction: () => context.go('/vendas/nova'),
                        secondaryLabel: 'Limpar filtros',
                        onSecondary: () {
                          _searchController.clear();
                          ref.read(saleSearchProvider.notifier).state = '';
                        },
                      ),
                    )
                  else if (isMobile)
                    Column(
                      children: filtered
                          .map((sale) => Padding(
                                padding: const EdgeInsets.only(bottom: AppTokens.space3),
                                child: _SaleMobileCard(sale: sale),
                              ))
                          .toList(),
                    )
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _SalesTable(sales: filtered),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SalesTable extends ConsumerWidget {
  const _SalesTable({required this.sales});

  final List<Sale> sales;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
              Expanded(flex: 3, child: _Header('CLIENTE')),
              Expanded(flex: 3, child: _Header('PRODUTO')),
              Expanded(flex: 2, child: _Header('DATA')),
              Expanded(flex: 2, child: _Header('PAGAMENTO')),
              Expanded(flex: 2, child: _Header('TOTAL', align: TextAlign.right)),
               const SizedBox(width: 80, child: _Header('LUCRO', align: TextAlign.right)),
               const SizedBox(width: 44, child: _Header('')),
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
                  child: Text(
                    sale.customerName,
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
                    sale.items.map((e) => e.productName).join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(Formatters.date(sale.soldAt), style: Theme.of(context).textTheme.bodySmall),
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
                SizedBox(
                  width: 80,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AmountText(sale.profitCents, fontSize: 13, color: context.palette.primary),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: IconButton(
                    tooltip: 'Comprovante',
                    onPressed: () => ReceiptActions.shareSale(context, ref, sale),
                    icon: const Icon(LucideIcons.receipt, size: 17),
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

class _SaleMobileCard extends ConsumerWidget {
  const _SaleMobileCard({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: context.palette.primarySoft,
                child: Icon(LucideIcons.shoppingBag, size: 18, color: context.palette.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.customerName,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                    ),
                    Text(
                      '${Formatters.date(sale.soldAt)} · ${sale.itemCount} item(ns)',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              AmountText(sale.totalCents, fontSize: 16),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sale.items.map((e) => e.productName).join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    StatusBadge(
                      label: sale.paymentType.label,
                      tone: sale.paymentType == SalePaymentType.fiado
                          ? BadgeTone.warning
                          : BadgeTone.success,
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
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Comprovante',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => ReceiptActions.shareSale(context, ref, sale),
                      icon: const Icon(LucideIcons.receipt, size: 16),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
