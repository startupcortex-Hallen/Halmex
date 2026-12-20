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
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/status_badge.dart';
import 'negotiation_widgets.dart';

/// Permite ao destinatário de uma proposta responder com novas condições
/// (contraproposta), mantendo a mesma thread de negociação.
class CounterProposalPage extends ConsumerStatefulWidget {
  const CounterProposalPage({super.key, required this.proposalId});

  final String proposalId;

  @override
  ConsumerState<CounterProposalPage> createState() =>
      _CounterProposalPageState();
}

class _CounterProposalPageState extends ConsumerState<CounterProposalPage> {
  final _formKey = GlobalKey<FormState>();
  final _cashController = TextEditingController();
  final _offeredNameController = TextEditingController();
  final _offeredDescriptionController = TextEditingController();
  final _offeredCategoryController = TextEditingController();
  final _offeredEstimatedController = TextEditingController();
  final _messageController = TextEditingController();

  String? _initializedFor;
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

  void _initFrom(
    ProductProposal pending,
    NegotiationTarget target,
    List<Product> ownProducts, {
    required bool iAmBuyer,
  }) {
    if (_initializedFor == pending.id) return;
    _initializedFor = pending.id;
    final allowed = target.negotiation.allowedOfferTypes;
    _offerType = allowed.contains(pending.offerType)
        ? pending.offerType
        : allowed.first;

    final canUseHalmex =
        iAmBuyer &&
        pending.offeredSource == OfferedProductSource.halmex &&
        pending.offeredProductId != null &&
        ownProducts.any((product) => product.id == pending.offeredProductId);
    _offeredSource = canUseHalmex
        ? OfferedProductSource.halmex
        : OfferedProductSource.external;
    _selectedProductId = canUseHalmex ? pending.offeredProductId : null;

    _offeredNameController.text = pending.offeredProductName;
    _offeredDescriptionController.text = pending.offeredProductDescription;
    _offeredCategoryController.text = pending.offeredProductCategory ?? '';
    _offeredCondition = (pending.offeredProductCondition ?? 'Usado').trim();
    if (!const ['Novo', 'Usado', 'Recondicionado'].contains(_offeredCondition)) {
      _offeredCondition = 'Usado';
    }
    _offeredEstimatedController.text = pending.offeredProductEstimatedCents > 0
        ? Formatters.centsToInput(pending.offeredProductEstimatedCents)
        : '';
    _offeredImageUrls = List.of(pending.offeredProductImageUrls);
    _pickedImages.clear();
    _cashController.text = pending.cashCents > 0
        ? Formatters.centsToInput(pending.cashCents)
        : '';
    _messageController.clear();
  }

  void _selectOfferType(ProposalOfferType type) {
    setState(() {
      _offerType = type;
      if (!type.includesProduct) _selectedProductId = null;
    });
  }

  void _setSource(OfferedProductSource source) {
    if (_offeredSource == source) return;
    setState(() {
      _offeredSource = source;
      _selectedProductId = null;
      if (source == OfferedProductSource.external) {
        _offeredNameController.clear();
        _offeredDescriptionController.clear();
        _offeredCategoryController.clear();
        _offeredCondition = 'Usado';
        _offeredEstimatedController.clear();
        _offeredImageUrls = [];
        _pickedImages.clear();
      }
    });
  }

  void _selectOwnProduct(Product? product) {
    setState(() {
      _selectedProductId = product?.id;
      if (product == null) return;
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

  Future<void> _submit(
    ProductProposal pending,
    NegotiationTarget target, {
    required bool iAmBuyer,
  }) async {
    if (!_formKey.currentState!.validate()) return;
    final offerType = _offerType;
    if (offerType == null) return;

    if (offerType.includesProduct) {
      if (iAmBuyer &&
          _offeredSource == OfferedProductSource.halmex &&
          _selectedProductId == null) {
        AppSnackbar.error(context, 'Selecione um produto do Halmex.');
        return;
      }
      if (_offeredSource == OfferedProductSource.external &&
          _offeredNameController.text.trim().isEmpty) {
        AppSnackbar.error(context, 'Informe o produto esperado na troca.');
        return;
      }
      if (_offeredEstimatedCents <= 0) {
        AppSnackbar.error(
          context,
          'Informe o valor estimado do produto oferecido.',
        );
        return;
      }
      if (iAmBuyer &&
          _offeredSource == OfferedProductSource.external &&
          _offeredImageUrls.isEmpty &&
          _pickedImages.isEmpty) {
        AppSnackbar.error(
          context,
          'Adicione ao menos uma foto do produto oferecido.',
        );
        return;
      }
      if (!target.negotiation.allowsCategory(
        _offeredCategoryController.text.trim(),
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
      final images = offerType.includesProduct
          ? <String>[...uploaded, ..._offeredImageUrls]
          : const <String>[];
      final draft = ProductProposalDraft(
        productId: pending.productId ?? target.productId,
        offerType: offerType,
        offeredSource: offerType.includesProduct
            ? (iAmBuyer ? _offeredSource : OfferedProductSource.external)
            : null,
        offeredProductId:
            offerType.includesProduct &&
                iAmBuyer &&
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
        offeredProductImageUrls: images,
        cashCents: offerType.includesCash ? _cashCents : 0,
        message: _messageController.text.trim(),
      );
      final created = await repo.counterProductProposal(
        proposalId: pending.id,
        draft: draft,
      );
      ref.invalidate(proposalsProvider);
      ref.invalidate(notificationsProvider);
      ref.invalidate(proposalThreadProvider(widget.proposalId));
      if (!mounted) return;
      AppSnackbar.success(context, 'Contraproposta enviada.');
      context.go('/propostas/${created.id}');
    } catch (error) {
      if (mounted) {
        AppSnackbar.error(
          context,
          'Não foi possível enviar a contraproposta: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final threadAsync = ref.watch(proposalThreadProvider(widget.proposalId));
    final userId = ref.watch(authStateProvider).user?.id;
    return PageScaffold(
      child: threadAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppTokens.space10),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => AppCard(
          child: EmptyState(
            icon: LucideIcons.alertTriangle,
            title: 'Não foi possível carregar a negociação',
            message: '$error',
            actionLabel: 'Voltar',
            onAction: () => context.go('/propostas'),
          ),
        ),
        data: (thread) {
          final pending = thread?.pending;
          if (thread == null ||
              pending == null ||
              !pending.canRespond(userId)) {
            return AppCard(
              child: EmptyState(
                icon: LucideIcons.info,
                title: 'Proposta não disponível para contraproposta',
                message:
                    'Ela já foi respondida, cancelada ou aguarda a outra parte.',
                actionLabel: 'Voltar para propostas',
                onAction: () => context.go('/propostas'),
              ),
            );
          }
          final targetAsync = ref.watch(
            negotiationTargetProvider(pending.productId ?? ''),
          );
          return targetAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(
              child: EmptyState(
                icon: LucideIcons.alertTriangle,
                title: 'Anúncio indisponível',
                message: '$error',
                actionLabel: 'Voltar',
                onAction: () => context.go('/propostas/${pending.id}'),
              ),
            ),
            data: (target) {
              if (target == null) {
                return AppCard(
                  child: EmptyState(
                    icon: LucideIcons.packageSearch,
                    title: 'Anúncio indisponível',
                    message:
                        'O produto não está mais disponível para negociação (vendido, pausado ou removido).',
                    actionLabel: 'Voltar para propostas',
                    onAction: () => context.go('/propostas'),
                  ),
                );
              }
              final iAmBuyer = pending.isSentBy(userId);
              final products =
                  ref.watch(productsProvider).valueOrNull ?? const <Product>[];
              final ownProducts = iAmBuyer
                  ? products
                        .where(
                          (product) =>
                              product.id != target.productId &&
                              product.status == ProductStatus.available &&
                              product.stockQuantity > 0,
                        )
                        .toList()
                  : const <Product>[];
              _initFrom(pending, target, ownProducts, iAmBuyer: iAmBuyer);
              return _buildForm(
                context,
                pending: pending,
                target: target,
                ownProducts: ownProducts,
                iAmBuyer: iAmBuyer,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context, {
    required ProductProposal pending,
    required NegotiationTarget target,
    required List<Product> ownProducts,
    required bool iAmBuyer,
  }) {
    final offerType = _offerType!;
    final allowed = target.negotiation.allowedOfferTypes;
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
              onPressed: () => context.go('/propostas/${pending.id}'),
              icon: const Icon(LucideIcons.arrowLeft, size: 16),
              label: const Text('Voltar para a negociação'),
            ),
          ),
          const SizedBox(height: AppTokens.space2),
          PageHeader(
            title: 'Fazer contraproposta',
            subtitle: iAmBuyer
                ? 'Responda ao vendedor com novas condições'
                : 'Responda ao comprador com novas condições',
          ),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      child: SizedBox(
                        width: 60,
                        height: 60,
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
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontFamily: 'Outfit',
                                  color: context.palette.primary,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(
                      label: proposalRoundLabel(pending),
                      tone: BadgeTone.info,
                      icon: LucideIcons.repeat2,
                      compact: true,
                    ),
                    ProposalStatusBadge(status: pending.status, compact: true),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Oferta atual: ${proposalOfferSummary(pending)}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (pending.message.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '“${pending.message.trim()}”',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          const SectionLabel(label: 'Nova oferta', icon: LucideIcons.repeat2),
          const SizedBox(height: AppTokens.space2),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tipo de contraproposta',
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
                  StatusBadge(
                    label: offerType.label,
                    tone: BadgeTone.info,
                    icon: LucideIcons.repeat2,
                  ),
                if (offerType.includesProduct) ...[
                  const SizedBox(height: 16),
                  if (iAmBuyer) ...[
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
                                _setSource(OfferedProductSource.halmex),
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
                                _setSource(OfferedProductSource.external),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_offeredSource == OfferedProductSource.halmex) ...[
                      if (ownProducts.isEmpty)
                        Text(
                          'Você ainda não tem produtos cadastrados. Escolha "Produto externo".',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      DropdownButtonFormField<String>(
                        key: ValueKey(
                          'counter-halmex-${_selectedProductId ?? 'none'}-${ownProducts.length}',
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
                        const SizedBox(height: 8),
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
                    ],
                  ] else ...[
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
                              'Descreva o produto que você espera receber na troca. O comprador precisará entregá-lo.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _offeredNameController,
                      decoration: const InputDecoration(
                        labelText: 'Produto esperado do comprador *',
                        hintText: 'Ex: iPhone 12 64Gb',
                      ),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty)
                          ? 'Informe o produto esperado.'
                          : null,
                    ),
                  ],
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
                        key: ValueKey('counter-condition-$_offeredCondition'),
                        initialValue: const [
                          'Novo',
                          'Usado',
                          'Recondicionado',
                        ].contains(_offeredCondition)
                            ? _offeredCondition
                            : 'Usado',
                        decoration: const InputDecoration(labelText: 'Condição'),
                        items: const [
                          DropdownMenuItem(value: 'Novo', child: Text('Novo')),
                          DropdownMenuItem(value: 'Usado', child: Text('Usado')),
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
                      Text(
                        '${_offeredImageUrls.length + _pickedImages.length}/8',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    iAmBuyer
                        ? 'Adicione ao menos uma foto real do produto oferecido (quando externo).'
                        : 'Fotos são opcionais na contraproposta do vendedor.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  if (_offeredImageUrls.isNotEmpty || _pickedImages.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final url in _offeredImageUrls)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm,
                            ),
                            child: SizedBox(
                              width: 78,
                              height: 78,
                              child: RemoteImage(url: url, width: 78, height: 78),
                            ),
                          ),
                        for (var index = 0; index < _pickedImages.length; index++)
                          _PickedThumb(
                            bytes: _pickedImages[index],
                            onRemove: () =>
                                setState(() => _pickedImages.removeAt(index)),
                          ),
                      ],
                    ),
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
                    hintText: 'Explique a condição da sua contraproposta...',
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
          GradientButton(
            label: 'Enviar contraproposta',
            icon: LucideIcons.send,
            expand: true,
            loading: _saving,
            onPressed: () => _submit(pending, target, iAmBuyer: iAmBuyer),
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

class _PickedThumb extends StatelessWidget {
  const _PickedThumb({required this.bytes, required this.onRemove});

  final Uint8List bytes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      height: 78,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            child: Image.memory(bytes, width: 78, height: 78, fit: BoxFit.cover),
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
