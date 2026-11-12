import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/warranty.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/receipt_actions.dart';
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

class WarrantiesPage extends ConsumerStatefulWidget {
  const WarrantiesPage({super.key});

  @override
  ConsumerState<WarrantiesPage> createState() => _WarrantiesPageState();
}

class _WarrantiesPageState extends ConsumerState<WarrantiesPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warrantiesAsync = ref.watch(warrantiesProvider);
    final filter = ref.watch(warrantyFilterProvider);
    final search = ref.watch(warrantySearchProvider);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Garantias',
            actions: [
              GradientButton(
                label: 'Nova garantia',
                icon: LucideIcons.plus,
                onPressed: () => _showCreateDialog(context, ref),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          warrantiesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(child: Text('Erro ao carregar garantias: $error')),
            data: (warranties) {
              final filtered = warranties.where((warranty) {
                final normalized = search.trim().toLowerCase();
                final matchesSearch = normalized.isEmpty ||
                    warranty.customerName.toLowerCase().contains(normalized) ||
                    warranty.productName.toLowerCase().contains(normalized);
                final status = warranty.computedStatus;
                final matchesFilter = switch (filter) {
                  'active' => status == WarrantyStatus.active,
                  'expiring' => status == WarrantyStatus.expiring,
                  'expired' => status == WarrantyStatus.expired,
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
                              hintText: 'Buscar por cliente ou produto...',
                              onChanged: (value) =>
                                  ref.read(warrantySearchProvider.notifier).state = value,
                              onClear: () => ref.read(warrantySearchProvider.notifier).state = '',
                            ),
                            const SizedBox(height: AppTokens.space3),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: _Filters(
                                selected: filter,
                                onSelect: (value) =>
                                    ref.read(warrantyFilterProvider.notifier).state = value,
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
                              hintText: 'Buscar por cliente ou produto...',
                              onChanged: (value) =>
                                  ref.read(warrantySearchProvider.notifier).state = value,
                              onClear: () => ref.read(warrantySearchProvider.notifier).state = '',
                            ),
                          ),
                          const SizedBox(width: AppTokens.space3),
                          _Filters(
                            selected: filter,
                            onSelect: (value) =>
                                ref.read(warrantyFilterProvider.notifier).state = value,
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
                        label: 'Na garantia',
                        value: '${warranties.where((e) => e.computedStatus == WarrantyStatus.active).length}',
                        footer: 'Dentro do prazo',
                        icon: LucideIcons.shield,
                        compact: true,
                      ),
                      StatCard(
                        label: 'Vencendo',
                        value: '${warranties.where((e) => e.computedStatus == WarrantyStatus.expiring).length}',
                        footer: 'Próximos 7 dias',
                        icon: LucideIcons.clock,
                        valueColor: context.palette.warning,
                        compact: true,
                      ),
                      StatCard(
                        label: 'Expiradas',
                        value: '${warranties.where((e) => e.computedStatus == WarrantyStatus.expired).length}',
                        footer: 'Prazo encerrado',
                        icon: LucideIcons.shieldOff,
                        compact: true,
                      ),
                      StatCard(
                        label: 'Total',
                        value: '${warranties.length}',
                        footer: 'Garantias registradas',
                        icon: LucideIcons.receipt,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    filtered.isEmpty ? 'Nenhuma garantia' : '${filtered.length} garantia(s)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.space2),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.shield,
                        title: 'Nenhuma garantia registrada',
                        message: 'Registre o prazo combinado nas suas vendas e acompanhe aqui o que está na garantia, vencendo ou expirado.',
                        actionLabel: 'Registrar primeira garantia',
                        onAction: () => _showCreateDialog(context, ref),
                      ),
                    )
                  else
                    Column(
                      children: filtered
                          .map((warranty) => Padding(
                                padding: const EdgeInsets.only(bottom: AppTokens.space3),
                                child: _WarrantyCard(warranty: warranty),
                              ))
                          .toList(),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final customerController = TextEditingController();
    final productController = TextEditingController();
    final phoneController = TextEditingController();
    final termsController = TextEditingController();
    var start = DateTime.now();
    var days = 30;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Nova garantia'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: customerController,
                      decoration: const InputDecoration(labelText: 'Cliente *'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty ? 'Informe o cliente.' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Telefone'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: productController,
                      decoration: const InputDecoration(labelText: 'Produto *'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty ? 'Informe o produto.' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            initialValue: '30',
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Dias de garantia'),
                            onChanged: (value) => days = int.tryParse(value) ?? 30,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: start,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now().add(const Duration(days: 3650)),
                              );
                              if (picked != null) setState(() => start = picked);
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Início',
                                suffixIcon: Icon(LucideIcons.calendar, size: 16),
                              ),
                              child: Text(Formatters.date(start)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: termsController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Termos (opcional)',
                        hintText: 'Condições da garantia...',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(context).pop(true);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      final warranty = Warranty(
        id: const Uuid().v4(),
        storeId: '',
        customerName: customerController.text.trim(),
        customerPhone: phoneController.text.trim().isEmpty ? null : phoneController.text.trim(),
        productName: productController.text.trim(),
        startsAt: start,
        endsAt: start.add(Duration(days: days)),
        terms: termsController.text.trim(),
      );
      await ref.read(repositoryProvider).saveWarranty(warranty);
      ref.invalidate(warrantiesProvider);
      ref.invalidate(dashboardProvider);
      if (context.mounted) AppSnackbar.success(context, 'Garantia registrada.');
    }
    customerController.dispose();
    productController.dispose();
    phoneController.dispose();
    termsController.dispose();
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
      ('active', 'Ativas'),
      ('expiring', 'Vencendo'),
      ('expired', 'Expiradas'),
    ];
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

class _WarrantyCard extends ConsumerWidget {
  const _WarrantyCard({required this.warranty});

  final Warranty warranty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = warranty.computedStatus;
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: status == WarrantyStatus.expired
                  ? context.palette.dangerSoft
                  : status == WarrantyStatus.expiring
                      ? context.palette.warningSoft
                      : context.palette.successSoft,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
            child: Icon(
              status == WarrantyStatus.expired ? LucideIcons.shieldOff : LucideIcons.shield,
              size: 21,
              color: status == WarrantyStatus.expired
                  ? context.palette.danger
                  : status == WarrantyStatus.expiring
                      ? context.palette.warning
                      : context.palette.success,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(warranty.productName, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  '${warranty.customerName}${warranty.customerPhone == null ? '' : ' · ${Formatters.phone(warranty.customerPhone!)}'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusBadge(
                label: status.label,
                tone: status == WarrantyStatus.expired
                    ? BadgeTone.danger
                    : status == WarrantyStatus.expiring
                        ? BadgeTone.warning
                        : BadgeTone.success,
                compact: true,
              ),
              const SizedBox(height: 6),
              Text(
                '${Formatters.date(warranty.startsAt)} → ${Formatters.date(warranty.endsAt)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Comprovante',
            onPressed: () => ReceiptActions.shareWarranty(context, ref, warranty),
            icon: const Icon(LucideIcons.receipt, size: 17),
          ),
        ],
      ),
    );
  }
}

