import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/service_order.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/receipt_actions.dart';
import '../../../shared/widgets/amount_text.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/search_input.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class ServiceOrdersPage extends ConsumerStatefulWidget {
  const ServiceOrdersPage({super.key});

  @override
  ConsumerState<ServiceOrdersPage> createState() => _ServiceOrdersPageState();
}

class _ServiceOrdersPageState extends ConsumerState<ServiceOrdersPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(serviceOrdersProvider);
    final filter = ref.watch(serviceOrderFilterProvider);
    final search = ref.watch(serviceOrderSearchProvider);
    final isMobile = Responsive.isMobile(context);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Ordem de Serviço',
            actions: [
              GradientButton(
                label: 'Nova OS',
                icon: LucideIcons.plus,
                onPressed: () => context.go('/ordem-de-servico/nova'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          ordersAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(child: Text('Erro ao carregar OS: $error')),
            data: (orders) {
              final filtered = orders.where((order) {
                final normalized = search.trim().toLowerCase();
                final matchesSearch = normalized.isEmpty ||
                    order.customerName.toLowerCase().contains(normalized) ||
                    order.device.toLowerCase().contains(normalized);
                final matchesFilter = switch (filter) {
                  'open' => order.status == ServiceOrderStatus.open,
                  'ready' => order.status == ServiceOrderStatus.ready,
                  'late' => order.status == ServiceOrderStatus.late || order.isLate,
                  'delivered' => order.status == ServiceOrderStatus.delivered,
                  _ => true,
                };
                return matchesSearch && matchesFilter;
              }).toList();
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
                              hintText: 'Buscar por cliente ou aparelho...',
                              onChanged: (value) =>
                                  ref.read(serviceOrderSearchProvider.notifier).state = value,
                              onClear: () => ref.read(serviceOrderSearchProvider.notifier).state = '',
                            ),
                            const SizedBox(height: AppTokens.space3),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: _Filters(
                                selected: filter,
                                onSelect: (value) =>
                                    ref.read(serviceOrderFilterProvider.notifier).state = value,
                              ),
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(
                            child: SearchInput(
                              controller: _searchController,
                              hintText: 'Buscar por cliente ou aparelho...',
                              onChanged: (value) =>
                                  ref.read(serviceOrderSearchProvider.notifier).state = value,
                              onClear: () => ref.read(serviceOrderSearchProvider.notifier).state = '',
                            ),
                          ),
                          const SizedBox(width: AppTokens.space3),
                          _Filters(
                            selected: filter,
                            onSelect: (value) =>
                                ref.read(serviceOrderFilterProvider.notifier).state = value,
                          ),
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
                        label: 'Abertas',
                        value: '${orders.where((e) => e.status == ServiceOrderStatus.open).length}',
                        footer: 'Na bancada',
                        icon: LucideIcons.wrench,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Prontas',
                        value: '${orders.where((e) => e.status == ServiceOrderStatus.ready).length}',
                        footer: 'Aguardando o cliente',
                        icon: LucideIcons.checkCircle2,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Atrasadas',
                        value: '${orders.where((e) => e.isLate).length}',
                        footer: 'Passaram da previsão',
                        icon: LucideIcons.alertTriangle,
                        valueColor: context.palette.danger,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Faturamento',
                        value: Formatters.currency(orders.fold(0, (sum, e) => sum + e.totalCents)),
                        footer: 'Total das OS',
                        icon: LucideIcons.dollarSign,
                        compact: isMobile,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    filtered.isEmpty ? 'Nenhuma OS' : '${filtered.length} OS',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.space2),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.wrench,
                        title: 'Nenhuma ordem de serviço',
                        message: 'Abra sua primeira OS: quem é o cliente, o que ele deixou e o que você vai fazer.',
                        actionLabel: 'Abrir primeira OS',
                        onAction: () => context.go('/ordem-de-servico/nova'),
                      ),
                    )
                  else if (isMobile)
                    Column(
                      children: filtered
                          .map((order) => Padding(
                                padding: const EdgeInsets.only(bottom: AppTokens.space3),
                                child: _OrderCard(order: order),
                              ))
                          .toList(),
                    )
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _OrdersTable(orders: filtered),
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

class _Filters extends StatelessWidget {
  const _Filters({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    const filters = [
      ('all', 'Todas'),
      ('open', 'Abertas'),
      ('ready', 'Prontas'),
      ('late', 'Atrasadas'),
      ('delivered', 'Entregues'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters
            .map((entry) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterPill(
                    label: entry.$2,
                    selected: selected == entry.$1,
                    onTap: () => onSelect(entry.$1),
                  ),
                ))
            .toList(),
      ),
    );
  }
}

class _OrdersTable extends ConsumerWidget {
  const _OrdersTable({required this.orders});

  final List<ServiceOrder> orders;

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
              Expanded(flex: 3, child: _Header('APARELHO')),
              Expanded(flex: 2, child: _Header('STATUS')),
              Expanded(flex: 2, child: _Header('PREVISÃO')),
              Expanded(flex: 2, child: _Header('VALOR', align: TextAlign.right)),
              const SizedBox(width: 120, child: _Header('AÇÕES', align: TextAlign.right)),
            ],
          ),
        ),
        ...orders.map(
          (order) => Container(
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
                    order.customerName,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    order.device,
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
                      label: order.isLate ? 'Atrasada' : order.status.label,
                      tone: order.isLate
                          ? BadgeTone.danger
                          : order.status == ServiceOrderStatus.ready
                              ? BadgeTone.success
                              : order.status == ServiceOrderStatus.delivered
                                  ? BadgeTone.neutral
                                  : BadgeTone.warning,
                      compact: true,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    order.estimatedDelivery == null
                        ? '—'
                        : Formatters.date(order.estimatedDelivery!),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AmountText(order.totalCents, fontSize: 14),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      PopupMenuButton<String>(
                        tooltip: 'Ações da OS',
                        icon: const Icon(LucideIcons.moreVertical, size: 18),
                        onSelected: (value) => _handleAction(context, ref, order, value),
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'receipt', child: Text('Comprovante')),
                          PopupMenuItem(value: 'ready', child: Text('Marcar como pronta')),
                          PopupMenuItem(value: 'delivered', child: Text('Marcar como entregue')),
                          PopupMenuItem(value: 'open', child: Text('Reabrir')),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleAction(
    BuildContext context,
    WidgetRef ref,
    ServiceOrder order,
    String value,
  ) async {
    if (value == 'receipt') {
      await ReceiptActions.shareServiceOrder(context, ref, order);
      return;
    }
    final status = switch (value) {
      'ready' => ServiceOrderStatus.ready,
      'delivered' => ServiceOrderStatus.delivered,
      _ => ServiceOrderStatus.open,
    };
    await ref.read(repositoryProvider).updateServiceOrderStatus(order.id, status);
    ref.invalidate(serviceOrdersProvider);
    ref.invalidate(dashboardProvider);
    if (context.mounted) AppSnackbar.success(context, 'OS atualizada.');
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

class _OrderCard extends ConsumerWidget {
  const _OrderCard({required this.order});

  final ServiceOrder order;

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
                child: Icon(LucideIcons.wrench, size: 18, color: context.palette.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.customerName, style: Theme.of(context).textTheme.titleSmall),
                    Text(
                      order.device,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: order.isLate ? 'Atrasada' : order.status.label,
                tone: order.isLate
                    ? BadgeTone.danger
                    : order.status == ServiceOrderStatus.ready
                        ? BadgeTone.success
                        : BadgeTone.warning,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            order.serviceDescription,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  order.estimatedDelivery == null
                      ? 'Sem previsão'
                      : 'Previsão: ${Formatters.date(order.estimatedDelivery!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              AmountText(order.totalCents, fontSize: 15),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await ref.read(repositoryProvider).updateServiceOrderStatus(
                          order.id,
                          ServiceOrderStatus.ready,
                        );
                    ref.invalidate(serviceOrdersProvider);
                    if (context.mounted) AppSnackbar.success(context, 'OS marcada como pronta.');
                  },
                  child: const Text('Pronta'),
                ),
              ),
              IconButton(
                tooltip: 'Comprovante',
                onPressed: () => ReceiptActions.shareServiceOrder(context, ref, order),
                icon: const Icon(LucideIcons.receipt, size: 17),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GradientButton(
                  label: 'Entregue',
                  compact: true,
                  onPressed: () async {
                    await ref.read(repositoryProvider).updateServiceOrderStatus(
                          order.id,
                          ServiceOrderStatus.delivered,
                        );
                    ref.invalidate(serviceOrdersProvider);
                    if (context.mounted) AppSnackbar.success(context, 'OS entregue.');
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

