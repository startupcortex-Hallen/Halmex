import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/product.dart';
import '../../../core/models/sale.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/product_image.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/status_badge.dart';

class SaleFormPage extends ConsumerStatefulWidget {
  const SaleFormPage({super.key, this.productId});

  final String? productId;

  @override
  ConsumerState<SaleFormPage> createState() => _SaleFormPageState();
}

class _SaleFormPageState extends ConsumerState<SaleFormPage> {
  static const _addProductValue = '__add_product__';

  final _formKey = GlobalKey<FormState>();
  final _productFieldKey = GlobalKey<FormFieldState<String>>();
  final _quantityController = TextEditingController(text: '1');
  final _priceController = TextEditingController();
  final _customerController = TextEditingController();
  final _phoneController = TextEditingController();
  final _installmentsController = TextEditingController(text: '3');
  final _tradeDescriptionController = TextEditingController();
  final _tradeValueController = TextEditingController();
  final _notesController = TextEditingController();

  Product? _product;
  DateTime _soldAt = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  String _deliveryType = 'pickup';
  SalePaymentType _paymentType = SalePaymentType.cash;
  int _warrantyDays = 0;
  bool _customWarranty = false;
  bool _saving = false;
  bool _loadedProduct = false;

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
    _customerController.dispose();
    _phoneController.dispose();
    _installmentsController.dispose();
    _tradeDescriptionController.dispose();
    _tradeValueController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _selectProduct(Product product) {
    setState(() {
      _product = product;
      _priceController.text = Formatters.centsToInput(product.priceCents);
    });
  }

  Future<void> _addProduct() async {
    final product = await showDialog<Product>(
      context: context,
      builder: (context) => _QuickProductDialog(
        onSave: (draft) {
          return ref
              .read(repositoryProvider)
              .saveProduct(
                Product(
                  id: const Uuid().v4(),
                  storeId: '',
                  name: draft.name,
                  imageUrl: draft.imageUrl,
                  priceCents: draft.priceCents,
                  costCents: draft.costCents,
                  stockQuantity: draft.stockQuantity,
                ),
              );
        },
      ),
    );
    if (product == null || !mounted) return;
    ref.invalidate(productsProvider);
    _selectProduct(product);
    AppSnackbar.success(context, 'Produto cadastrado.');
  }

  int get _quantity => int.tryParse(_quantityController.text.trim()) ?? 1;
  int get _unitPrice => Formatters.parseCurrencyToCents(_priceController.text);
  int get _tradeValue =>
      Formatters.parseCurrencyToCents(_tradeValueController.text);
  int get _total =>
      (_unitPrice * _quantity -
              (_paymentType == SalePaymentType.cashAndTrade ? _tradeValue : 0))
          .clamp(0, 1 << 31);
  int get _cost => (_product?.totalCostCents ?? 0) * _quantity;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_product == null) {
      AppSnackbar.error(context, 'Selecione um produto.');
      return;
    }
    if (_paymentType == SalePaymentType.fiado &&
        _customerController.text.trim().isEmpty) {
      AppSnackbar.error(context, 'Informe o nome do cliente para o fiado.');
      return;
    }
    setState(() => _saving = true);
    try {
      final customerName = _customerController.text.trim().isEmpty
          ? 'Cliente avulso'
          : _customerController.text.trim();
      final item = SaleItem(
        id: const Uuid().v4(),
        saleId: '',
        productId: _product!.id,
        productName: _product!.name,
        quantity: _quantity,
        unitPriceCents: _unitPrice,
        unitCostCents: _product!.totalCostCents,
        imageUrl: _product!.imageUrl,
      );
      final notes = [
        if (_notesController.text.trim().isNotEmpty)
          _notesController.text.trim(),
        if (_paymentType == SalePaymentType.cashAndTrade)
          'Troca: ${_tradeDescriptionController.text.trim()} (${Formatters.currency(_tradeValue)})',
      ].join('\n');
      final sale = Sale(
        id: '',
        storeId: '',
        customerId: '',
        customerName: customerName,
        customerPhone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        items: [item],
        paymentType: _paymentType,
        status: _paymentType == SalePaymentType.fiado
            ? SaleStatus.pending
            : SaleStatus.completed,
        totalCents: _total,
        costCents: _cost,
        soldAt: _soldAt,
        deliveryType: _deliveryType,
        warrantyDays: _warrantyDays,
        notes: notes,
        dueDate: _paymentType == SalePaymentType.fiado ? _dueDate : null,
        installments: _paymentType == SalePaymentType.fiado
            ? (int.tryParse(_installmentsController.text.trim()) ?? 1)
            : 1,
      );
      await ref.read(repositoryProvider).saveSale(sale);
      ref.invalidate(salesProvider);
      ref.invalidate(productsProvider);
      ref.invalidate(fiadosProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(warrantiesProvider);
      if (!mounted) return;
      AppSnackbar.success(context, 'Venda registrada com sucesso.');
      context.go('/vendas');
    } catch (error) {
      if (mounted)
        AppSnackbar.error(context, 'Erro ao registrar venda: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final products = productsAsync.valueOrNull ?? [];
    if (!_loadedProduct && widget.productId != null) {
      final match = products.where((e) => e.id == widget.productId).firstOrNull;
      if (match != null) {
        _loadedProduct = true;
        _product = match;
        _priceController.text = Formatters.centsToInput(match.priceCents);
      }
    }

    return PageScaffold(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Breadcrumb(onParent: () => context.go('/vendas')),
            PageHeader(
              title: 'Nova venda',
              actions: [
                OutlinedButton(
                  onPressed: () => context.go('/vendas'),
                  child: const Text('Cancelar'),
                ),
                GradientButton(
                  label: 'Registrar venda',
                  icon: LucideIcons.check,
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(
              label: 'Produto',
              icon: LucideIcons.package,
              trailing: TextButton.icon(
                onPressed: _addProduct,
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Adicionar produto'),
              ),
            ),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    key: _productFieldKey,
                    initialValue: _product?.id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Selecione o produto *',
                      hintText: 'Produto',
                    ),
                    items: [
                      ...products.map(
                        (product) => DropdownMenuItem(
                          value: product.id,
                          child: Row(
                            children: [
                              ProductImage(
                                url: product.imageUrl,
                                size: 28,
                                radius: 6,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${product.name} · ${Formatters.currency(product.priceCents)}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const DropdownMenuItem(
                        value: _addProductValue,
                        child: Row(
                          children: [
                            Icon(LucideIcons.plus, size: 18),
                            SizedBox(width: 8),
                            Text('Adicionar produto'),
                          ],
                        ),
                      ),
                    ],
                    selectedItemBuilder: (context) => [
                      ...products.map(
                        (product) => product.id == _product?.id
                            ? Row(
                                children: [
                                  ProductImage(
                                    url: product.imageUrl,
                                    size: 28,
                                    radius: 6,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${product.name} · ${Formatters.currency(product.priceCents)}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                '${product.name} · ${Formatters.currency(product.priceCents)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                      const Text('Adicionar produto'),
                    ],
                    onChanged: (id) {
                      if (id == _addProductValue) {
                        _productFieldKey.currentState?.didChange(_product?.id);
                        _addProduct();
                        return;
                      }
                      final product = products
                          .where((e) => e.id == id)
                          .firstOrNull;
                      if (product != null) _selectProduct(product);
                    },
                    validator: (value) =>
                        value == null ? 'Selecione um produto.' : null,
                  ),
                  if (productsAsync.hasValue && products.isEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Nenhum produto cadastrado. Selecione "Adicionar produto" para cadastrar o primeiro.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (_product != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Row(
                        children: [
                          ProductImage(url: _product!.imageUrl, size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _product!.name,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  'Estoque: ${_product!.stockQuantity} · Custo: ${Formatters.currency(_product!.totalCostCents)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(
                            label: _product!.isOutOfStock
                                ? 'Esgotado'
                                : 'Disponível',
                            tone: _product!.isOutOfStock
                                ? BadgeTone.danger
                                : BadgeTone.success,
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _quantityController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Quantidade *',
                          ),
                          validator: (value) {
                            final parsed = int.tryParse(value?.trim() ?? '');
                            if (parsed == null || parsed < 1)
                              return 'Quantidade inválida.';
                            return null;
                          },
                        ),
                        TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Valor unitário (R\$) *',
                            prefixText: 'R\$ ',
                          ),
                          validator: (value) {
                            if (Formatters.parseCurrencyToCents(value ?? '') <=
                                0) {
                              return 'Informe o valor.';
                            }
                            return null;
                          },
                        ),
                        InkWell(
                          onTap: _pickSaleDate,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Data da venda',
                              suffixIcon: Icon(LucideIcons.calendar, size: 16),
                            ),
                            child: Text(Formatters.date(_soldAt)),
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
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Entrega', icon: LucideIcons.truck),
            const SizedBox(height: AppTokens.space2),
            Row(
              children: [
                Expanded(
                  child: _ChoiceTile(
                    icon: LucideIcons.store,
                    title: 'Retirada / presencial',
                    selected: _deliveryType == 'pickup',
                    onTap: () => setState(() => _deliveryType = 'pickup'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ChoiceTile(
                    icon: LucideIcons.truck,
                    title: 'Precisa enviar',
                    selected: _deliveryType == 'shipping',
                    onTap: () => setState(() => _deliveryType = 'shipping'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(
              label: 'Forma de pagamento',
              icon: LucideIcons.creditCard,
            ),
            const SizedBox(height: AppTokens.space2),
            Column(
              children: SalePaymentType.values.map((type) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PaymentTile(
                    icon: switch (type) {
                      SalePaymentType.cash => LucideIcons.banknote,
                      SalePaymentType.fiado => LucideIcons.coins,
                      SalePaymentType.cashAndTrade => LucideIcons.repeat2,
                    },
                    title: type.label,
                    subtitle: switch (type) {
                      SalePaymentType.cash => 'Pagamento integral no ato',
                      SalePaymentType.fiado =>
                        'Registra uma conta a receber com parcelas',
                      SalePaymentType.cashAndTrade =>
                        'Recebe dinheiro e um item como parte do pagamento',
                    },
                    selected: _paymentType == type,
                    onTap: () => setState(() => _paymentType = type),
                  ),
                );
              }).toList(),
            ),
            if (_paymentType == SalePaymentType.fiado) ...[
              const SizedBox(height: AppTokens.space3),
              AppCard(
                child: Column(
                  children: [
                    TextFormField(
                      controller: _customerController,
                      decoration: const InputDecoration(
                        labelText: 'Nome do cliente *',
                        prefixIcon: Icon(LucideIcons.user, size: 18),
                      ),
                      validator: (value) {
                        if (_paymentType == SalePaymentType.fiado &&
                            (value == null || value.trim().isEmpty)) {
                          return 'Informe o nome do cliente.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefone',
                        hintText: '(00) 00000-0000',
                        prefixIcon: Icon(LucideIcons.phone, size: 18),
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 600;
                        final fields = [
                          TextFormField(
                            controller: _installmentsController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Número de parcelas *',
                            ),
                            validator: (value) {
                              if (_paymentType != SalePaymentType.fiado)
                                return null;
                              final parsed = int.tryParse(value?.trim() ?? '');
                              if (parsed == null || parsed < 1)
                                return 'Informe as parcelas.';
                              return null;
                            },
                          ),
                          InkWell(
                            onTap: _pickDueDate,
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Primeiro vencimento',
                                suffixIcon: Icon(
                                  LucideIcons.calendar,
                                  size: 16,
                                ),
                              ),
                              child: Text(Formatters.date(_dueDate)),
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
                  ],
                ),
              ),
            ],
            if (_paymentType == SalePaymentType.cashAndTrade) ...[
              const SizedBox(height: AppTokens.space3),
              AppCard(
                child: Column(
                  children: [
                    TextFormField(
                      controller: _tradeDescriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Item recebido na troca',
                        hintText: 'Ex: iPhone 11 64Gb',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _tradeValueController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Valor do item na troca (R\$)',
                        prefixText: 'R\$ ',
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppTokens.space5),
            SectionLabel(
              label: 'Garantia (opcional)',
              icon: LucideIcons.shield,
            ),
            const SizedBox(height: AppTokens.space2),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _WarrantyChip(
                  label: 'Sem garantia',
                  selected: !_customWarranty && _warrantyDays == 0,
                  onTap: () => setState(() {
                    _warrantyDays = 0;
                    _customWarranty = false;
                  }),
                ),
                _WarrantyChip(
                  label: '30 dias',
                  selected: !_customWarranty && _warrantyDays == 30,
                  onTap: () => setState(() {
                    _warrantyDays = 30;
                    _customWarranty = false;
                  }),
                ),
                _WarrantyChip(
                  label: '90 dias',
                  selected: !_customWarranty && _warrantyDays == 90,
                  onTap: () => setState(() {
                    _warrantyDays = 90;
                    _customWarranty = false;
                  }),
                ),
                _WarrantyChip(
                  label: 'Personalizado',
                  selected: _customWarranty,
                  onTap: () => setState(() => _customWarranty = true),
                ),
              ],
            ),
            if (_customWarranty) ...[
              const SizedBox(height: 10),
              TextFormField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Dias de garantia',
                  suffixText: 'dias',
                ),
                onChanged: (value) => _warrantyDays = int.tryParse(value) ?? 0,
              ),
            ],
            const SizedBox(height: AppTokens.space5),
            TextFormField(
              controller: _notesController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Observação (opcional)',
                hintText: 'Detalhes da venda, combinados, etc.',
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            AppCard(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final summary = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TOTAL DA VENDA',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          Formatters.currency(_total),
                          style: Theme.of(context).textTheme.displaySmall
                              ?.copyWith(color: context.palette.primary),
                        ),
                      ),
                      Text(
                        'Lucro estimado: ${Formatters.currency(_total - _cost)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  );
                  final button = GradientButton(
                    label: 'Registrar venda',
                    icon: LucideIcons.check,
                    loading: _saving,
                    expand: true,
                    onPressed: _save,
                  );
                  if (constraints.maxWidth < 520) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        summary,
                        const SizedBox(height: AppTokens.space3),
                        button,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: summary),
                      const SizedBox(width: AppTokens.space3),
                      SizedBox(width: 220, child: button),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: AppTokens.space4),
          ],
        ),
      ),
    );
  }

  Future<void> _pickSaleDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _soldAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _soldAt = picked);
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }
}

class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.onParent});

  final VoidCallback onParent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: context.palette.primarySoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                Icon(
                  LucideIcons.shoppingCart,
                  size: 10,
                  color: context.palette.primary,
                ),
                SizedBox(width: 4),
                Text(
                  'VENDAS',
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: context.palette.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '/',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onParent,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Nova venda',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? context.palette.primarySoft
          : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTokens.touchButton),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(
              color: selected
                  ? context.palette.primary.withValues(alpha: 0.45)
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? context.palette.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected
                        ? context.palette.primary
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? context.palette.primarySoft
          : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(
              color: selected
                  ? context.palette.primary.withValues(alpha: 0.45)
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: selected
                    ? context.palette.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? context.palette.primary
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  LucideIcons.checkCircle2,
                  size: 18,
                  color: context.palette.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WarrantyChip extends StatelessWidget {
  const _WarrantyChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _QuickProductDraft {
  const _QuickProductDraft({
    required this.name,
    required this.priceCents,
    required this.costCents,
    required this.stockQuantity,
    this.imageUrl,
  });

  final String name;
  final String? imageUrl;
  final int priceCents;
  final int costCents;
  final int stockQuantity;
}

class _QuickProductDialog extends StatefulWidget {
  const _QuickProductDialog({required this.onSave});

  final Future<Product> Function(_QuickProductDraft draft) onSave;

  @override
  State<_QuickProductDialog> createState() => _QuickProductDialogState();
}

class _QuickProductDialogState extends State<_QuickProductDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _costController = TextEditingController();
  final _stockController = TextEditingController(text: '1');
  final _imageUrlController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _costController.dispose();
    _stockController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final product = await widget.onSave(
        _QuickProductDraft(
          name: _nameController.text.trim(),
          imageUrl: _imageUrlController.text.trim().isEmpty
              ? null
              : _imageUrlController.text.trim(),
          priceCents: Formatters.parseCurrencyToCents(_priceController.text),
          costCents: Formatters.parseCurrencyToCents(_costController.text),
          stockQuantity: int.tryParse(_stockController.text.trim()) ?? 1,
        ),
      );
      if (mounted) Navigator.of(context).pop(product);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Erro ao cadastrar produto: $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adicionar produto'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nome do produto *',
                  hintText: 'Ex: iPhone 11 64Gb',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Informe o nome.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Preço de venda (R\$) *',
                  prefixText: 'R\$ ',
                ),
                validator: (value) =>
                    Formatters.parseCurrencyToCents(value ?? '') <= 0
                    ? 'Informe o preço.'
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _costController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Custo (R\$)',
                        prefixText: 'R\$ ',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _stockController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Estoque'),
                      validator: (value) {
                        final parsed = int.tryParse(value?.trim() ?? '');
                        if (parsed == null || parsed < 0) return 'Inválido.';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _imageUrlController,
                keyboardType: TextInputType.url,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'URL da imagem (opcional)',
                  hintText: 'https://...',
                  prefixIcon: Icon(LucideIcons.image, size: 18),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final uri = Uri.tryParse(text);
                  if (uri == null ||
                      (uri.scheme != 'http' && uri.scheme != 'https')) {
                    return 'Informe uma URL válida.';
                  }
                  return null;
                },
              ),
              if (_imageUrlController.text.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ProductImage(
                    url: _imageUrlController.text.trim(),
                    size: 72,
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Adicionar'),
        ),
      ],
    );
  }
}
