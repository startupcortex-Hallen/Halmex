import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/data/brazilian_states.dart';
import '../../../core/models/store.dart';
import '../../../core/models/store_photo.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/image_url.dart';
import '../../../core/utils/public_links.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/product_image.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/section_label.dart';

class MyStorePage extends ConsumerStatefulWidget {
  const MyStorePage({super.key});

  @override
  ConsumerState<MyStorePage> createState() => _MyStorePageState();
}

class _MyStorePageState extends ConsumerState<MyStorePage> {
  final _nameController = TextEditingController();
  final _slugController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _storeTitleController = TextEditingController();
  final _bioController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _cityController = TextEditingController();
  final _zipController = TextEditingController();
  final _streetController = TextEditingController();
  final _numberController = TextEditingController();
  final _complementController = TextEditingController();
  final _neighborhoodController = TextEditingController();
  final _logoController = TextEditingController();
  final _coverController = TextEditingController();
  final _bankController = TextEditingController();
  final _pixKeyController = TextEditingController();
  final _pixNameController = TextEditingController();
  final _pixCityController = TextEditingController();
  final _emitterNameController = TextEditingController();
  final _emitterDocumentController = TextEditingController();

  String _state = 'RJ';
  String _theme = 'dark';
  String _ctaPreset = 'briquepro';
  bool _isPublic = false;
  bool _syncProducts = true;
  bool _saving = false;
  bool _galleryLoading = false;
  bool _loaded = false;
  Uint8List? _logoBytes;
  Uint8List? _coverBytes;

  Future<void> _pickAsset({required bool cover}) async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      if (cover) {
        _coverBytes = bytes;
      } else {
        _logoBytes = bytes;
      }
    });
  }

  Future<void> _addGalleryPhotos(String storeId, int currentCount) async {
    final remaining = 12 - currentCount;
    if (remaining <= 0) {
      AppSnackbar.error(context, 'A galeria permite no máximo 12 fotos.');
      return;
    }
    final files = await ImagePicker().pickMultiImage(imageQuality: 82);
    if (files.isEmpty) return;
    setState(() => _galleryLoading = true);
    try {
      final repo = ref.read(repositoryProvider);
      var added = 0;
      for (final file in files) {
        if (added >= remaining) break;
        final bytes = await file.readAsBytes();
        if (bytes.length > 5 * 1024 * 1024) {
          if (mounted)
            AppSnackbar.error(context, 'Cada foto deve ter no máximo 5 MB.');
          continue;
        }
        final url = await repo.uploadStoreAsset(
          storeId: storeId,
          bytes: bytes,
          filename:
              'gallery-${DateTime.now().millisecondsSinceEpoch}-$added.jpg',
        );
        await repo.addStorePhoto(storeId, url: url);
        added++;
      }
      ref.invalidate(storePhotosProvider(storeId));
      if (mounted && added > 0)
        AppSnackbar.success(context, '$added foto(s) adicionada(s).');
    } catch (error) {
      if (mounted)
        AppSnackbar.error(context, 'Erro ao adicionar fotos: $error');
    } finally {
      if (mounted) setState(() => _galleryLoading = false);
    }
  }

  Future<void> _removeGalleryPhoto(String storeId, StorePhoto photo) async {
    try {
      await ref.read(repositoryProvider).deleteStorePhoto(photo.id);
      ref.invalidate(storePhotosProvider(storeId));
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao remover foto: $error');
    }
  }

  String? _publicLink(Store store) {
    final slug = _slugController.text.trim().isEmpty
        ? store.slug.trim()
        : _slugController.text.trim();
    if (slug.isEmpty) return null;
    return publicStoreUrl(slug);
  }

  Future<void> _copyPublicLink(Store store) async {
    final link = _publicLink(store);
    if (link == null) {
      AppSnackbar.error(
        context,
        'Configure PUBLIC_APP_URL no build para gerar o link público.',
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) AppSnackbar.success(context, 'Link da vitrine copiado.');
  }

  Future<void> _sharePublicLink(Store store) async {
    final link = _publicLink(store);
    if (link == null) {
      AppSnackbar.error(
        context,
        'Configure PUBLIC_APP_URL no build para gerar o link público.',
      );
      return;
    }
    final name = _storeTitleController.text.trim().isEmpty
        ? store.name
        : _storeTitleController.text.trim();
    await SharePlus.instance.share(
      ShareParams(text: 'Confira $name: $link', subject: 'Vitrine $name'),
    );
  }

  Future<void> _openPublicLink(Store store) async {
    final link = _publicLink(store);
    if (link == null) {
      AppSnackbar.error(
        context,
        'Configure PUBLIC_APP_URL no build para gerar o link público.',
      );
      return;
    }
    final opened = await launchUrl(
      Uri.parse(link),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      AppSnackbar.error(context, 'Não foi possível abrir o link da vitrine.');
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _slugController.dispose();
    _descriptionController.dispose();
    _storeTitleController.dispose();
    _bioController.dispose();
    _whatsappController.dispose();
    _cityController.dispose();
    _zipController.dispose();
    _streetController.dispose();
    _numberController.dispose();
    _complementController.dispose();
    _neighborhoodController.dispose();
    _logoController.dispose();
    _coverController.dispose();
    _bankController.dispose();
    _pixKeyController.dispose();
    _pixNameController.dispose();
    _pixCityController.dispose();
    _emitterNameController.dispose();
    _emitterDocumentController.dispose();
    super.dispose();
  }

  void _load(Store store) {
    if (_loaded) return;
    _loaded = true;
    _nameController.text = store.name;
    _slugController.text = store.slug;
    _descriptionController.text = store.description;
    _storeTitleController.text = store.storeTitle;
    _bioController.text = store.bio;
    _whatsappController.text = store.whatsapp ?? '';
    _cityController.text = store.city ?? '';
    _zipController.text = store.zipCode ?? '';
    _streetController.text = store.street ?? '';
    _numberController.text = store.addressNumber ?? '';
    _complementController.text = store.addressComplement ?? '';
    _neighborhoodController.text = store.neighborhood ?? '';
    _logoController.text = store.logoUrl ?? '';
    _coverController.text = store.coverUrl ?? '';
    _bankController.text = store.bankName ?? '';
    _pixKeyController.text = store.pixKey ?? '';
    _pixNameController.text = store.pixReceiverName ?? '';
    _pixCityController.text = store.pixReceiverCity ?? '';
    _emitterNameController.text = store.documentEmitterName ?? '';
    _emitterDocumentController.text = store.documentEmitterDocument ?? '';
    _state = store.state ?? 'RJ';
    _theme = store.storefrontTheme;
    _ctaPreset = store.ctaColorPreset;
    _isPublic = store.isPublic;
    _syncProducts = store.syncProducts;
  }

  Future<void> _save(Store current) async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(repositoryProvider);
      if (_logoBytes != null) {
        final url = await repo.uploadStoreAsset(
          storeId: current.id,
          bytes: _logoBytes!,
          filename: 'logo-${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        _logoController.text = url;
      }
      if (_coverBytes != null) {
        final url = await repo.uploadStoreAsset(
          storeId: current.id,
          bytes: _coverBytes!,
          filename: 'cover-${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        _coverController.text = url;
      }
      final updated = current.copyWith(
        name: _nameController.text.trim(),
        slug: _slugController.text.trim(),
        description: _descriptionController.text.trim(),
        storeTitle: _storeTitleController.text.trim(),
        bio: _bioController.text.trim(),
        whatsapp: _whatsappController.text.trim(),
        city: _cityController.text.trim(),
        state: _state,
        zipCode: _zipController.text.trim(),
        street: _streetController.text.trim(),
        addressNumber: _numberController.text.trim(),
        addressComplement: _complementController.text.trim(),
        neighborhood: _neighborhoodController.text.trim(),
        storefrontTheme: _theme,
        ctaColorPreset: _ctaPreset,
        syncProducts: _syncProducts,
        logoUrl: _logoController.text.trim(),
        coverUrl: _coverController.text.trim(),
        bankName: _bankController.text.trim(),
        pixKey: _pixKeyController.text.trim(),
        pixReceiverName: _pixNameController.text.trim(),
        pixReceiverCity: _pixCityController.text.trim(),
        documentEmitterName: _emitterNameController.text.trim(),
        documentEmitterDocument: _emitterDocumentController.text.trim(),
        isPublic: _isPublic,
      );
      await ref.read(repositoryProvider).updateStore(updated);
      ref.invalidate(storeProvider);
      if (mounted) AppSnackbar.success(context, 'Loja atualizada.');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao salvar loja: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storeAsync = ref.watch(storeProvider);
    return storeAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Erro ao carregar loja: $error')),
      data: (store) {
        _load(store);
        final products = ref.watch(productsProvider).valueOrNull ?? [];
        final photosAsync = ref.watch(storePhotosProvider(store.id));
        return PageScaffold(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PageHeader(
                title: 'Minha loja',
                actions: [
                  GradientButton(
                    label: 'Salvar loja',
                    icon: LucideIcons.check,
                    loading: _saving,
                    onPressed: () => _save(store),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space4),
              AppCard(
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.store,
                      size: 18,
                      color: context.palette.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _isPublic
                            ? 'Sua loja está pública. Compartilhe o link com seus clientes.'
                            : 'Ao salvar, sua loja fica pública. Preencha o identificador e o WhatsApp abaixo.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Switch(
                      value: _isPublic,
                      onChanged: (value) => setState(() => _isPublic = value),
                    ),
                  ],
                ),
              ),
              if (_isPublic) ...[
                const SizedBox(height: AppTokens.space3),
                Builder(
                  builder: (context) {
                    final link = _publicLink(store);
                    return AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.link,
                                size: 18,
                                color: context.palette.primary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Link público da vitrine',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            link ??
                                'Configure PUBLIC_APP_URL no build para gerar o link.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: link == null
                                      ? context.palette.warning
                                      : Theme.of(context).colorScheme.onSurface,
                                ),
                          ),
                          if (link != null) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _copyPublicLink(store),
                                  icon: const Icon(LucideIcons.copy, size: 16),
                                  label: const Text('Copiar link'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _sharePublicLink(store),
                                  icon: const Icon(
                                    LucideIcons.share2,
                                    size: 16,
                                  ),
                                  label: const Text('Compartilhar'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _openPublicLink(store),
                                  icon: const Icon(
                                    LucideIcons.externalLink,
                                    size: 16,
                                  ),
                                  label: const Text('Abrir vitrine'),
                                ),
                              ],
                            ),
                          ],
                          if (AppConfig.publicAppUrl.isEmpty && link == null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'No APK, defina PUBLIC_APP_URL no .env para compartilhar a vitrine.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Identidade visual', icon: LucideIcons.image),
              const SizedBox(height: AppTokens.space2),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth > 1000;
                  final form = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Logo da loja',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Formato quadrado recomendado. JPG, PNG, WebP ou GIF — até 5 MB.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: ClipOval(
                                child: Container(
                                  width: 88,
                                  height: 88,
                                  color: context.palette.primarySoft,
                                  child: RemoteImage(
                                    url: _logoController.text,
                                    placeholder: Icon(
                                      LucideIcons.store,
                                      size: 32,
                                      color: context.palette.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _logoController,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'URL do logo',
                                prefixIcon: Icon(LucideIcons.link, size: 18),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => _pickAsset(cover: false),
                                icon: const Icon(LucideIcons.image, size: 16),
                                label: Text(
                                  _logoBytes == null
                                      ? 'Enviar logo'
                                      : 'Logo selecionado',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.space3),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Imagem de capa',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Aparece no topo da vitrine como fundo, com overlay escuro para facilitar a leitura.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppTokens.radiusSm,
                              ),
                              child: AspectRatio(
                                aspectRatio: 2.2,
                                child: Container(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                                  child: RemoteImage(
                                    url: _coverController.text,
                                    placeholder: const Icon(
                                      LucideIcons.image,
                                      size: 34,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _coverController,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'URL da capa',
                                prefixIcon: Icon(LucideIcons.link, size: 18),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => _pickAsset(cover: true),
                                icon: const Icon(LucideIcons.image, size: 16),
                                label: Text(
                                  _coverBytes == null
                                      ? 'Enviar capa'
                                      : 'Capa selecionada',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                  final preview = _StorePreview(
                    store: store,
                    products: products,
                  );
                  if (!wide) {
                    return Column(
                      children: [
                        form,
                        const SizedBox(height: AppTokens.space4),
                        preview,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: form),
                      const SizedBox(width: AppTokens.space4),
                      Expanded(flex: 4, child: preview),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Dados da loja', icon: LucideIcons.store),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        final fields = [
                          TextFormField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Nome da loja *',
                            ),
                          ),
                          TextFormField(
                            controller: _slugController,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Identificador público *',
                              hintText: 'minha-loja',
                              prefixText: '/loja/',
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
                    TextFormField(
                      controller: _descriptionController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Descrição da loja',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _storeTitleController,
                      decoration: const InputDecoration(
                        labelText: 'Título da loja',
                        hintText: 'Aparece como destaque na vitrine',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _bioController,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 300,
                      decoration: const InputDecoration(
                        labelText: 'Bio da loja',
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        final fields = [
                          TextFormField(
                            controller: _whatsappController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'WhatsApp',
                              hintText: '5511999999999',
                            ),
                          ),
                          TextFormField(
                            controller: _cityController,
                            decoration: const InputDecoration(
                              labelText: 'Cidade',
                            ),
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: _state,
                            decoration: const InputDecoration(
                              labelText: 'Estado',
                            ),
                            items: BrazilianStates.all
                                .map(
                                  (state) => DropdownMenuItem(
                                    value: state,
                                    child: Text(state),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setState(() => _state = value ?? _state),
                          ),
                        ];
                        return wide
                            ? Row(
                                children: [
                                  Expanded(flex: 2, child: fields[0]),
                                  const SizedBox(width: 12),
                                  Expanded(flex: 2, child: fields[1]),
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
              SectionLabel(label: 'Galeria de fotos', icon: LucideIcons.image),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Até 12 fotos da loja, produtos ou ambiente.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    photosAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) =>
                          Text('Erro ao carregar fotos: $error'),
                      data: (photos) => photos.isEmpty
                          ? Text(
                              'Nenhuma foto na galeria.',
                              style: Theme.of(context).textTheme.bodySmall,
                            )
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: photos
                                  .map(
                                    (photo) => SizedBox(
                                      width: 104,
                                      height: 104,
                                      child: Stack(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              AppTokens.radiusSm,
                                            ),
                                            child: RemoteImage(
                                              url: photo.url,
                                              width: 104,
                                              height: 104,
                                            ),
                                          ),
                                          Positioned(
                                            right: 2,
                                            top: 2,
                                            child: Material(
                                              color: Colors.black.withValues(
                                                alpha: 0.65,
                                              ),
                                              shape: const CircleBorder(),
                                              child: InkWell(
                                                customBorder:
                                                    const CircleBorder(),
                                                onTap: () =>
                                                    _removeGalleryPhoto(
                                                      store.id,
                                                      photo,
                                                    ),
                                                child: const Padding(
                                                  padding: EdgeInsets.all(4),
                                                  child: Icon(
                                                    LucideIcons.x,
                                                    size: 14,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _galleryLoading
                          ? null
                          : () => _addGalleryPhotos(
                              store.id,
                              ref
                                      .read(storePhotosProvider(store.id))
                                      .valueOrNull
                                      ?.length ??
                                  0,
                            ),
                      icon: const Icon(LucideIcons.image, size: 16),
                      label: Text(
                        _galleryLoading
                            ? 'Enviando fotos...'
                            : 'Adicionar fotos',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(
                label: 'Aparência da vitrine',
                icon: LucideIcons.palette,
              ),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _theme,
                      decoration: const InputDecoration(
                        labelText: 'Tema da vitrine',
                      ),
                      items: const [
                        DropdownMenuItem(value: 'dark', child: Text('Escuro')),
                        DropdownMenuItem(value: 'light', child: Text('Claro')),
                        DropdownMenuItem(
                          value: 'system',
                          child: Text('Seguir dispositivo'),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _theme = value ?? _theme),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _ctaPreset,
                      decoration: const InputDecoration(
                        labelText: 'Cor de destaque',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'briquepro',
                          child: Text('Verde HALMEX'),
                        ),
                        DropdownMenuItem(value: 'azul', child: Text('Azul')),
                        DropdownMenuItem(value: 'roxo', child: Text('Roxo')),
                        DropdownMenuItem(
                          value: 'terracota',
                          child: Text('Terracota'),
                        ),
                        DropdownMenuItem(
                          value: 'neutro',
                          child: Text('Neutro'),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _ctaPreset = value ?? _ctaPreset),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Sincronizar com estoque'),
                      subtitle: const Text(
                        'Produtos disponíveis com estoque aparecem na vitrine.',
                      ),
                      value: _syncProducts,
                      onChanged: (value) =>
                          setState(() => _syncProducts = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Endereço', icon: LucideIcons.mapPin),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        final fields = [
                          TextFormField(
                            controller: _zipController,
                            decoration: const InputDecoration(
                              labelText: 'CEP',
                              hintText: '00000-000',
                            ),
                          ),
                          TextFormField(
                            controller: _streetController,
                            decoration: const InputDecoration(
                              labelText: 'Logradouro',
                              hintText: 'Rua, avenida...',
                            ),
                          ),
                        ];
                        return wide
                            ? Row(
                                children: [
                                  Expanded(child: fields[0]),
                                  const SizedBox(width: 12),
                                  Expanded(flex: 2, child: fields[1]),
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
                            controller: _numberController,
                            decoration: const InputDecoration(
                              labelText: 'Número',
                            ),
                          ),
                          TextFormField(
                            controller: _complementController,
                            decoration: const InputDecoration(
                              labelText: 'Complemento',
                            ),
                          ),
                          TextFormField(
                            controller: _neighborhoodController,
                            decoration: const InputDecoration(
                              labelText: 'Bairro',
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
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(
                label: 'Cadastro bancário / Pix',
                icon: LucideIcons.creditCard,
              ),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    Text(
                      'Configure sua conta para gerar QR Code PIX no botão do topo do app.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        final fields = [
                          TextFormField(
                            controller: _bankController,
                            decoration: const InputDecoration(
                              labelText: 'Nome do banco',
                              hintText: 'Ex: Nubank, Inter, Bradesco',
                            ),
                          ),
                          TextFormField(
                            controller: _pixKeyController,
                            decoration: const InputDecoration(
                              labelText: 'Chave Pix',
                              hintText:
                                  'CPF, e-mail, telefone ou chave aleatória',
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
                            controller: _pixNameController,
                            decoration: const InputDecoration(
                              labelText: 'Nome do recebedor',
                            ),
                          ),
                          TextFormField(
                            controller: _pixCityController,
                            decoration: const InputDecoration(
                              labelText: 'Cidade do recebedor',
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
              const SizedBox(height: AppTokens.space5),
              SectionLabel(
                label: 'Dados do emissor (documentos)',
                icon: LucideIcons.fileText,
              ),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    Text(
                      'Como você aparece nos recibos, termos e declarações gerados em Documentos.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        final fields = [
                          TextFormField(
                            controller: _emitterNameController,
                            decoration: const InputDecoration(
                              labelText: 'Nome / razão social',
                            ),
                          ),
                          TextFormField(
                            controller: _emitterDocumentController,
                            decoration: const InputDecoration(
                              labelText: 'CPF / CNPJ',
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
              const SizedBox(height: AppTokens.space5),
              GradientButton(
                label: 'Salvar loja',
                icon: LucideIcons.check,
                loading: _saving,
                expand: true,
                onPressed: () => _save(store),
              ),
              const SizedBox(height: AppTokens.space4),
            ],
          ),
        );
      },
    );
  }
}

class _StorePreview extends StatelessWidget {
  const _StorePreview({required this.store, required this.products});

  final Store store;
  final List<dynamic> products;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final cover = _imageProvider(store.coverUrl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PREVIEW MOBILE',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.shadow.withValues(alpha: 0.25),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                color: palette.background,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 96,
                      decoration: BoxDecoration(
                        color: palette.surfaceElevated,
                        image: cover == null
                            ? null
                            : DecorationImage(
                                image: cover,
                                fit: BoxFit.cover,
                                opacity: 0.5,
                              ),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: palette.surface,
                              child: ClipOval(
                                child: RemoteImage(
                                  url: store.logoUrl,
                                  width: 40,
                                  height: 40,
                                  placeholder: const AppLogo(
                                    compact: true,
                                    height: 24,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                store.name,
                                style: TextStyle(
                                  fontFamily: 'Sora',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            store.description.isEmpty
                                ? 'Sua vitrine comercial'
                                : store.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Sora',
                              fontSize: 10,
                              color: palette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...products
                              .take(2)
                              .map(
                                (product) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: palette.surface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Row(
                                    children: [
                                      ProductImage(
                                        url: product.imageUrl,
                                        size: 34,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          product.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Sora',
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

ImageProvider? _imageProvider(String? url) {
  if (url == null || url.trim().isEmpty) return null;
  if (url.startsWith('data:image/')) {
    try {
      return MemoryImage(base64Decode(url.split(',').last));
    } on FormatException {
      return null;
    }
  }
  return NetworkImage(resolveImageUrl(url));
}
