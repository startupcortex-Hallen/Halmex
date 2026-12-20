import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/product.dart';
import '../../../core/models/product_negotiation.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/section_label.dart';

class ProductFormPage extends ConsumerStatefulWidget {
  const ProductFormPage({super.key, this.productId});

  final String? productId;

  @override
  ConsumerState<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends ConsumerState<ProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _categoryController = TextEditingController();
  final _costController = TextEditingController();
  final _priceController = TextEditingController();
  final _stockController = TextEditingController(text: '1');
  final _minStockController = TextEditingController(text: '0');
  final _imeiController = TextEditingController();
  final _serialController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _storageController = TextEditingController();
  final _ramController = TextEditingController();
  final _batteryController = TextEditingController();
  final _locationController = TextEditingController();
  final _internalNotesController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final _tradeMinCashController = TextEditingController();
  final _tradeCategoriesController = TextEditingController();
  final _tradeNotesController = TextEditingController();

  ProductStatus _status = ProductStatus.available;
  String _condition = 'Usado';
  bool _dualSim = false;
  NegotiationMode _negotiationMode = NegotiationMode.cashOnly;
  bool _tradeAcceptSameCategory = true;
  bool _tradeAcceptOtherCategories = true;
  bool _tradeAcceptCustomProposals = false;
  List<ProductExpense> _expenses = [];
  List<String> _imageUrls = [];
  final List<Uint8List> _pickedImages = [];
  bool _saving = false;
  bool _loaded = false;

  @override
  void dispose() {
    _nameController.dispose();
    _categoryController.dispose();
    _costController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _minStockController.dispose();
    _imeiController.dispose();
    _serialController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _storageController.dispose();
    _ramController.dispose();
    _batteryController.dispose();
    _locationController.dispose();
    _internalNotesController.dispose();
    _descriptionController.dispose();
    _imageUrlController.dispose();
    _tradeMinCashController.dispose();
    _tradeCategoriesController.dispose();
    _tradeNotesController.dispose();
    super.dispose();
  }

  void _load(Product product) {
    if (_loaded) return;
    _loaded = true;
    _nameController.text = product.name;
    _categoryController.text = product.category ?? '';
    _costController.text = Formatters.centsToInput(product.costCents);
    _priceController.text = Formatters.centsToInput(product.priceCents);
    _stockController.text = '${product.stockQuantity}';
    _minStockController.text = '${product.minStock}';
    _imeiController.text = product.imei ?? '';
    _serialController.text = product.serialNumber ?? '';
    _brandController.text = product.brand ?? '';
    _modelController.text = product.model ?? '';
    _storageController.text = product.storage ?? '';
    _ramController.text = product.ram ?? '';
    _batteryController.text = product.batteryHealth ?? '';
    _locationController.text = product.location ?? '';
    _internalNotesController.text = product.internalNotes;
    _descriptionController.text = product.description;
    _imageUrls = {
      ...product.imageUrls.where((url) => url.trim().isNotEmpty),
      if (product.imageUrl?.trim().isNotEmpty ?? false)
        product.imageUrl!.trim(),
    }.toList();
    _imageUrlController.text = '';
    _status = product.status;
    _condition = product.condition;
    _dualSim = product.dualSim ?? false;
    final negotiation = product.negotiation;
    _negotiationMode = negotiation.mode;
    _tradeMinCashController.text = negotiation.minCashCents > 0
        ? Formatters.centsToInput(negotiation.minCashCents)
        : '';
    _tradeCategoriesController.text = negotiation.acceptedCategories.join(', ');
    _tradeNotesController.text = negotiation.notes;
    _tradeAcceptSameCategory = negotiation.acceptSameCategory;
    _tradeAcceptOtherCategories = negotiation.acceptOtherCategories;
    _tradeAcceptCustomProposals =
        negotiation.acceptCustomProposals ||
        negotiation.mode == NegotiationMode.openToOffers;
    _expenses = product.expenses.isNotEmpty
        ? List.of(product.expenses)
        : product.extraCostCents > 0
        ? [
            ProductExpense(
              description: 'Gastos adicionais',
              amountCents: product.extraCostCents,
            ),
          ]
        : [];
  }

  Future<void> _pickImages() async {
    final picker = ImagePicker();
    final files = await picker.pickMultiImage(imageQuality: 82);
    if (files.isEmpty) return;
    final selected = <Uint8List>[];
    for (final file in files) {
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        if (mounted)
          AppSnackbar.error(context, 'Cada imagem deve ter no máximo 5 MB.');
        continue;
      }
      selected.add(bytes);
    }
    if (!mounted || selected.isEmpty) return;
    setState(() => _pickedImages.addAll(selected));
  }

  Future<void> _addExpense() async {
    final descriptionController = TextEditingController();
    final amountController = TextEditingController();
    final added = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adicionar gasto'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: descriptionController,
              decoration: const InputDecoration(
                labelText: 'Descrição',
                hintText: 'Ex: frete, embalagem, taxa',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Valor (R\$)',
                prefixText: 'R\$ ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (descriptionController.text.trim().isEmpty ||
                  Formatters.parseCurrencyToCents(amountController.text) <= 0) {
                return;
              }
              Navigator.of(context).pop(true);
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    if (added == true) {
      setState(() {
        _expenses = [
          ..._expenses,
          ProductExpense(
            description: descriptionController.text.trim(),
            amountCents: Formatters.parseCurrencyToCents(amountController.text),
          ),
        ];
      });
    }
    descriptionController.dispose();
    amountController.dispose();
  }

  Future<void> _publishToMarketplace() async {
    if (widget.productId == null) return;
    try {
      await ref
          .read(repositoryProvider)
          .publishMarketplaceListing(
            productId: widget.productId!,
            priceCents: Formatters.parseCurrencyToCents(_priceController.text),
            description: _descriptionController.text.trim(),
          );
      ref.invalidate(marketplaceFeedProvider);
      if (mounted)
        AppSnackbar.success(context, 'Produto publicado no marketplace.');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao publicar: $error');
    }
  }

  ProductNegotiation? _buildNegotiation() {
    if (_negotiationMode == NegotiationMode.cashOnly) {
      return const ProductNegotiation();
    }
    final minCash =
        _negotiationMode == NegotiationMode.tradePlusCash ||
            _negotiationMode == NegotiationMode.openToOffers
        ? Formatters.parseCurrencyToCents(_tradeMinCashController.text)
        : 0;
    if (_negotiationMode == NegotiationMode.tradePlusCash && minCash <= 0) {
      AppSnackbar.error(
        context,
        'Informe o valor mínimo de dinheiro na negociação.',
      );
      return null;
    }
    final categories = _tradeCategoriesController.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
    if (!_tradeAcceptSameCategory &&
        !_tradeAcceptOtherCategories &&
        categories.isEmpty) {
      AppSnackbar.error(
        context,
        'Escolha ao menos uma categoria aceita na troca.',
      );
      return null;
    }
    return ProductNegotiation(
      mode: _negotiationMode,
      minCashCents: minCash,
      acceptSameCategory: _tradeAcceptSameCategory,
      acceptOtherCategories: _tradeAcceptOtherCategories,
      acceptedCategories: categories,
      acceptCustomProposals: _negotiationMode == NegotiationMode.openToOffers
          ? true
          : _tradeAcceptCustomProposals,
      notes: _tradeNotesController.text.trim(),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final negotiation = _buildNegotiation();
    if (negotiation == null) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(repositoryProvider);
      final existing = widget.productId == null
          ? null
          : await repo.getProduct(widget.productId!);
      final productId = existing?.id ?? const Uuid().v4();
      final urls = List<String>.from(_imageUrls);
      final typedUrl = _imageUrlController.text.trim();
      if (typedUrl.isNotEmpty && !urls.contains(typedUrl)) {
        urls.insert(0, typedUrl);
      }
      for (final bytes in _pickedImages) {
        urls.add(
          await repo.uploadProductImage(
            productId: productId,
            bytes: bytes,
            extension: 'jpg',
          ),
        );
      }
      final primaryImageUrl = urls.isEmpty ? null : urls.first;
      final product = Product(
        id: productId,
        storeId: existing?.storeId ?? '',
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _categoryController.text.trim().isEmpty
            ? null
            : _categoryController.text.trim(),
        imageUrl: primaryImageUrl,
        condition: _condition,
        costCents: Formatters.parseCurrencyToCents(_costController.text),
        priceCents: Formatters.parseCurrencyToCents(_priceController.text),
        stockQuantity: int.tryParse(_stockController.text.trim()) ?? 0,
        minStock: int.tryParse(_minStockController.text.trim()) ?? 0,
        status: _status,
        imei: _imeiController.text.trim().isEmpty
            ? null
            : _imeiController.text.trim(),
        serialNumber: _serialController.text.trim().isEmpty
            ? null
            : _serialController.text.trim(),
        brand: _brandController.text.trim().isEmpty
            ? null
            : _brandController.text.trim(),
        model: _modelController.text.trim().isEmpty
            ? null
            : _modelController.text.trim(),
        storage: _storageController.text.trim().isEmpty
            ? null
            : _storageController.text.trim(),
        ram: _ramController.text.trim().isEmpty
            ? null
            : _ramController.text.trim(),
        batteryHealth: _batteryController.text.trim().isEmpty
            ? null
            : _batteryController.text.trim(),
        dualSim: _dualSim,
        location: _locationController.text.trim().isEmpty
            ? null
            : _locationController.text.trim(),
        internalNotes: _internalNotesController.text.trim(),
        negotiation: negotiation,
        extraCostCents: _expenses.fold(
          0,
          (sum, expense) => sum + expense.amountCents,
        ),
        expenses: _expenses,
        imageUrls: urls,
      );
      await repo.saveProduct(product);
      ref.invalidate(productsProvider);
      ref.invalidate(dashboardProvider);
      if (!mounted) return;
      AppSnackbar.success(
        context,
        widget.productId == null
            ? 'Produto cadastrado.'
            : 'Produto atualizado.',
      );
      context.go('/produtos');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao salvar: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productId = widget.productId;
    final products = ref.watch(productsProvider).valueOrNull ?? [];
    final existing = productId == null
        ? null
        : products.where((e) => e.id == productId).firstOrNull;
    if (existing != null) _load(existing);
    final isEditing = productId != null;

    return PageScaffold(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Breadcrumb(
              parent: 'Produtos',
              current: isEditing ? 'Editar produto' : 'Novo produto',
              onParent: () => context.go('/produtos'),
            ),
            PageHeader(
              title: isEditing ? 'Editar produto' : 'Novo produto',
              actions: [
                OutlinedButton(
                  onPressed: () => context.go('/produtos'),
                  child: const Text('Cancelar'),
                ),
                GradientButton(
                  label: isEditing ? 'Salvar alterações' : 'Cadastrar produto',
                  icon: LucideIcons.check,
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Imagem do produto', icon: LucideIcons.image),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  if (_imageUrls.isEmpty && _pickedImages.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 34),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                          style: BorderStyle.solid,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.imagePlus,
                            size: 40,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Adicionar imagem',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Galeria, câmera ou URL — até 5 MB por foto (JPG, PNG, WebP ou GIF)',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var index = 0; index < _imageUrls.length; index++)
                          _ProductImageTile(
                            url: _imageUrls[index],
                            primary: index == 0,
                            onRemove: () => setState(
                              () =>
                                  _imageUrls = List.of(_imageUrls)
                                    ..removeAt(index),
                            ),
                          ),
                        for (
                          var index = 0;
                          index < _pickedImages.length;
                          index++
                        )
                          _ProductImageTile(
                            bytes: _pickedImages[index],
                            primary: _imageUrls.isEmpty && index == 0,
                            onRemove: () =>
                                setState(() => _pickedImages.removeAt(index)),
                          ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickImages,
                          icon: const Icon(LucideIcons.image, size: 16),
                          label: const Text('Galeria de arquivos'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GradientButton(
                          label: 'Tirar foto',
                          icon: LucideIcons.camera,
                          compact: true,
                          onPressed: () async {
                            final picker = ImagePicker();
                            final file = await picker.pickImage(
                              source: ImageSource.camera,
                              imageQuality: 82,
                            );
                            if (file == null) return;
                            final bytes = await file.readAsBytes();
                            if (!context.mounted) return;
                            if (bytes.length > 5 * 1024 * 1024) {
                              AppSnackbar.error(
                                context,
                                'A imagem deve ter no máximo 5 MB.',
                              );
                              return;
                            }
                            setState(() => _pickedImages.add(bytes));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _imageUrlController,
                    decoration: const InputDecoration(
                      labelText: 'Adicionar URL de imagem',
                      prefixIcon: Icon(LucideIcons.link, size: 18),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        final url = _imageUrlController.text.trim();
                        if (url.isEmpty) return;
                        setState(() {
                          _imageUrls = [
                            url,
                            ..._imageUrls.where((item) => item != url),
                          ];
                          _imageUrlController.clear();
                        });
                      },
                      icon: const Icon(LucideIcons.plus, size: 15),
                      label: const Text('Adicionar URL'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Informações básicas', icon: LucideIcons.info),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth > 700;
                  final fields = [
                    TextFormField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nome *',
                        hintText: 'Nome do produto',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Informe o nome do produto.'
                          : null,
                    ),
                    TextFormField(
                      controller: _categoryController,
                      decoration: const InputDecoration(
                        labelText: 'Categoria',
                        hintText: 'Ex: iPhone, Android, Acessórios',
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
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Custos e estoque', icon: LucideIcons.wallet),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _costController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Custo base (R\$) *',
                            prefixText: 'R\$ ',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty)
                              return 'Informe o custo.';
                            return null;
                          },
                        ),
                        TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Preço de venda estimado (R\$)',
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
                          controller: _stockController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Estoque *',
                            hintText: '1',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty)
                              return 'Informe o estoque.';
                            if (int.tryParse(value.trim()) == null)
                              return 'Use um número inteiro.';
                            return null;
                          },
                        ),
                        TextFormField(
                          controller: _minStockController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Estoque mínimo',
                            hintText: '0',
                          ),
                        ),
                        DropdownButtonFormField<ProductStatus>(
                          initialValue: _status,
                          decoration: const InputDecoration(
                            labelText: 'Status do produto *',
                          ),
                          items: ProductStatus.values
                              .map(
                                (status) => DropdownMenuItem(
                                  value: status,
                                  child: Text(status.label),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _status = value ?? _status),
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
                  TextFormField(
                    controller: _locationController,
                    decoration: const InputDecoration(
                      labelText: 'Local',
                      hintText: 'Ex: Vitrine A',
                      prefixIcon: Icon(LucideIcons.mapPin, size: 18),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Gastos adicionais',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _addExpense,
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Adicionar gasto'),
                      ),
                    ],
                  ),
                  if (_expenses.isEmpty)
                    Text(
                      'Adicione frete, embalagem, taxas e outros custos para calcular o custo total.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else
                    ..._expenses.asMap().entries.map(
                      (entry) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: const Icon(LucideIcons.receipt, size: 17),
                        title: Text(entry.value.description),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(Formatters.currency(entry.value.amountCents)),
                            IconButton(
                              tooltip: 'Remover gasto',
                              onPressed: () => setState(() {
                                _expenses = List.of(_expenses)
                                  ..removeAt(entry.key);
                              }),
                              icon: const Icon(LucideIcons.trash2, size: 16),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.palette.primarySoft,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(
                        color: context.palette.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.calculator,
                          size: 18,
                          color: context.palette.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Custo total: ${Formatters.currency(Formatters.parseCurrencyToCents(_costController.text) + _expenses.fold(0, (sum, e) => sum + e.amountCents))}',
                            style: TextStyle(
                              fontFamily: 'Sora',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: context.palette.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(
              label: 'Detalhes do aparelho',
              icon: LucideIcons.smartphone,
            ),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _brandController,
                          decoration: const InputDecoration(
                            labelText: 'Marca',
                            hintText: 'Apple',
                          ),
                        ),
                        TextFormField(
                          controller: _modelController,
                          decoration: const InputDecoration(
                            labelText: 'Modelo',
                            hintText: 'iPhone 15 Pro',
                          ),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _condition,
                          decoration: const InputDecoration(
                            labelText: 'Condição',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'Novo',
                              child: Text('Novo'),
                            ),
                            DropdownMenuItem(
                              value: 'Usado',
                              child: Text('Usado'),
                            ),
                            DropdownMenuItem(
                              value: 'Recondicionado',
                              child: Text('Recondicionado'),
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _condition = value ?? _condition),
                        ),
                      ];
                      return wide
                          ? Row(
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
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _imeiController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'IMEI',
                            hintText: '15 números',
                          ),
                        ),
                        TextFormField(
                          controller: _serialController,
                          decoration: const InputDecoration(
                            labelText: 'Número de série',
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
                          controller: _storageController,
                          decoration: const InputDecoration(
                            labelText: 'Armazenamento',
                            hintText: 'Ex: 256 GB',
                          ),
                        ),
                        TextFormField(
                          controller: _ramController,
                          decoration: const InputDecoration(
                            labelText: 'Memória RAM',
                            hintText: 'Ex: 8 GB',
                          ),
                        ),
                        TextFormField(
                          controller: _batteryController,
                          decoration: const InputDecoration(
                            labelText: 'Saúde da bateria',
                            hintText: 'Ex: 92%',
                          ),
                        ),
                      ];
                      return wide
                          ? Row(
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
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dual chip'),
                    value: _dualSim,
                    onChanged: (value) => setState(() => _dualSim = value),
                  ),
                  TextFormField(
                    controller: _internalNotesController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Detalhes internos',
                      hintText: 'Anotações que não aparecem na vitrine.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descriptionController,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Descrição',
                      hintText: 'Detalhes, acessórios inclusos, observações...',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(
              label: 'Aceita negociação?',
              icon: LucideIcons.repeat2,
            ),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Como você aceita receber por este produto?',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Defina se aceita somente dinheiro, troca por outro produto, troca com torna ou propostas personalizadas.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final tiles = NegotiationMode.values
                          .map(
                            (mode) => _NegotiationModeTile(
                              mode: mode,
                              selected: _negotiationMode == mode,
                              onTap: () => setState(() {
                                _negotiationMode = mode;
                                if (mode == NegotiationMode.openToOffers) {
                                  _tradeAcceptCustomProposals = true;
                                }
                              }),
                            ),
                          )
                          .toList();
                      if (wide) {
                        final width = (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: tiles
                              .map(
                                (tile) => SizedBox(width: width, child: tile),
                              )
                              .toList(),
                        );
                      }
                      return Column(
                        children: tiles
                            .map(
                              (tile) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: tile,
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                  if (_negotiationMode != NegotiationMode.cashOnly) ...[
                    const SizedBox(height: 8),
                    const Divider(),
                    const SizedBox(height: 8),
                    if (_negotiationMode == NegotiationMode.tradePlusCash ||
                        _negotiationMode == NegotiationMode.openToOffers) ...[
                      TextFormField(
                        controller: _tradeMinCashController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText:
                              _negotiationMode == NegotiationMode.tradePlusCash
                              ? 'Valor mínimo de dinheiro na negociação (R\$) *'
                              : 'Valor mínimo em dinheiro (opcional)',
                          helperText:
                              _negotiationMode == NegotiationMode.tradePlusCash
                              ? 'O comprador precisará completar com pelo menos esse valor.'
                              : 'Deixe vazio ou 0 para não exigir mínimo.',
                          prefixText: 'R\$ ',
                        ),
                        validator: (value) {
                          if (_negotiationMode !=
                              NegotiationMode.tradePlusCash) {
                            return null;
                          }
                          if (Formatters.parseCurrencyToCents(value ?? '') <=
                              0) {
                            return 'Informe um valor mínimo maior que zero.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _tradeNotesController,
                      minLines: 2,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'O que você aceita na troca?',
                        hintText:
                            'Ex: Aceito outro celular como parte do pagamento',
                        prefixIcon: Icon(LucideIcons.messageCircle, size: 18),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Aceitar produtos de categorias semelhantes',
                      ),
                      subtitle: const Text(
                        'Ex: outro celular na troca de um celular',
                      ),
                      value: _tradeAcceptSameCategory,
                      onChanged: (value) =>
                          setState(() => _tradeAcceptSameCategory = value),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Aceitar produtos de outras categorias',
                      ),
                      subtitle: const Text(
                        'Aceita itens de qualquer categoria',
                      ),
                      value: _tradeAcceptOtherCategories,
                      onChanged: (value) =>
                          setState(() => _tradeAcceptOtherCategories = value),
                    ),
                    TextFormField(
                      controller: _tradeCategoriesController,
                      decoration: const InputDecoration(
                        labelText: 'Categorias específicas aceitas (opcional)',
                        hintText: 'Ex: iPhone, Android (separadas por vírgula)',
                        prefixIcon: Icon(LucideIcons.tag, size: 18),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_negotiationMode == NegotiationMode.openToOffers)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.palette.infoSoft,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusSm,
                          ),
                          border: Border.all(
                            color: context.palette.info.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.info,
                              size: 18,
                              color: context.palette.info,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'No modo Aceito propostas, o comprador pode oferecer somente dinheiro, somente produto ou produto + dinheiro, com mensagem personalizada.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Pode receber propostas personalizadas',
                        ),
                        subtitle: const Text(
                          'O comprador pode explicar a oferta e combinar detalhes',
                        ),
                        value: _tradeAcceptCustomProposals,
                        onChanged: (value) =>
                            setState(() => _tradeAcceptCustomProposals = value),
                      ),
                  ],
                ],
              ),
            ),
            if (isEditing) ...[
              const SizedBox(height: AppTokens.space4),
              OutlinedButton.icon(
                onPressed: _publishToMarketplace,
                icon: const Icon(LucideIcons.store, size: 16),
                label: const Text('Anunciar no marketplace'),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(
                label: 'Histórico de vendas',
                icon: LucideIcons.barChart3,
              ),
              const SizedBox(height: AppTokens.space2),
              Builder(
                builder: (context) {
                  final productSales =
                      (ref.watch(salesProvider).valueOrNull ?? [])
                          .where(
                            (sale) => sale.items.any(
                              (item) => item.productId == productId,
                            ),
                          )
                          .toList();
                  final quantity = productSales.fold<int>(
                    0,
                    (sum, sale) =>
                        sum +
                        sale.items
                            .where((item) => item.productId == productId)
                            .fold(0, (s, item) => s + item.quantity),
                  );
                  final revenue = productSales.fold(
                    0,
                    (sum, sale) => sum + sale.totalCents,
                  );
                  final profit = productSales.fold(
                    0,
                    (sum, sale) => sum + sale.profitCents,
                  );
                  return AppCard(
                    child: productSales.isEmpty
                        ? Text(
                            'Nenhuma venda deste produto no período selecionado.',
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _HistoryMetric(
                                      label: 'Vendas',
                                      value: '${productSales.length}',
                                    ),
                                  ),
                                  Expanded(
                                    child: _HistoryMetric(
                                      label: 'Unidades',
                                      value: '$quantity',
                                    ),
                                  ),
                                  Expanded(
                                    child: _HistoryMetric(
                                      label: 'Receita',
                                      value: Formatters.currency(revenue),
                                    ),
                                  ),
                                  Expanded(
                                    child: _HistoryMetric(
                                      label: 'Lucro',
                                      value: Formatters.currency(profit),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () => context.go('/vendas'),
                                  child: const Text('Ver todas'),
                                ),
                              ),
                            ],
                          ),
                  );
                },
              ),
            ],
            const SizedBox(height: AppTokens.space5),
            GradientButton(
              label: isEditing ? 'Salvar alterações' : 'Cadastrar produto',
              icon: LucideIcons.check,
              loading: _saving,
              expand: true,
              onPressed: _save,
            ),
            const SizedBox(height: AppTokens.space4),
          ],
        ),
      ),
    );
  }
}

class _HistoryMetric extends StatelessWidget {
  const _HistoryMetric({required this.label, required this.value});

  final String label;
  final String value;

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
            letterSpacing: 0.7,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Outfit',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _NegotiationModeTile extends StatelessWidget {
  const _NegotiationModeTile({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final NegotiationMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final icon = switch (mode) {
      NegotiationMode.cashOnly => LucideIcons.banknote,
      NegotiationMode.tradeOnly => LucideIcons.repeat2,
      NegotiationMode.tradePlusCash => LucideIcons.coins,
      NegotiationMode.openToOffers => LucideIcons.messageCircle,
    };
    return Semantics(
      button: true,
      selected: selected,
      label: mode.label,
      child: Material(
        color: selected ? palette.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(
                color: selected
                    ? palette.primary
                    : Theme.of(context).colorScheme.outlineVariant,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: selected
                        ? palette.primary.withValues(alpha: 0.16)
                        : palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppTokens.radiusXs),
                  ),
                  child: Icon(
                    icon,
                    size: 17,
                    color: selected
                        ? palette.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.label,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: selected ? palette.primary : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode.description,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  selected ? LucideIcons.checkCircle2 : LucideIcons.circle,
                  size: 18,
                  color: selected
                      ? palette.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductImageTile extends StatelessWidget {
  const _ProductImageTile({
    this.url,
    this.bytes,
    required this.primary,
    required this.onRemove,
  });

  final String? url;
  final Uint8List? bytes;
  final bool primary;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      height: 112,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            child: bytes != null
                ? Image.memory(
                    bytes!,
                    width: 112,
                    height: 112,
                    fit: BoxFit.cover,
                  )
                : RemoteImage(url: url, width: 112, height: 112),
          ),
          if (primary)
            Positioned(
              left: 4,
              top: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: context.palette.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Principal',
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          Positioned(
            right: 2,
            top: 2,
            child: Material(
              color: Colors.black.withValues(alpha: 0.65),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(LucideIcons.x, size: 14, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({
    required this.parent,
    required this.current,
    required this.onParent,
  });

  final String parent;
  final String current;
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
                  LucideIcons.package,
                  size: 10,
                  color: context.palette.primary,
                ),
                SizedBox(width: 4),
                Text(
                  'PRODUTOS',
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
            child: Text(current, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
