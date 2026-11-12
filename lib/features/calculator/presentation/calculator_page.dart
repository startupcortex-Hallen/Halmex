import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/product.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';

class CalculatorPage extends ConsumerStatefulWidget {
  const CalculatorPage({super.key});

  @override
  ConsumerState<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends ConsumerState<CalculatorPage> {
  final _costController = TextEditingController();
  final _extraController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _marginController = TextEditingController(text: '30');
  final _priceController = TextEditingController();
  Product? _product;

  @override
  void dispose() {
    _costController.dispose();
    _extraController.dispose();
    _quantityController.dispose();
    _marginController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  int get _cost => Formatters.parseCurrencyToCents(_costController.text);
  int get _extra => Formatters.parseCurrencyToCents(_extraController.text);
  int get _quantity => int.tryParse(_quantityController.text.trim()) ?? 1;
  double get _margin => double.tryParse(_marginController.text.replaceAll(',', '.').trim()) ?? 0;
  int get _price => Formatters.parseCurrencyToCents(_priceController.text);
  int get _unitCost => _cost + _extra;
  int get _lotCost => _unitCost * _quantity;
  int get _suggestedUnit => _margin >= 100 ? 0 : (_unitCost / (1 - _margin / 100)).round();
  int get _suggestedLot => _suggestedUnit * _quantity;
  int get _unitProfit => _price - _unitCost;
  int get _lotProfit => _unitProfit * _quantity;
  double get _practicedMargin => _price == 0 ? 0 : (_unitProfit / _price) * 100;

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider).valueOrNull ?? [];
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            title: 'Calculadora',
            subtitle: 'Descubra o preço mínimo e a margem antes de comprar ou revender.',
          ),
          const SizedBox(height: AppTokens.space4),
          SectionLabel(label: 'Entradas', icon: LucideIcons.calculator),
          const SizedBox(height: AppTokens.space2),
          AppCard(
            child: Column(
              children: [
                DropdownButtonFormField<String?>(
                  initialValue: _product?.id,
                  decoration: const InputDecoration(labelText: 'Produto (opcional)'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Selecionar produto')),
                    ...products.map(
                      (product) => DropdownMenuItem(
                        value: product.id,
                        child: Text(product.name, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (id) {
                    final product = products.where((e) => e.id == id).firstOrNull;
                    if (product != null) {
                      setState(() {
                        _product = product;
                        _costController.text = Formatters.centsToInput(product.costCents);
                        _extraController.text = Formatters.centsToInput(product.extraCostCents);
                        _priceController.text = Formatters.centsToInput(product.priceCents);
                      });
                    }
                  },
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Ao selecionar, preenche custo base e preço praticado automaticamente.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 700;
                    final fields = [
                      TextFormField(
                        controller: _costController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Custo base unitário (R\$)',
                          prefixText: 'R\$ ',
                        ),
                      ),
                      TextFormField(
                        controller: _extraController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Gastos extras unitário (R\$)',
                          prefixText: 'R\$ ',
                        ),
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
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 700;
                    final fields = [
                      TextFormField(
                        controller: _quantityController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(labelText: 'Quantidade do lote'),
                      ),
                      TextFormField(
                        controller: _marginController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Margem desejada (%)',
                          suffixText: '%',
                        ),
                      ),
                      TextFormField(
                        controller: _priceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Preço praticado unitário (R\$)',
                          prefixText: 'R\$ ',
                        ),
                      ),
                    ];
                    return wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: fields[0]),
                              const SizedBox(width: 12),
                              Expanded(child: fields[1]),
                              const SizedBox(width: 12),
                              Expanded(child: fields[2]),
                            ],
                          )
                        : Column(
                            children: [
                              fields[0],
                              const SizedBox(height: 12),
                              fields[1],
                              const SizedBox(height: 12),
                              fields[2],
                            ],
                          );
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [15, 20, 25, 30, 35, 40]
                      .map(
                        (value) => ChoiceChip(
                          label: Text('$value%'),
                          selected: _margin == value,
                          onSelected: (_) {
                            setState(() => _marginController.text = '$value');
                          },
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.calculator, size: 18, color: context.palette.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Custo total unitário: ${Formatters.currency(_unitCost)}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        'Custo total lote: ${Formatters.currency(_lotCost)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      _costController.clear();
                      _extraController.clear();
                      _quantityController.text = '1';
                      _marginController.text = '30';
                      _priceController.clear();
                      setState(() => _product = null);
                    },
                    child: const Text('Limpar'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Resultado', icon: LucideIcons.trendingUp),
          const SizedBox(height: AppTokens.space2),
          if (_unitCost <= 0 || _quantity <= 0)
            AppCard(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.palette.warningSoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(color: context.palette.warning.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.alertTriangle, size: 18, color: context.palette.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Dados incompletos para avaliar. Ajuste os campos obrigatórios para liberar o cálculo.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            AppCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ResultTile(
                          label: 'Preço mínimo sugerido (un)',
                          value: Formatters.currency(_suggestedUnit),
                          highlight: true,
                        ),
                      ),
                      Expanded(
                        child: _ResultTile(
                          label: 'Preço mínimo sugerido (lote)',
                          value: Formatters.currency(_suggestedLot),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: _ResultTile(
                          label: 'Lucro por unidade',
                          value: Formatters.currency(_unitProfit),
                          color: _unitProfit >= 0 ? context.palette.primary : context.palette.danger,
                        ),
                      ),
                      Expanded(
                        child: _ResultTile(
                          label: 'Lucro do lote',
                          value: Formatters.currency(_lotProfit),
                          color: _lotProfit >= 0 ? context.palette.primary : context.palette.danger,
                        ),
                      ),
                      Expanded(
                        child: _ResultTile(
                          label: 'Margem praticada',
                          value: Formatters.percent(_practicedMargin, decimals: 1),
                          color: _practicedMargin >= _margin ? context.palette.primary : context.palette.warning,
                        ),
                      ),
                    ],
                  ),
                  if (_price > 0 && _price < _suggestedUnit) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.palette.dangerSoft,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: context.palette.danger.withValues(alpha: 0.3)),
                      ),
                child: Text(
                  'O preço praticado está abaixo do mínimo sugerido para a margem desejada.',
                  style: TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.palette.danger,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.label,
    required this.value,
    this.highlight = false,
    this.color,
  });

  final String label;
  final String value;
  final bool highlight;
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
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: highlight ? 26 : 20,
            fontWeight: FontWeight.w700,
            color: color ?? (highlight ? context.palette.primary : Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ],
    );
  }
}

