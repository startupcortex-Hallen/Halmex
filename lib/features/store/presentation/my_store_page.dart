import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/data/brazilian_states.dart';
import '../../../core/models/store.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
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
  final _whatsappController = TextEditingController();
  final _cityController = TextEditingController();
  final _logoController = TextEditingController();
  final _coverController = TextEditingController();
  final _bankController = TextEditingController();
  final _pixKeyController = TextEditingController();
  final _pixNameController = TextEditingController();
  final _pixCityController = TextEditingController();
  final _emitterNameController = TextEditingController();
  final _emitterDocumentController = TextEditingController();

  String _state = 'RJ';
  bool _isPublic = false;
  bool _saving = false;
  bool _loaded = false;
  Uint8List? _logoBytes;
  Uint8List? _coverBytes;

  Future<void> _pickAsset({required bool cover}) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82);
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

  @override
  void dispose() {
    _nameController.dispose();
    _slugController.dispose();
    _descriptionController.dispose();
    _whatsappController.dispose();
    _cityController.dispose();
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
    _whatsappController.text = store.whatsapp ?? '';
    _cityController.text = store.city ?? '';
    _logoController.text = store.logoUrl ?? '';
    _coverController.text = store.coverUrl ?? '';
    _bankController.text = store.bankName ?? '';
    _pixKeyController.text = store.pixKey ?? '';
    _pixNameController.text = store.pixReceiverName ?? '';
    _pixCityController.text = store.pixReceiverCity ?? '';
    _emitterNameController.text = store.documentEmitterName ?? '';
    _emitterDocumentController.text = store.documentEmitterDocument ?? '';
    _state = store.state ?? 'RJ';
    _isPublic = store.isPublic;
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
        whatsapp: _whatsappController.text.trim(),
        city: _cityController.text.trim(),
        state: _state,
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
                    const Icon(LucideIcons.store, size: 18, color: AppColors.primary),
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
                            Text('Logo da loja', style: Theme.of(context).textTheme.titleSmall),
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
                                  color: AppColors.primarySoft,
                                  child: RemoteImage(
                                    url: _logoController.text,
                                    placeholder: const Icon(
                                      LucideIcons.store,
                                      size: 32,
                                      color: AppColors.primary,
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
                                  _logoBytes == null ? 'Enviar logo' : 'Logo selecionado',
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
                            Text('Imagem de capa', style: Theme.of(context).textTheme.titleSmall),
                            const SizedBox(height: 4),
                            Text(
                              'Aparece no topo da vitrine como fundo, com overlay escuro para facilitar a leitura.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                              child: AspectRatio(
                                aspectRatio: 2.2,
                                child: Container(
                                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                  child: RemoteImage(
                                    url: _coverController.text,
                                    placeholder: const Icon(LucideIcons.image, size: 34),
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
                                  _coverBytes == null ? 'Enviar capa' : 'Capa selecionada',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                  final preview = _StorePreview(store: store, products: products);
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
                            decoration: const InputDecoration(labelText: 'Nome da loja *'),
                          ),
                          TextFormField(
                            controller: _slugController,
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
                      decoration: const InputDecoration(labelText: 'Descrição da loja'),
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
                            decoration: const InputDecoration(labelText: 'Cidade'),
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: _state,
                            decoration: const InputDecoration(labelText: 'Estado'),
                            items: BrazilianStates.all
                                .map((state) => DropdownMenuItem(value: state, child: Text(state)))
                                .toList(),
                            onChanged: (value) => setState(() => _state = value ?? _state),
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
              SectionLabel(label: 'Cadastro bancário / Pix', icon: LucideIcons.creditCard),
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
                              hintText: 'CPF, e-mail, telefone ou chave aleatória',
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
                            decoration: const InputDecoration(labelText: 'Nome do recebedor'),
                          ),
                          TextFormField(
                            controller: _pixCityController,
                            decoration: const InputDecoration(labelText: 'Cidade do recebedor'),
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
              SectionLabel(label: 'Dados do emissor (documentos)', icon: LucideIcons.fileText),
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
                            decoration: const InputDecoration(labelText: 'Nome / razão social'),
                          ),
                          TextFormField(
                            controller: _emitterDocumentController,
                            decoration: const InputDecoration(labelText: 'CPF / CNPJ'),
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
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                color: const Color(0xFFF6F7F5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 96,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F1F1F),
                        image: store.coverUrl == null
                            ? null
                            : DecorationImage(
                                image: _imageProvider(store.coverUrl)!, 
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
                              backgroundColor: Colors.white,
                              child: ClipOval(
                                child: RemoteImage(
                                  url: store.logoUrl,
                                  width: 40,
                                  height: 40,
                                  placeholder: const AppLogo(compact: true, height: 24),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                store.name,
                                style: const TextStyle(
                                  fontFamily: 'Sora',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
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
                            store.description.isEmpty ? 'Sua vitrine comercial' : store.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Sora',
                              fontSize: 10,
                              color: Color(0xFF4A524A),
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...products.take(2).map(
                                (product) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0x1A0F1410)),
                                  ),
                                  child: Row(
                                    children: [
                                      ProductImage(url: product.imageUrl, size: 34),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          product.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily: 'Sora',
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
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
    return MemoryImage(base64Decode(url.split(',').last));
  }
  return NetworkImage(url);
}
