import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/negotiation_target.dart';
import '../../../core/models/product.dart';
import '../../../core/models/product_negotiation.dart';
import '../../../core/models/product_proposal.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/negotiation_badge.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/status_badge.dart';
import 'negotiation_widgets.dart';

class ProposalFormPage extends ConsumerStatefulWidget {
  const ProposalFormPage({super.key, required this.productId});

  final String productId;

  @override
  ConsumerState<ProposalFormPage> createState() => _ProposalFormPageState();
}

class _ProposalFormPageState extends ConsumerState<ProposalFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _cashController = TextEditingController();
  final _offeredNameController = TextEditingController();
  final _offeredDescriptionController = TextEditingController();
  final _offeredCategoryController = TextEditingController();
  final _offeredEstimatedController = TextEditingController();
  final _messageController = TextEditingController();

  ProposalOfferType? _offerType;
  OfferedProductSource _offeredSource = OfferedProductSource.external;
  String? _selectedProductId;
  String _offeredCondition = 'Usado';
  List<String> _offeredImageUrls = [];
  final List<Uint8List> _pickedImages = [];
  bool _saving = false;

  @override
  void dispose() {
    _cashController.dispose();
    _offeredNameController.dispose();
    _offeredDescriptionController.dispose();
    _offeredCategoryController.dispose();
    _offeredEstimatedController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  int get _offeredEstimatedCents => _offerType?.includesProduct == true
      ? Formatters.parseCurrencyToCents(_offeredEstimatedController.text)
      : 0;

  int get _cashCents => _offerType?.includesCash == true
      ? Formatters.parseCurrencyToCents(_cashController.text)
      : 0;

  void _selectOfferType(ProposalOfferType type) {
    setState(() {
      _offerType = type;
      if (!type.includesProduct) {
        _selectedProductId = null;
      }
    });
  }

  void _selectOwnProduct(Product? product) {
    setState(() {
      _selectedProductId = product?.id;
      if (product == null) {
        _offeredNameController.clear();
        _offeredDescriptionController.clear();
        _offeredCategoryController.clear();
        _offeredCondition = 'Usado';
        _offeredEstimatedController.clear();
        _offeredImageUrls = [];
        _pickedImages.clear();
        return;
      }
      _offeredNameController.text = product.name;
      _offeredDescriptionController.text = product.description;
      _offeredCategoryController.text = product.category ?? '';
      _offeredCondition = product.condition;
      _offeredEstimatedController.text = Formatters.centsToInput(
        product.priceCents,
      );
      _offeredImageUrls = {
        ...product.imageUrls.where((url) => url.trim().isNotEmpty),
        if (product.imageUrl?.trim().isNotEmpty ?? false)
          product.imageUrl!.trim(),
      }.toList();
      _pickedImages.clear();
    });
  }

  void _setOfferedSource(OfferedProductSource source) {
    if (_offeredSource == source) return;
    setState(() {
      _offeredSource = source;
      _selectedProductId = null;
      _offeredNameController.clear();
      _offeredDescriptionController.clear();
      _offeredCategoryController.clear();
      _offeredCondition = 'Usado';
      _offeredEstimatedController.clear();
      _offeredImageUrls = [];
      _pickedImages.clear();
    });
  }

  Future<void> _pickImages() async {
    final picker = ImagePicker();
    final files = await picker.pickMultiImage(imageQuality: 82);
    if (files.isEmpty) return;
    final selected = <Uint8List>[];
    for (final file in files) {
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        if (mounted) {
          AppSnackbar.error(context, 'Cada imagem deve ter no máximo 5 MB.');
        }
        continue;
      }
      selected.add(bytes);
    }
    if (!mounted || selected.isEmpty) return;
    final available = 8 - (_offeredImageUrls.length + _pickedImages.length);
    if (available <= 0) {
      AppSnackbar.error(context, 'Máximo de 8 fotos por proposta.');
      return;
    }
    setState(() => _pickedImages.addAll(selected.take(available)));
  }

  Future<void> _takePhoto() async {
    final available = 8 - (_offeredImageUrls.length + _pickedImages.length);
    if (available <= 0) {
      AppSnackbar.error(context, 'Máximo de 8 fotos por proposta.');
      return;
    }
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 82,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      AppSnackbar.error(context, 'A imagem deve ter no máximo 5 MB.');
      return;
    }
    setState(() => _pickedImages.add(bytes));
  }

  Future<void> _submit(NegotiationTarget target) async {
    if (!_formKey.currentState!.validate()) return;
    final offerType = _offerType;
    if (offerType == null) return;

    if (offerType.includesProduct) {
      if (_offeredSource == OfferedProductSource.halmex &&
          _selectedProductId == null) {
        AppSnackbar.error(context, 'Selecione um produto do Halmex.');
        return;
      }
      final estimated = _offeredEstimatedCents;
      if (estimated <= 0) {
        AppSnackbar.error(
          context,
          'Informe o valor estimado do produto oferecido.',
        );
        return;
      }
      if (_offeredSource == OfferedProductSource.external &&
          _offeredImageUrls.isEmpty &&
          _pickedImages.isEmpty) {
        AppSnackbar.error(
          context,
          'Adicione ao menos uma foto do produto oferecido.',
        );
        return;
      }
      final category = _offeredCategoryController.text.trim();
      if (!target.negotiation.allowsCategory(
        category,
        targetCategory: target.category,
      )) {
        AppSnackbar.error(
          context,
          'O vendedor não aceita produtos dessa categoria.',
        );
        return;
      }
    }

    if (offerType.includesCash) {
      final cash = _cashCents;
      if (cash <= 0) {
        AppSnackbar.error(context, 'Informe o valor em dinheiro.');
        return;
      }
      if (target.negotiation.minCashCents > 0 &&
          cash < target.negotiation.minCashCents) {
        AppSnackbar.error(
          context,
          'O valor mínimo em dinheiro é ${Formatters.currency(target.negotiation.minCashCents)}.',
        );
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(repositoryProvider);
      final uploaded = <String>[];
      for (final bytes in _pickedImages) {
        uploaded.add(
          await repo.uploadProposalImage(bytes: bytes, extension: 'jpg'),
        );
      }
      final images = <String>[...uploaded, ..._offeredImageUrls];
      final draft = ProductProposalDraft(
        productId: target.productId,
        offerType: offerType,
        offeredSource: offerType.includesProduct
            ? (_offeredSource == OfferedProductSource.halmex
                  ? OfferedProductSource.halmex
                  : OfferedProductSource.external)
            : null,
        offeredProductId:
            offerType.includesProduct &&
                _offeredSource == OfferedProductSource.halmex
            ? _selectedProductId
            : null,
        offeredProductName: offerType.includesProduct
            ? _offeredNameController.text.trim()
            : '',
        offeredProductDescription: offerType.includesProduct
            ? _offeredDescriptionController.text.trim()
            : '',
        offeredProductCategory:
            offerType.includesProduct &&
                _offeredCategoryController.text.trim().isNotEmpty
            ? _offeredCategoryController.text.trim()
            : null,
        offeredProductCondition: offerType.includesProduct
            ? _offeredCondition
            : 'Usado',
        offeredProductEstimatedCents: offerType.includesProduct
            ? _offeredEstimatedCents
            : 0,
        offeredProductImageUrls: offerType.includesProduct ? images : const [],
        cashCents: offerType.includesCash ? _cashCents : 0,
        message: _messageController.text.trim(),
      );
      await repo.submitProductProposal(draft);
      ref.invalidate(proposalsProvider);
      ref.invalidate(notificationsProvider);
      if (!mounted) return;
      AppSnackbar.success(context, 'Proposta enviada ao vendedor.');
      context.go('/propostas');
    } catch (error) {
      if (mounted) {
        AppSnackbar.error(
          context,
          'Não foi possível enviar a proposta: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final targetAsync = ref.watch(negotiationTargetProvider(widget.productId));
    return PageScaffold(
      child: targetAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppTokens.space10),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => AppCard(
          child: EmptyState(
            icon: LucideIcons.alertTriangle,
            title: 'Não foi possível carregar o produto',
            message: '$error',
            actionLabel: 'Voltar ao marketplace',
            onAction: () => context.go('/repasses'),
          ),
        ),
        data: (target) {
          if (target == null) {
            return AppCard(
              child: EmptyState(
                icon: LucideIcons.packageSearch,
                title: 'Produto indisponível',
                message:
                    'Este anúncio não está mais disponível para propostas.',
                actionLabel: 'Voltar ao marketplace',
                onAction: () => context.go('/repasses'),
              ),
            );
          }
          if (target.isMine) {
            return AppCard(
              child: EmptyState(
                icon: LucideIcons.info,
                title: 'Este anúncio é seu',
                message:
                    'Não é possível enviar proposta para o próprio produto. Acompanhe as propostas recebidas na área de Propostas.',
                actionLabel: 'Ver propostas',
                onAction: () => context.go('/propostas'),
              ),
            );
          }
          _offerType ??= target.negotiation.allowedOfferTypes.first;
          return _buildForm(context, target);
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context, NegotiationTarget target) {
    final offerType = _offerType!;
    final allowed = target.negotiation.allowedOfferTypes;
    final products = ref.watch(productsProvider).valueOrNull ?? [];
    final ownProducts = products
        .where(
          (product) =>
              product.id != target.productId &&
              product.status == ProductStatus.available &&
              product.stockQuantity > 0,
        )
        .toList();
    final selectedProduct = ownProducts
        .where((product) => product.id == _selectedProductId)
        .firstOrNull;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/repasses/${target.productId}'),
              icon: const Icon(LucideIcons.arrowLeft, size: 16),
              label: const Text('Voltar aos detalhes'),
            ),
          ),
          const SizedBox(height: AppTokens.space2),
          const PageHeader(
            title: 'Enviar proposta',
            subtitle: 'Negocie com o vendedor pelo Halmex',
          ),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  child: SizedBox(
                    width: 68,
                    height: 68,
                    child: RemoteImage(url: target.primaryImageUrl),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        target.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.currency(target.priceCents),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontFamily: 'Outfit',
                          color: context.palette.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          StatusBadge(
                            label: target.condition,
                            tone: BadgeTone.neutral,
                            compact: true,
                          ),
                          NegotiationModeBadge(
                            mode: target.negotiation.mode,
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
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Sua oferta', icon: LucideIcons.repeat2),
          const SizedBox(height: AppTokens.space2),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tipo de proposta',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                if (allowed.length > 1)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: allowed
                        .map(
                          (type) => FilterPill(
                            label: type.label,
                            selected: offerType == type,
                            onTap: () => _selectOfferType(type),
                          ),
                        )
                        .toList(),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusBadge(
                        label: offerType.label,
                        tone: BadgeTone.info,
                        icon: LucideIcons.repeat2,
                      ),
                    ],
                  ),
                if (offerType.includesProduct) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Produto oferecido',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _SourceButton(
                          label: 'Produto do Halmex',
                          icon: LucideIcons.package,
                          selected:
                              _offeredSource == OfferedProductSource.halmex,
                          onTap: () =>
                              _setOfferedSource(OfferedProductSource.halmex),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SourceButton(
                          label: 'Produto externo',
                          icon: LucideIcons.link,
                          selected:
                              _offeredSource == OfferedProductSource.external,
                          onTap: () =>
                              _setOfferedSource(OfferedProductSource.external),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_offeredSource == OfferedProductSource.halmex) ...[
                    if (ownProducts.isEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.palette.warningSoft,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusSm,
                          ),
                          border: Border.all(
                            color: context.palette.warning.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),
                        child: Text(
                          'Você ainda não tem produtos cadastrados. Cadastre um produto no seu estoque ou escolha "Produto externo".',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'halmex-product-${_selectedProductId ?? 'none'}-${ownProducts.length}',
                      ),
                      initialValue: _selectedProductId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Selecione seu produto *',
                        prefixIcon: Icon(LucideIcons.package, size: 18),
                      ),
                      items: ownProducts
                          .map(
                            (product) => DropdownMenuItem(
                              value: product.id,
                              child: Text(
                                '${product.name} · ${Formatters.currency(product.priceCents)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        final product = ownProducts
                            .where((item) => item.id == value)
                            .firstOrNull;
                        _selectOwnProduct(product);
                      },
                      validator: (value) =>
                          _offeredSource == OfferedProductSource.halmex &&
                              (value == null || value.isEmpty)
                          ? 'Selecione um produto do Halmex.'
                          : null,
                    ),
                    if (selectedProduct != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Fotos do produto selecionado',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ] else ...[
                    TextFormField(
                      controller: _offeredNameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome do produto *',
                        hintText: 'Ex: iPhone 11 64Gb',
                      ),
                      validator: (value) =>
                          _offeredSource == OfferedProductSource.external &&
                              (value == null || value.trim().isEmpty)
                          ? 'Informe o produto oferecido.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 600;
                        final categoryField = TextFormField(
                          controller: _offeredCategoryController,
                          decoration: const InputDecoration(
                            labelText: 'Categoria',
                            hintText: 'Ex: iPhone, Android',
                          ),
                        );
                        final conditionField = DropdownButtonFormField<String>(
                          key: ValueKey('offered-condition-$_offeredCondition'),
                          initialValue: _offeredCondition,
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
                          onChanged: (value) => setState(
                            () => _offeredCondition = value ?? 'Usado',
                          ),
                        );
                        if (wide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: categoryField),
                              const SizedBox(width: 12),
                              Expanded(child: conditionField),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            categoryField,
                            const SizedBox(height: 12),
                            conditionField,
                          ],
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _offeredEstimatedController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Valor estimado do produto (R\$) *',
                      prefixText: 'R\$ ',
                    ),
                    validator: (value) {
                      if (!offerType.includesProduct) return null;
                      if (Formatters.parseCurrencyToCents(value ?? '') <= 0) {
                        return 'Informe o valor estimado do produto.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _offeredDescriptionController,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Descrição / estado do produto',
                      hintText: 'Detalhes, acessórios, bateria...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Fotos do produto oferecido',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      if (_offeredSource == OfferedProductSource.external)
                        Text(
                          '${_offeredImageUrls.length + _pickedImages.length}/8',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _offeredSource == OfferedProductSource.external
                        ? 'Adicione ao menos uma foto real do produto.'
                        : 'Você pode adicionar fotos extras além das fotos do produto.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  if (_offeredImageUrls.isNotEmpty || _pickedImages.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final url in _offeredImageUrls)
                          _ImageThumb(url: url),
                        for (
                          var index = 0;
                          index < _pickedImages.length;
                          index++
                        )
                          _ImageThumb(
                            bytes: _pickedImages[index],
                            onRemove: () =>
                                setState(() => _pickedImages.removeAt(index)),
                          ),
                      ],
                    ),
                  if (_offeredImageUrls.isNotEmpty || _pickedImages.isNotEmpty)
                    const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickImages,
                          icon: const Icon(LucideIcons.image, size: 16),
                          label: const Text('Galeria'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _takePhoto,
                          icon: const Icon(LucideIcons.camera, size: 16),
                          label: const Text('Tirar foto'),
                        ),
                      ),
                    ],
                  ),
                ],
                if (offerType.includesCash) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _cashController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Valor em dinheiro (R\$) *',
                      prefixText: 'R\$ ',
                      helperText: target.negotiation.minCashCents > 0
                          ? 'Valor mínimo aceito pelo vendedor: ${Formatters.currency(target.negotiation.minCashCents)}'
                          : offerType == ProposalOfferType.cash
                          ? 'Valor anunciado: ${Formatters.currency(target.priceCents)}'
                          : null,
                    ),
                    validator: (value) {
                      if (!offerType.includesCash) return null;
                      final cents = Formatters.parseCurrencyToCents(
                        value ?? '',
                      );
                      if (cents <= 0) return 'Informe o valor em dinheiro.';
                      if (target.negotiation.minCashCents > 0 &&
                          cents < target.negotiation.minCashCents) {
                        return 'Mínimo: ${Formatters.currency(target.negotiation.minCashCents)}';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _messageController,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Mensagem (opcional)',
                    hintText:
                        'Conte detalhes da proposta, estado do produto, prazo de entrega...',
                  ),
                ),
                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 12),
                OfferValuesSummary(
                  targetPriceCents: target.priceCents,
                  offeredProductCents: _offeredEstimatedCents,
                  cashCents: _cashCents,
                  showProduct: offerType.includesProduct,
                  showCash: offerType.includesCash,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.palette.infoSoft,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(
                color: context.palette.info.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.info, size: 18, color: context.palette.info),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'O HALMEX apenas intermedeia o envio da proposta. A negociação, conferência do produto e entrega são combinadas diretamente entre as partes.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          GradientButton(
            label: 'Enviar proposta',
            icon: LucideIcons.send,
            expand: true,
            loading: _saving,
            onPressed: () => _submit(target),
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

class _SourceButton extends StatelessWidget {
  const _SourceButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.primarySoft : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(
              color: selected
                  ? palette.primary
                  : Theme.of(context).colorScheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? palette.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? palette.primary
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

class _ImageThumb extends StatelessWidget {
  const _ImageThumb({this.url, this.bytes, this.onRemove});

  final String? url;
  final Uint8List? bytes;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      height: 78,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            child: bytes != null
                ? Image.memory(bytes!, width: 78, height: 78, fit: BoxFit.cover)
                : RemoteImage(url: url, width: 78, height: 78),
          ),
          if (onRemove != null)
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
                    padding: EdgeInsets.all(3),
                    child: Icon(LucideIcons.x, size: 13, color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
