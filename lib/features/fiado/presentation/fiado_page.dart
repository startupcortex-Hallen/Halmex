import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/fiado.dart';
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
import '../../../shared/widgets/period_selector.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/search_input.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class FiadoPage extends ConsumerStatefulWidget {
  const FiadoPage({super.key});

  @override
  ConsumerState<FiadoPage> createState() => _FiadoPageState();
}

class _FiadoPageState extends ConsumerState<FiadoPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fiadosAsync = ref.watch(fiadosProvider);
    final filter = ref.watch(fiadoFilterProvider);
    final search = ref.watch(fiadoSearchProvider);
    final isMobile = Responsive.isMobile(context);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Fiado',
            actions: [
              GradientButton(
                label: 'Novo fiado',
                icon: LucideIcons.plus,
                onPressed: () => context.go('/fiado/novo'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          fiadosAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(child: Text('Erro ao carregar fiados: $error')),
            data: (fiados) {
              final filtered = fiados.where((fiado) {
                final normalized = search.trim().toLowerCase();
                final matchesSearch = normalized.isEmpty ||
                    fiado.customerName.toLowerCase().contains(normalized);
                final matchesFilter = switch (filter) {
                  'open' => fiado.status != FiadoStatus.paid && fiado.status != FiadoStatus.canceled,
                  'paid' => fiado.status == FiadoStatus.paid,
                  _ => true,
                };
                return matchesSearch && matchesFilter;
              }).toList();
              final total = fiados.fold(0, (sum, f) => sum + f.remainingCents);
              final open = fiados.where((f) => f.remainingCents > 0).length;
              final paid = fiados.fold(0, (sum, f) => sum + f.paidCents);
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
                              hintText: 'Buscar por cliente...',
                              onChanged: (value) =>
                                  ref.read(fiadoSearchProvider.notifier).state = value,
                              onClear: () => ref.read(fiadoSearchProvider.notifier).state = '',
                            ),
                            const SizedBox(height: AppTokens.space3),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: _Filters(
                                selected: filter,
                                onSelect: (value) =>
                                    ref.read(fiadoFilterProvider.notifier).state = value,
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
                              hintText: 'Buscar por cliente...',
                              onChanged: (value) =>
                                  ref.read(fiadoSearchProvider.notifier).state = value,
                              onClear: () => ref.read(fiadoSearchProvider.notifier).state = '',
                            ),
                          ),
                          const SizedBox(width: AppTokens.space3),
                          _Filters(
                            selected: filter,
                            onSelect: (value) =>
                                ref.read(fiadoFilterProvider.notifier).state = value,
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
                        label: 'Total a receber',
                        value: Formatters.currency(total),
                        footer: 'Saldo em aberto',
                        icon: LucideIcons.coins,
                        valueColor: context.palette.primary,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Fiados em aberto',
                        value: '$open',
                        footer: 'Contas pendentes',
                        icon: LucideIcons.hourglass,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Total quitado',
                        value: Formatters.currency(paid),
                        footer: 'Já recebido',
                        icon: LucideIcons.checkCircle2,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Atrasados',
                        value: '${fiados.where((f) => f.isOverdue).length}',
                        footer: 'Precisam de cobrança',
                        icon: LucideIcons.alertTriangle,
                        compact: isMobile,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    filtered.isEmpty ? 'Nenhum fiado' : '${filtered.length} fiado(s)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.space2),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.coins,
                        title: 'Nenhum fiado encontrado',
                        message: 'Registre um fiado para acompanhar quem deve e quanto falta receber.',
                        actionLabel: 'Novo fiado',
                        onAction: () => context.go('/fiado/novo'),
                      ),
                    )
                  else if (isMobile)
                    Column(
                      children: filtered
                          .map((fiado) => Padding(
                                padding: const EdgeInsets.only(bottom: AppTokens.space3),
                                child: _FiadoCard(fiado: fiado),
                              ))
                          .toList(),
                    )
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _FiadoTable(fiados: filtered),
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
    const filters = [('all', 'Todos'), ('open', 'A receber'), ('paid', 'Quitados')];
    return Row(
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
    );
  }
}

class _FiadoTable extends ConsumerWidget {
  const _FiadoTable({required this.fiados});

  final List<Fiado> fiados;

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
              Expanded(flex: 2, child: _Header('TOTAL')),
              Expanded(flex: 2, child: _Header('PAGO')),
              Expanded(flex: 2, child: _Header('SALDO')),
              Expanded(flex: 2, child: _Header('PRÓXIMO VENCIMENTO')),
              const SizedBox(width: 170, child: _Header('AÇÕES', align: TextAlign.right)),
            ],
          ),
        ),
        ...fiados.map(
          (fiado) => Container(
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fiado.customerName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                      ),
                      const SizedBox(height: 3),
                      StatusBadge(
                        label: fiado.isOverdue ? 'Atrasado' : fiado.status.label,
                        tone: fiado.isOverdue
                            ? BadgeTone.danger
                            : fiado.status == FiadoStatus.paid
                                ? BadgeTone.success
                                : BadgeTone.warning,
                        compact: true,
                      ),
                    ],
                  ),
                ),
                Expanded(flex: 2, child: AmountText(fiado.totalCents, fontSize: 14)),
                Expanded(flex: 2, child: AmountText(fiado.paidCents, fontSize: 14)),
                Expanded(
                  flex: 2,
                  child: AmountText(
                    fiado.remainingCents,
                    fontSize: 14,
                    color: fiado.remainingCents > 0 ? context.palette.primary : null,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    fiado.nextDueDate == null ? '—' : Formatters.date(fiado.nextDueDate!),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                SizedBox(
                  width: 170,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (fiado.remainingCents > 0)
                        SizedBox(
                          height: 36,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: context.palette.primarySoft,
                              foregroundColor: context.palette.primary,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: () => _showPaymentDialog(context, ref, fiado),
                            child: const Text('Receber'),
                          ),
                        ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Comprovante',
                        onPressed: () => ReceiptActions.shareFiado(context, ref, fiado),
                        icon: const Icon(LucideIcons.receipt, size: 17),
                      ),
                      IconButton(
                        tooltip: 'Detalhes',
                        onPressed: () => _showDetails(context, fiado),
                        icon: const Icon(LucideIcons.chevronRight, size: 18),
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

  Future<void> _showPaymentDialog(BuildContext context, WidgetRef ref, Fiado fiado) async {
    final controller = TextEditingController(text: Formatters.centsToInput(fiado.remainingCents));
    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Registrar recebimento'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Cliente: ${fiado.customerName}'),
            Text('Saldo: ${Formatters.currency(fiado.remainingCents)}'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Valor recebido (R\$)', prefixText: 'R\$ '),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(
              Formatters.parseCurrencyToCents(controller.text),
            ),
            child: const Text('Receber'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result <= 0) return;
    await ref.read(repositoryProvider).registerFiadoPayment(fiado.id, result);
    ref.invalidate(fiadosProvider);
    ref.invalidate(dashboardProvider);
    if (context.mounted) AppSnackbar.success(context, 'Recebimento registrado.');
  }

  void _showDetails(BuildContext context, Fiado fiado) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(fiado.customerName, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(fiado.description, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _Info(label: 'Total', value: Formatters.currency(fiado.totalCents))),
                  Expanded(child: _Info(label: 'Pago', value: Formatters.currency(fiado.paidCents))),
                  Expanded(
                    child: _Info(
                      label: 'Saldo',
                      value: Formatters.currency(fiado.remainingCents),
                      color: context.palette.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Parcelas', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              ...fiado.installments.map(
                (installment) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: installment.isPaid
                        ? context.palette.successSoft
                        : installment.isOverdue
                            ? context.palette.dangerSoft
                            : context.palette.warningSoft,
                    child: Icon(
                      installment.isPaid ? LucideIcons.check : LucideIcons.clock,
                      size: 14,
                      color: installment.isPaid
                          ? context.palette.success
                          : installment.isOverdue
                              ? context.palette.danger
                              : context.palette.warning,
                    ),
                  ),
                  title: Text('Parcela ${installment.number}'),
                  subtitle: Text(Formatters.date(installment.dueDate)),
                  trailing: AmountText(installment.amountCents, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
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

class _FiadoCard extends ConsumerWidget {
  const _FiadoCard({required this.fiado});

  final Fiado fiado;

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
                child: Text(
                      Formatters.initials(fiado.customerName),
                      style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: context.palette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(fiado.customerName, style: Theme.of(context).textTheme.titleSmall),
                    Text(
                      fiado.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: fiado.isOverdue ? 'Atrasado' : fiado.status.label,
                tone: fiado.isOverdue
                    ? BadgeTone.danger
                    : fiado.status == FiadoStatus.paid
                        ? BadgeTone.success
                        : BadgeTone.warning,
                compact: true,
              ),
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
            child: Row(
              children: [
                Expanded(child: _Info(label: 'Total', value: Formatters.currency(fiado.totalCents))),
                Expanded(child: _Info(label: 'Pago', value: Formatters.currency(fiado.paidCents))),
                Expanded(
                  child: _Info(
                    label: 'Saldo',
                    value: Formatters.currency(fiado.remainingCents),
                    color: context.palette.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  fiado.nextDueDate == null
                      ? 'Todas as parcelas quitadas'
                      : 'Próximo vencimento: ${Formatters.date(fiado.nextDueDate!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (fiado.remainingCents > 0)
                SizedBox(
                  height: 38,
                  child: GradientButton(
                    label: 'Receber',
                    compact: true,
                    onPressed: () async {
                      final controller = TextEditingController(
                        text: Formatters.centsToInput(fiado.remainingCents),
                      );
                      final result = await showDialog<int>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Registrar recebimento'),
                          content: TextField(
                            controller: controller,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Valor recebido (R\$)',
                              prefixText: 'R\$ ',
                            ),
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
                              child: const Text('Receber'),
                            ),
                          ],
                        ),
                      );
                      controller.dispose();
                      if (result == null || result <= 0) return;
                      await ref.read(repositoryProvider).registerFiadoPayment(fiado.id, result);
                      ref.invalidate(fiadosProvider);
                      ref.invalidate(dashboardProvider);
                      if (context.mounted) AppSnackbar.success(context, 'Recebimento registrado.');
                    },
                  ),
                ),
              IconButton(
                tooltip: 'Comprovante',
                onPressed: () => ReceiptActions.shareFiado(context, ref, fiado),
                icon: const Icon(LucideIcons.receipt, size: 17),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 8,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: color ?? Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

