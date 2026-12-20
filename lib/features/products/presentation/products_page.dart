import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/product.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/amount_text.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/negotiation_badge.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/product_image.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/search_input.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage> {
  final _searchController = TextEditingController();
  int _page = 0;
  static const _pageSize = 10;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final filter = ref.watch(productFilterProvider);
    final search = ref.watch(productSearchProvider);
    final isMobile = Responsive.isMobile(context);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Produtos',
            actions: [
              GradientButton(
                label: 'Novo produto',
                icon: LucideIcons.plus,
                onPressed: () => context.go('/produtos/novo'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          productsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) =>
                AppCard(child: Text('Erro ao carregar produtos: $error')),
            data: (products) {
              final filtered = _filter(products, filter, search);
              final pageCount = filtered.isEmpty
                  ? 1
                  : (filtered.length / _pageSize).ceil();
              final currentPage = _page.clamp(0, pageCount - 1);
              final pageItems = filtered
                  .skip(currentPage * _pageSize)
                  .take(_pageSize)
                  .toList();
              final stockValue = products.fold(
                0,
                (sum, p) => sum + p.totalCostCents * p.stockQuantity,
              );
              final potentialProfit = products.fold(
                0,
                (sum, p) => sum + p.profitCents * p.stockQuantity,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 720) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SearchInput(
                              controller: _searchController,
                              hintText: 'Buscar produto...',
                              onChanged: (value) =>
                                  ref
                                          .read(productSearchProvider.notifier)
                                          .state =
                                      value,
                              onClear: () =>
                                  ref
                                          .read(productSearchProvider.notifier)
                                          .state =
                                      '',
                            ),
                            const SizedBox(height: AppTokens.space3),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: _Filters(
                                selected: filter,
                                onSelect: (value) =>
                                    ref
                                            .read(
                                              productFilterProvider.notifier,
                                            )
                                            .state =
                                        value,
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
                              hintText: 'Buscar produto...',
                              onChanged: (value) =>
                                  ref
                                          .read(productSearchProvider.notifier)
                                          .state =
                                      value,
                              onClear: () =>
                                  ref
                                          .read(productSearchProvider.notifier)
                                          .state =
                                      '',
                            ),
                          ),
                          const SizedBox(width: AppTokens.space3),
                          _Filters(
                            selected: filter,
                            onSelect: (value) =>
                                ref.read(productFilterProvider.notifier).state =
                                    value,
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
                        label: 'Produtos',
                        value: '${products.length}',
                        footer:
                            '${products.where((e) => e.stockQuantity > 0).length} com estoque',
                        icon: LucideIcons.package,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Custo em estoque',
                        value: Formatters.currency(stockValue),
                        footer: 'Investimento atual',
                        icon: LucideIcons.wallet,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Lucro potencial',
                        value: Formatters.currency(potentialProfit),
                        footer: 'Se vender todo o estoque',
                        icon: LucideIcons.trendingUp,
                        valueColor: context.palette.primary,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Sem estoque',
                        value:
                            '${products.where((e) => e.stockQuantity <= 0).length}',
                        footer: 'Repor ou marcar vendido',
                        icon: LucideIcons.alertTriangle,
                        compact: isMobile,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    filtered.isEmpty
                        ? 'Nenhum produto'
                        : 'Mostrando ${currentPage * _pageSize + 1}–${currentPage * _pageSize + pageItems.length} de ${filtered.length} produto${filtered.length == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.space2),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.packageSearch,
                        title: 'Nenhum produto encontrado',
                        message: search.isNotEmpty
                            ? 'Ajuste a busca ou limpe os filtros.'
                            : 'Cadastre seu primeiro produto para começar a vender.',
                        actionLabel: 'Novo produto',
                        onAction: () => context.go('/produtos/novo'),
                      ),
                    )
                  else if (isMobile)
                    Column(
                      children: pageItems
                          .map(
                            (product) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppTokens.space3,
                              ),
                              child: _ProductMobileCard(product: product),
                            ),
                          )
                          .toList(),
                    )
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _ProductTable(products: pageItems),
                    ),
                  if (pageCount > 1) ...[
                    const SizedBox(height: AppTokens.space3),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Página anterior',
                          onPressed: currentPage > 0
                              ? () => setState(() => _page = currentPage - 1)
                              : null,
                          icon: const Icon(LucideIcons.chevronLeft, size: 18),
                        ),
                        Text(
                          '${currentPage + 1} / $pageCount',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        IconButton(
                          tooltip: 'Próxima página',
                          onPressed: currentPage < pageCount - 1
                              ? () => setState(() => _page = currentPage + 1)
                              : null,
                          icon: const Icon(LucideIcons.chevronRight, size: 18),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  List<Product> _filter(List<Product> products, String filter, String search) {
    final normalized = search.trim().toLowerCase();
    return products.where((product) {
      final matchesFilter = switch (filter) {
        'available' => product.status == ProductStatus.available,
        'reserved' => product.status == ProductStatus.reserved,
        'unavailable' => product.status == ProductStatus.unavailable,
        'sold' => product.status == ProductStatus.sold,
        _ => true,
      };
      final matchesSearch =
          normalized.isEmpty ||
          product.name.toLowerCase().contains(normalized) ||
          (product.brand ?? '').toLowerCase().contains(normalized) ||
          (product.model ?? '').toLowerCase().contains(normalized);
      return matchesFilter && matchesSearch;
    }).toList();
  }
}

class _Filters extends StatelessWidget {
  const _Filters({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    const filters = [
      ('all', 'Todos'),
      ('available', 'Disponíveis'),
      ('reserved', 'Reservados'),
      ('unavailable', 'Indisponíveis'),
      ('sold', 'Vendidos'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters
            .map(
              (entry) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterPill(
                  label: entry.$2,
                  selected: selected == entry.$1,
                  onTap: () => onSelect(entry.$1),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _ProductTable extends ConsumerWidget {
  const _ProductTable({required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppTokens.radiusMd),
            ),
          ),
          child: Row(
            children: [
              Expanded(flex: 4, child: _Header('PRODUTO')),
              Expanded(flex: 2, child: _Header('CUSTO TOTAL')),
              Expanded(flex: 2, child: _Header('ESTOQUE')),
              Expanded(flex: 2, child: _Header('PREÇO SUGERIDO')),
              Expanded(flex: 2, child: _Header('LUCRO ESTIMADO')),
              const SizedBox(
                width: 118,
                child: _Header('AÇÕES', align: TextAlign.right),
              ),
            ],
          ),
        ),
        ...products.map((product) => _ProductRow(product: product)),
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

class _ProductRow extends ConsumerWidget {
  const _ProductRow({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Row(
              children: [
                ProductImage(url: product.imageUrl, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          StatusBadge(
                            label: product.status.label,
                            tone: product.status == ProductStatus.available
                                ? BadgeTone.success
                                : product.status == ProductStatus.reserved
                                ? BadgeTone.warning
                                : BadgeTone.neutral,
                            compact: true,
                          ),
                          NegotiationModeBadge(
                            mode: product.negotiation.mode,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: AmountText(product.totalCostCents, fontSize: 14),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: StatusBadge(
                label: product.isOutOfStock
                    ? 'Esgotado'
                    : '${product.stockQuantity} un',
                tone: product.isOutOfStock
                    ? BadgeTone.danger
                    : BadgeTone.success,
                compact: true,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: AmountText(product.priceCents, fontSize: 14),
          ),
          Expanded(
            flex: 2,
            child: AmountText(
              product.profitCents,
              fontSize: 14,
              color: context.palette.primary,
            ),
          ),
          SizedBox(
            width: 118,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SizedBox(
                  height: 36,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: context.palette.primarySoft,
                      foregroundColor: context.palette.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: product.stockQuantity > 0
                        ? () => context.go('/vendas/nova?produto=${product.id}')
                        : null,
                    icon: const Icon(LucideIcons.shoppingCart, size: 14),
                    label: const Text('Vender'),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Ações do produto',
                  icon: const Icon(LucideIcons.moreVertical, size: 18),
                  onSelected: (value) => _handleAction(context, ref, value),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
                    PopupMenuItem(value: 'sell', child: Text('Vender')),
                    PopupMenuItem(value: 'delete', child: Text('Excluir')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleAction(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    switch (value) {
      case 'edit':
        context.go('/produtos/editar/${product.id}');
      case 'duplicate':
        try {
          final copy = product.copyWith(
            id: '',
            name: '${product.name} (cópia)',
          );
          await ref.read(repositoryProvider).saveProduct(copy);
          ref.invalidate(productsProvider);
          ref.invalidate(dashboardProvider);
          if (context.mounted) {
            AppSnackbar.success(context, 'Produto duplicado.');
          }
        } catch (error) {
          if (context.mounted) {
            AppSnackbar.error(context, 'Não foi possível duplicar: $error');
          }
        }
      case 'sell':
        context.go('/vendas/nova?produto=${product.id}');
      case 'delete':
        final confirmed = await ConfirmDialog.show(
          context,
          title: 'Excluir produto?',
          message:
              '“${product.name}” será removido da listagem. Vendas antigas serão preservadas.',
          confirmLabel: 'Excluir',
          destructive: true,
        );
        if (!confirmed || !context.mounted) return;
        try {
          await ref.read(repositoryProvider).deleteProduct(product.id);
          ref.invalidate(productsProvider);
          ref.invalidate(dashboardProvider);
          if (context.mounted) {
            AppSnackbar.success(context, 'Produto excluído.');
          }
        } catch (error) {
          if (context.mounted) {
            AppSnackbar.error(context, 'Não foi possível excluir: $error');
          }
        }
    }
  }
}

class _ProductMobileCard extends ConsumerWidget {
  const _ProductMobileCard({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      onTap: () => context.go('/produtos/editar/${product.id}'),
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProductImage(url: product.imageUrl, size: 58),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        StatusBadge(
                          label: product.status.label,
                          tone: product.status == ProductStatus.available
                              ? BadgeTone.success
                              : BadgeTone.warning,
                          compact: true,
                        ),
                        NegotiationModeBadge(
                          mode: product.negotiation.mode,
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _MobileLabel('VALOR')),
                    Expanded(
                      child: _MobileLabel(
                        'PREÇO SUGERIDO',
                        align: TextAlign.right,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: AmountText(product.totalCostCents, fontSize: 16),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: AmountText(product.priceCents, fontSize: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: StatusBadge(
                        label: product.isOutOfStock
                            ? 'Esgotado'
                            : '${product.stockQuantity} em estoque',
                        tone: product.isOutOfStock
                            ? BadgeTone.danger
                            : BadgeTone.success,
                        compact: true,
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'Lucro ${Formatters.currency(product.profitCents)}',
                          style: TextStyle(
                            fontFamily: 'Sora',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: context.palette.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GradientButton(
                  label: 'Vender',
                  icon: LucideIcons.shoppingCart,
                  compact: true,
                  onPressed: product.stockQuantity > 0
                      ? () => context.go('/vendas/nova?produto=${product.id}')
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Ações do produto',
                icon: const Icon(LucideIcons.moreVertical, size: 18),
                onSelected: (value) async {
                  if (value == 'edit') {
                    context.go('/produtos/editar/${product.id}');
                  } else if (value == 'duplicate') {
                    try {
                      final copy = product.copyWith(
                        id: '',
                        name: '${product.name} (cópia)',
                      );
                      await ref.read(repositoryProvider).saveProduct(copy);
                      ref.invalidate(productsProvider);
                      ref.invalidate(dashboardProvider);
                      if (context.mounted) {
                        AppSnackbar.success(context, 'Produto duplicado.');
                      }
                    } catch (error) {
                      if (context.mounted) {
                        AppSnackbar.error(
                          context,
                          'Não foi possível duplicar: $error',
                        );
                      }
                    }
                  } else if (value == 'delete') {
                    final confirmed = await ConfirmDialog.show(
                      context,
                      title: 'Excluir produto?',
                      message: '“${product.name}” será removido da listagem.',
                      confirmLabel: 'Excluir',
                      destructive: true,
                    );
                    if (!confirmed || !context.mounted) return;
                    try {
                      await ref
                          .read(repositoryProvider)
                          .deleteProduct(product.id);
                      ref.invalidate(productsProvider);
                      ref.invalidate(dashboardProvider);
                      if (context.mounted) {
                        AppSnackbar.success(context, 'Produto excluído.');
                      }
                    } catch (error) {
                      if (context.mounted) {
                        AppSnackbar.error(
                          context,
                          'Não foi possível excluir: $error',
                        );
                      }
                    }
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Editar')),
                  PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
                  PopupMenuItem(value: 'delete', child: Text('Excluir')),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MobileLabel extends StatelessWidget {
  const _MobileLabel(this.label, {this.align = TextAlign.left});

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
        letterSpacing: 0.8,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
