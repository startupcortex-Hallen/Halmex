import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/product.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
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
  final _descriptionController = TextEditingController();
  final _imageUrlController = TextEditingController();

  ProductStatus _status = ProductStatus.available;
  String _condition = 'Usado';
  Uint8List? _pickedBytes;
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
    _descriptionController.dispose();
    _imageUrlController.dispose();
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
    _descriptionController.text = product.description;
    _imageUrlController.text = product.imageUrl ?? '';
    _status = product.status;
    _condition = product.condition;
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() => _pickedBytes = bytes);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(repositoryProvider);
      final existing = widget.productId == null
          ? null
          : await repo.getProduct(widget.productId!);
      final productId = existing?.id ?? const Uuid().v4();
      String? imageUrl = _imageUrlController.text.trim().isEmpty ? null : _imageUrlController.text.trim();
      if (_pickedBytes != null) {
        imageUrl = await repo.uploadProductImage(
          productId: productId,
          bytes: _pickedBytes!,
          extension: 'jpg',
        );
      }
      final product = Product(
        id: productId,
        storeId: existing?.storeId ?? '',
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _categoryController.text.trim().isEmpty ? null : _categoryController.text.trim(),
        imageUrl: imageUrl,
        condition: _condition,
        costCents: Formatters.parseCurrencyToCents(_costController.text),
        priceCents: Formatters.parseCurrencyToCents(_priceController.text),
        stockQuantity: int.tryParse(_stockController.text.trim()) ?? 0,
        minStock: int.tryParse(_minStockController.text.trim()) ?? 0,
        status: _status,
        imei: _imeiController.text.trim().isEmpty ? null : _imeiController.text.trim(),
        serialNumber: _serialController.text.trim().isEmpty ? null : _serialController.text.trim(),
        brand: _brandController.text.trim().isEmpty ? null : _brandController.text.trim(),
        model: _modelController.text.trim().isEmpty ? null : _modelController.text.trim(),
      );
      await repo.saveProduct(product);
      ref.invalidate(productsProvider);
      ref.invalidate(dashboardProvider);
      if (!mounted) return;
      AppSnackbar.success(context, widget.productId == null ? 'Produto cadastrado.' : 'Produto atualizado.');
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
    final existing = productId == null ? null : products.where((e) => e.id == productId).firstOrNull;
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
                  if (_pickedBytes != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      child: Image.memory(
                        _pickedBytes!,
                        height: 220,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    )
                  else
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
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 10),
                          Text('Adicionar imagem', style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 4),
                          Text(
                            'Galeria, câmera ou URL — até 5 MB (JPG, PNG, WebP ou GIF)',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickImage,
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
                            final file = await picker.pickImage(source: ImageSource.camera, imageQuality: 82);
                            if (file == null) return;
                            final bytes = await file.readAsBytes();
                            if (!mounted) return;
                            setState(() => _pickedBytes = bytes);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _imageUrlController,
                    decoration: const InputDecoration(
                      labelText: 'Ou cole uma URL de imagem (opcional)',
                      prefixIcon: Icon(LucideIcons.link, size: 18),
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
                          value == null || value.trim().isEmpty ? 'Informe o nome do produto.' : null,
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
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Custo base (R\$) *',
                            prefixText: 'R\$ ',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) return 'Informe o custo.';
                            return null;
                          },
                        ),
                        TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                            if (value == null || value.trim().isEmpty) return 'Informe o estoque.';
                            if (int.tryParse(value.trim()) == null) return 'Use um número inteiro.';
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
                          decoration: const InputDecoration(labelText: 'Status do produto *'),
                          items: ProductStatus.values
                              .map((status) => DropdownMenuItem(
                                    value: status,
                                    child: Text(status.label),
                                  ))
                              .toList(),
                          onChanged: (value) => setState(() => _status = value ?? _status),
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
            SectionLabel(label: 'Detalhes do aparelho', icon: LucideIcons.smartphone),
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
                          decoration: const InputDecoration(labelText: 'Marca', hintText: 'Apple'),
                        ),
                        TextFormField(
                          controller: _modelController,
                          decoration: const InputDecoration(labelText: 'Modelo', hintText: 'iPhone 15 Pro'),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _condition,
                          decoration: const InputDecoration(labelText: 'Condição'),
                          items: const [
                            DropdownMenuItem(value: 'Novo', child: Text('Novo')),
                            DropdownMenuItem(value: 'Usado', child: Text('Usado')),
                            DropdownMenuItem(value: 'Recondicionado', child: Text('Recondicionado')),
                          ],
                          onChanged: (value) => setState(() => _condition = value ?? _condition),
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
                          decoration: const InputDecoration(labelText: 'Número de série'),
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
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Row(
              children: [
                Icon(LucideIcons.package, size: 10, color: AppColors.primary),
                SizedBox(width: 4),
                Text(
                  'PRODUTOS',
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text('/', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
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

