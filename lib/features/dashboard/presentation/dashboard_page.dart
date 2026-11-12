import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/dashboard_stats.dart';
import '../../../core/models/product.dart';
import '../../../core/models/sale.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/amount_text.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/period_selector.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider).valueOrNull;
    final stats = ref.watch(dashboardProvider);
    final series = ref.watch(revenueSeriesProvider).valueOrNull ?? const <ChartPoint>[];
    final sales = ref.watch(salesProvider).valueOrNull ?? const <Sale>[];
    final products = ref.watch(productsProvider).valueOrNull ?? const <Product>[];
    final opportunities = ref.watch(opportunitiesProvider).valueOrNull ?? [];
    final isMobile = Responsive.isMobile(context);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Visão Geral',
            subtitle: 'Boa tarde, ${store?.name ?? 'sua loja'}',
            actions: [const PeriodSelector()],
          ),
          const SizedBox(height: AppTokens.space5),
          stats.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(
              child: Row(
                children: [
                  Icon(LucideIcons.alertTriangle, color: context.palette.danger),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Não foi possível carregar o painel: $error')),
                ],
              ),
            ),
            data: (data) => _DashboardContent(
              stats: data,
              goalCents: data.goalCents,
              series: series,
              sales: sales,
              products: products,
              opportunities: opportunities,
              isMobile: isMobile,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.stats,
    required this.goalCents,
    required this.series,
    required this.sales,
    required this.products,
    required this.opportunities,
    required this.isMobile,
  });

  final DashboardStats stats;
  final int goalCents;
  final List<ChartPoint> series;
  final List<Sale> sales;
  final List<Product> products;
  final List<dynamic> opportunities;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isMobile) ...[
          _GoalCard(goalCents: goalCents, profitCents: stats.profitCents),
          const SizedBox(height: AppTokens.space3),
          _ProfitCard(profitCents: stats.profitCents, series: series),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: _GoalCard(goalCents: goalCents, profitCents: stats.profitCents),
              ),
              const SizedBox(width: AppTokens.space3),
              Expanded(
                flex: 5,
                child: _ProfitCard(profitCents: stats.profitCents, series: series),
              ),
            ],
          ),
        const SizedBox(height: AppTokens.space3),
        ResponsiveGrid(
          mobile: 2,
          tablet: 2,
          desktop: 4,
          children: [
            StatCard(
              label: 'Faturamento',
              value: Formatters.currency(stats.revenueCents),
              footer: stats.salesCount == 0
                  ? 'Nenhuma venda no período'
                  : '${stats.salesCount} venda(s) no período',
              icon: LucideIcons.trendingUp,
              onTap: () => context.go('/vendas'),
            ),
            StatCard(
              label: 'Investimento',
              value: Formatters.currency(stats.investmentCents),
              footer: 'Custo total das vendas',
              icon: LucideIcons.wallet,
              onTap: () => context.go('/relatorio'),
            ),
            StatCard(
              label: 'Em estoque',
              value: Formatters.currency(stats.stockValueCents),
              footer: '${stats.productsCount} itens cadastrados',
              icon: LucideIcons.package,
              onTap: () => context.go('/produtos'),
            ),
            StatCard(
              label: 'Vendidos',
              value: '${stats.soldCount}',
              footer: 'Produtos no período',
              icon: LucideIcons.barChart3,
              onTap: () => context.go('/vendas'),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space5),
        SectionLabel(label: 'Ações rápidas', icon: LucideIcons.zap),
        const SizedBox(height: AppTokens.space3),
        ResponsiveGrid(
          mobile: 2,
          tablet: 2,
          desktop: 4,
          children: [
            _QuickAction(
              icon: LucideIcons.packagePlus,
              label: 'Novo produto',
              onTap: () => context.go('/produtos/novo'),
            ),
            _QuickAction(
              icon: LucideIcons.shoppingCart,
              label: 'Nova venda',
              onTap: () => context.go('/vendas/nova'),
            ),
            _QuickAction(
              icon: LucideIcons.coins,
              label: 'Novo fiado',
              onTap: () => context.go('/fiado/novo'),
            ),
            _QuickAction(
              icon: LucideIcons.calculator,
              label: 'Calculadora',
              onTap: () => context.go('/calculadora'),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space5),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 980;
            final left = _RecentSales(sales: sales.take(5).toList());
            final right = _RecentOpportunities(opportunities: opportunities.take(4).toList());
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  left,
                  const SizedBox(height: AppTokens.space4),
                  right,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: left),
                const SizedBox(width: AppTokens.space3),
                Expanded(flex: 4, child: right),
              ],
            );
          },
        ),
        const SizedBox(height: AppTokens.space4),
      ],
    );
  }
}

class _GoalCard extends ConsumerWidget {
  const _GoalCard({required this.goalCents, required this.profitCents});

  final int goalCents;
  final int profitCents;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = goalCents == 0 ? 0.0 : (profitCents / goalCents).clamp(0.0, 1.0);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.target, size: 18, color: context.palette.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'META DO MÊS',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
              IconButton(
                tooltip: 'Editar meta',
                onPressed: () => _editGoal(context, ref),
                icon: const Icon(LucideIcons.pencil, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'META MENSAL',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 4),
          Text(
            Formatters.currency(goalCents),
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 6),
          Text(
            goalCents == 0
                ? 'Defina sua meta mensal para acompanhar o progresso de lucro.'
                : 'Progresso: ${Formatters.currency(profitCents)} de ${Formatters.currency(goalCents)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Theme.of(context).colorScheme.outlineVariant,
              valueColor: AlwaysStoppedAnimation(context.palette.primary),
            ),
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: goalCents == 0 ? 'Definir meta' : 'Editar meta',
            icon: LucideIcons.target,
            expand: true,
            onPressed: () => _editGoal(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _editGoal(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(
      text: goalCents == 0 ? '' : Formatters.centsToInput(goalCents),
    );
    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Definir meta mensal'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Meta de lucro (R\$)',
            prefixText: 'R\$ ',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(
              Formatters.parseCurrencyToCents(controller.text),
            ),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null) {
      final period = ref.read(selectedPeriodProvider);
      await ref.read(repositoryProvider).setBusinessGoal(
            period.start.year,
            period.start.month,
            result,
          );
      ref.invalidate(dashboardProvider);
    }
  }
}

class _ProfitCard extends StatelessWidget {
  const _ProfitCard({required this.profitCents, required this.series});

  final int profitCents;
  final List<ChartPoint> series;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('LUCRO TOTAL (PERÍODO)', style: Theme.of(context).textTheme.labelSmall),
              ),
              Icon(
                LucideIcons.dollarSign,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            Formatters.currency(profitCents),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: context.palette.primary,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            '${series.length} dias acompanhados',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            child: series.isEmpty
                ? Center(
                    child: Text(
                      'Sem dados no período',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                : _SparkLine(series: series),
          ),
        ],
      ),
    );
  }
}

class _SparkLine extends StatelessWidget {
  const _SparkLine({required this.series});

  final List<ChartPoint> series;

  @override
  Widget build(BuildContext context) {
    final maxValue = series.fold<double>(
      1,
      (max, point) => point.valueCents > max ? point.valueCents.toDouble() : max,
    );
    final spots = series
        .asMap()
        .entries
        .map((entry) => FlSpot(entry.key.toDouble(), entry.value.valueCents.toDouble()))
        .toList();
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (series.length - 1).toDouble(),
        minY: 0,
        maxY: maxValue * 1.15,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.35,
            color: context.palette.primary,
            barWidth: 2.4,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  context.palette.primary.withValues(alpha: 0.25),
                  context.palette.primary.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Row(
        children: [
          Icon(icon, size: 19, color: context.palette.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentSales extends StatelessWidget {
  const _RecentSales({required this.sales});

  final List<Sale> sales;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(
          label: 'Vendas recentes',
          icon: LucideIcons.shoppingCart,
          trailing: TextButton(
            onPressed: () => context.go('/vendas'),
            child: const Text('Ver todas'),
          ),
        ),
        const SizedBox(height: AppTokens.space2),
        AppCard(
          padding: EdgeInsets.zero,
          child: sales.isEmpty
              ? const EmptyState(
                  icon: LucideIcons.shoppingCart,
                  title: 'Nenhuma venda ainda',
                  message: 'Quando você registrar uma venda, ela aparece aqui.',
                  compact: true,
                )
              : Column(
                  children: sales
                      .map(
                        (sale) => ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          leading: CircleAvatar(
                            backgroundColor: context.palette.primarySoft,
                            child: Icon(LucideIcons.shoppingBag, size: 17, color: context.palette.primary),
                          ),
                          title: Text(
                            sale.customerName,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurface,
                                ),
                          ),
                          subtitle: Text(
                            '${sale.itemCount} item(ns) · ${Formatters.date(sale.soldAt)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              AmountText(sale.totalCents, fontSize: 14),
                              const SizedBox(height: 4),
                              StatusBadge(
                                label: sale.paymentType.label,
                                tone: sale.paymentType == SalePaymentType.fiado
                                    ? BadgeTone.warning
                                    : BadgeTone.success,
                                compact: true,
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );
  }
}

class _RecentOpportunities extends StatelessWidget {
  const _RecentOpportunities({required this.opportunities});

  final List<dynamic> opportunities;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(
          label: 'Oportunidades',
          icon: LucideIcons.sparkles,
          trailing: TextButton(
            onPressed: () => context.go('/monitoramento/melhores-oportunidades'),
            child: const Text('Ver todas'),
          ),
        ),
        const SizedBox(height: AppTokens.space2),
        AppCard(
          padding: EdgeInsets.zero,
          child: opportunities.isEmpty
              ? const EmptyState(
                  icon: LucideIcons.radar,
                  title: 'Radar sem achados',
                  message: 'Crie uma busca programada para receber oportunidades.',
                  compact: true,
                )
              : Column(
                  children: opportunities.map((item) {
                    final title = item.title as String? ?? 'Oportunidade';
                    final price = item.priceCents as int? ?? 0;
                    final location = item.location as String? ?? '';
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: context.palette.primarySoft,
                          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        ),
                        child: Icon(LucideIcons.smartphone, size: 18, color: context.palette.primary),
                      ),
                      title: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                      ),
                      subtitle: Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      trailing: AmountText(price, fontSize: 13, color: context.palette.primary),
                      onTap: () => context.go('/monitoramento/melhores-oportunidades'),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }
}
