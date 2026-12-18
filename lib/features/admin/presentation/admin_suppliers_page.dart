import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/vip_supplier.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_url.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class AdminSuppliersPage extends ConsumerWidget {
  const AdminSuppliersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(authStateProvider).user?.isPlatformAdmin == true;
    if (!isAdmin) {
      return PageScaffold(
        child: AppCard(
          child: EmptyState(
            icon: LucideIcons.lock,
            title: 'Acesso restrito',
            message: 'Esta área é exclusiva para administradores da plataforma.',
            actionLabel: 'Voltar ao início',
            onAction: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }
    if (ref.watch(adminRepositoryProvider) == null) {
      return PageScaffold(
        child: AppCard(
          child: Text(
            'O modo admin exige conexão real com o Supabase. Configure SUPABASE_ANON_KEY e APP_ENV=prod.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    final directoryAsync = ref.watch(adminVipSupplierDirectoryProvider);
    return PageScaffold(
      child: directoryAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppTokens.space10),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => AppCard(
          child: Text('Erro ao carregar fornecedores: $error'),
        ),
        data: (directory) => _DirectoryBody(directory: directory),
      ),
    );
  }
}

class _DirectoryBody extends ConsumerWidget {
  const _DirectoryBody({required this.directory});

  final VipSupplierDirectory directory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isMobile = Responsive.isMobile(context);
    final settings = directory.settings;
    final suppliers = directory.suppliers
        .where((item) => item.isActive)
        .toList();
    final states = directory.states;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeader(
          title: 'Fornecedores VIP',
          subtitle: 'Diretório, fotos e acesso ao grupo VIP',
          actions: [
            OutlinedButton.icon(
              onPressed: () => _openSettings(context, ref, settings),
              icon: const Icon(LucideIcons.settings, size: 16),
              label: const Text('Configurar grupo'),
            ),
            GradientButton(
              label: 'Novo fornecedor',
              icon: LucideIcons.plus,
              onPressed: () => _openSupplierForm(context, ref),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space4),
        ResponsiveGrid(
          mobile: 2,
          tablet: 3,
          desktop: 3,
          children: [
            StatCard(
              label: 'Contatos',
              value: '${suppliers.length}',
              footer: 'Ativos no diretório',
              icon: LucideIcons.users,
              compact: isMobile,
            ),
            StatCard(
              label: 'Estados',
              value: '${states.length}',
              footer: states.isEmpty ? 'Nenhum estado' : states.join(' · '),
              icon: LucideIcons.map,
              compact: isMobile,
            ),
            StatCard(
              label: 'Grupo VIP',
              value: settings.hasGroup ? 'Ativo' : 'Pendente',
              footer: settings.hasGroup
                  ? 'Link cadastrado'
                  : 'Cadastre o link do grupo',
              icon: LucideIcons.messageCircle,
              valueColor: settings.hasGroup ? palette.primary : palette.warning,
              compact: isMobile,
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space4),
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                settings.hasGroup ? LucideIcons.link : LucideIcons.alertTriangle,
                size: 18,
                color: settings.hasGroup ? palette.primary : palette.warning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      settings.groupTitle,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      settings.hasGroup
                          ? settings.groupUrl!
                          : 'Nenhum link de grupo cadastrado ainda.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Acesso: ${Formatters.currency(settings.priceCents)} '
                      '(pagamento único)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: settings.hasGroup ? 'ATIVO' : 'PENDENTE',
                tone: settings.hasGroup
                    ? BadgeTone.success
                    : BadgeTone.warning,
                compact: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space4),
        Text(
          '${directory.suppliers.length} contato${directory.suppliers.length == 1 ? '' : 's'} cadastrado${directory.suppliers.length == 1 ? '' : 's'}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppTokens.space2),
        if (directory.suppliers.isEmpty)
          AppCard(
            child: EmptyState(
              icon: LucideIcons.users,
              title: 'Nenhum fornecedor cadastrado',
              message:
                  'Cadastre o primeiro contato para exibir no diretório VIP.',
              actionLabel: 'Novo fornecedor',
              onAction: () => _openSupplierForm(context, ref),
            ),
          )
        else
          ResponsiveGrid(
            mobile: 1,
            tablet: 2,
            desktop: 3,
            children: directory.suppliers
                .map(
                  (supplier) => _AdminSupplierCard(
                    supplier: supplier,
                    onEdit: () => _openSupplierForm(context, ref, supplier),
                    onDelete: () => _delete(context, ref, supplier),
                  ),
                )
                .toList(),
          ),
        const SizedBox(height: AppTokens.space4),
      ],
    );
  }

  Future<void> _openSupplierForm(
    BuildContext context,
    WidgetRef ref, [
    VipSupplier? supplier,
  ]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _SupplierFormDialog(supplier: supplier),
    );
    if (saved == true && context.mounted) {
      ref.invalidate(adminVipSupplierDirectoryProvider);
      ref.invalidate(vipSupplierDirectoryProvider);
      AppSnackbar.success(context, 'Fornecedor salvo.');
    }
  }

  Future<void> _openSettings(
    BuildContext context,
    WidgetRef ref,
    VipSupplierSettings settings,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _SupplierSettingsDialog(settings: settings),
    );
    if (saved == true && context.mounted) {
      ref.invalidate(adminVipSupplierDirectoryProvider);
      ref.invalidate(vipSupplierDirectoryProvider);
      AppSnackbar.success(context, 'Configurações atualizadas.');
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    VipSupplier supplier,
  ) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Remover fornecedor',
      message:
          'Remover "${supplier.name}" do diretório VIP? Essa ação não pode ser desfeita.',
      confirmLabel: 'Remover',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(adminRepositoryProvider)!.deleteVipSupplier(supplier.id);
      ref.invalidate(adminVipSupplierDirectoryProvider);
      ref.invalidate(vipSupplierDirectoryProvider);
      if (context.mounted) {
        AppSnackbar.success(context, 'Fornecedor removido.');
      }
    } catch (error) {
      if (context.mounted) {
        AppSnackbar.error(context, 'Erro ao remover fornecedor: $error');
      }
    }
  }
}

class _AdminSupplierCard extends StatelessWidget {
  const _AdminSupplierCard({
    required this.supplier,
    required this.onEdit,
    required this.onDelete,
  });

  final VipSupplier supplier;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final photoUrl = supplier.photoUrl?.trim() ?? '';
    final avatar = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        gradient: palette.primaryGradient,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      ),
      alignment: Alignment.center,
      child: Text(
        supplier.initials,
        style: TextStyle(
          fontFamily: 'Sora',
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: palette.onPrimary,
        ),
      ),
    );
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: photoUrl.isEmpty
                    ? avatar
                    : RemoteImage(
                        url: resolveImageUrl(photoUrl),
                        width: 48,
                        height: 48,
                        placeholder: avatar,
                      ),
              ),
              const SizedBox(width: AppTokens.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      supplier.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (supplier.location.isNotEmpty)
                      Text(
                        supplier.location,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    if (supplier.whatsappDigits.isNotEmpty)
                      Text(
                        _formatPhone(supplier.whatsappDigits),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              StatusBadge(
                label: supplier.isActive ? 'ATIVO' : 'INATIVO',
                tone: supplier.isActive
                    ? BadgeTone.success
                    : BadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          if (supplier.description.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              supplier.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (supplier.tagList.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: supplier.tagList
                  .map(
                    (tag) => StatusBadge(
                      label: tag,
                      tone: BadgeTone.info,
                      compact: true,
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Ordem ${supplier.sortOrder}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textMuted,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Editar fornecedor',
                onPressed: onEdit,
                icon: const Icon(LucideIcons.pencil, size: 18),
              ),
              IconButton(
                tooltip: 'Remover fornecedor',
                onPressed: onDelete,
                icon: Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: palette.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _formatPhone(String digits) {
  if (digits.startsWith('55') && digits.length >= 12) {
    final ddd = digits.substring(2, 4);
    final number = digits.substring(4);
    if (number.length == 9) {
      return '+55 $ddd ${number.substring(0, 5)}-${number.substring(5)}';
    }
    if (number.length == 8) {
      return '+55 $ddd ${number.substring(0, 4)}-${number.substring(4)}';
    }
  }
  return '+$digits';
}

class _SupplierFormDialog extends ConsumerStatefulWidget {
  const _SupplierFormDialog({this.supplier});

  final VipSupplier? supplier;

  @override
  ConsumerState<_SupplierFormDialog> createState() =>
      _SupplierFormDialogState();
}

class _SupplierFormDialogState extends ConsumerState<_SupplierFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _tags;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _whatsapp;
  late final TextEditingController _linkUrl;
  late final TextEditingController _photo;
  late final TextEditingController _sortOrder;
  late bool _active;
  bool _uploading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final supplier = widget.supplier;
    _name = TextEditingController(text: supplier?.name ?? '');
    _description = TextEditingController(text: supplier?.description ?? '');
    _tags = TextEditingController(text: supplier?.tags ?? '');
    _city = TextEditingController(text: supplier?.city ?? '');
    _state = TextEditingController(text: supplier?.state ?? '');
    _whatsapp = TextEditingController(text: supplier?.whatsapp ?? '');
    _linkUrl = TextEditingController(text: supplier?.linkUrl ?? '');
    _photo = TextEditingController(text: supplier?.photoUrl ?? '');
    _sortOrder = TextEditingController(text: '${supplier?.sortOrder ?? 0}');
    _active = supplier?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _tags.dispose();
    _city.dispose();
    _state.dispose();
    _whatsapp.dispose();
    _linkUrl.dispose();
    _photo.dispose();
    _sortOrder.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      AppSnackbar.error(context, 'A foto deve ter no máximo 5 MB.');
      return;
    }
    final repository = ref.read(adminRepositoryProvider);
    if (repository == null) return;
    setState(() => _uploading = true);
    try {
      final url = await repository.uploadVipSupplierPhoto(
        bytes: bytes,
        filename: file.name.isEmpty ? 'supplier.jpg' : file.name,
      );
      if (!mounted) return;
      setState(() {
        _photo.text = url;
        _uploading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _uploading = false);
      AppSnackbar.error(context, 'Erro ao enviar foto: $error');
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      AppSnackbar.error(context, 'Informe o nome do fornecedor.');
      return;
    }
    final repository = ref.read(adminRepositoryProvider);
    if (repository == null) return;
    setState(() => _saving = true);
    try {
      await repository.saveVipSupplier(
        VipSupplier(
          id: widget.supplier?.id ?? '',
          name: name,
          description: _description.text,
          tags: _tags.text,
          city: _city.text,
          state: _state.text,
          whatsapp: _whatsapp.text,
          linkUrl: _linkUrl.text,
          photoUrl: _photo.text,
          sortOrder: int.tryParse(_sortOrder.text.trim()) ?? 0,
          isActive: _active,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppSnackbar.error(context, 'Erro ao salvar fornecedor: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final photoUrl = _photo.text.trim();
    return AlertDialog(
      title: Text(
        widget.supplier == null ? 'Novo fornecedor' : 'Editar fornecedor',
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Nome *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Descrição',
                  hintText: 'O que esse fornecedor oferece',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tags,
                      decoration: const InputDecoration(
                        labelText: 'Tags',
                        hintText: 'iPhones, Eletrônicos',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _city,
                      decoration: const InputDecoration(
                        labelText: 'Cidade',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 100,
                    child: TextField(
                      controller: _state,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 2,
                      decoration: const InputDecoration(
                        labelText: 'UF',
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _whatsapp,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'WhatsApp',
                        hintText: '5521999999999',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 120,
                    child: TextField(
                      controller: _sortOrder,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Ordem',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _linkUrl,
                decoration: const InputDecoration(
                  labelText: 'Outro link (opcional)',
                  hintText: 'https://...',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Foto do fornecedor',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: photoUrl.isEmpty
                    ? Container(
                        height: 130,
                        color: context.palette.surfaceAlt,
                        alignment: Alignment.center,
                        child: Icon(
                          LucideIcons.image,
                          size: 30,
                          color: context.palette.textMuted,
                        ),
                      )
                    : RemoteImage(
                        url: resolveImageUrl(photoUrl),
                        height: 130,
                        fit: BoxFit.cover,
                      ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _uploading ? null : _pickPhoto,
                    icon: _uploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.upload, size: 16),
                    label: Text(_uploading ? 'Enviando...' : 'Enviar foto'),
                  ),
                  if (photoUrl.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => setState(() => _photo.clear()),
                      icon: const Icon(LucideIcons.trash2, size: 16),
                      label: const Text('Remover foto'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _photo,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'URL da foto',
                  hintText: 'https://...',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _active,
                onChanged: (value) => setState(() => _active = value),
                title: const Text('Exibir no diretório'),
                subtitle: const Text(
                  'Fornecedores inativos ficam ocultos para os usuários.',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving || _uploading ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Salvar'),
        ),
      ],
    );
  }
}

class _SupplierSettingsDialog extends ConsumerStatefulWidget {
  const _SupplierSettingsDialog({required this.settings});

  final VipSupplierSettings settings;

  @override
  ConsumerState<_SupplierSettingsDialog> createState() =>
      _SupplierSettingsDialogState();
}

class _SupplierSettingsDialogState
    extends ConsumerState<_SupplierSettingsDialog> {
  late final TextEditingController _title;
  late final TextEditingController _subtitle;
  late final TextEditingController _groupTitle;
  late final TextEditingController _groupDescription;
  late final TextEditingController _groupUrl;
  late final TextEditingController _groupPhoto;
  late final TextEditingController _price;
  late final TextEditingController _disclaimer;
  bool _uploading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final settings = widget.settings;
    _title = TextEditingController(text: settings.title);
    _subtitle = TextEditingController(text: settings.subtitle);
    _groupTitle = TextEditingController(text: settings.groupTitle);
    _groupDescription =
        TextEditingController(text: settings.groupDescription);
    _groupUrl = TextEditingController(text: settings.groupUrl ?? '');
    _groupPhoto =
        TextEditingController(text: settings.groupPhotoUrl ?? '');
    _price = TextEditingController(
      text: Formatters.centsToInput(settings.priceCents),
    );
    _disclaimer = TextEditingController(text: settings.disclaimer);
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    _groupTitle.dispose();
    _groupDescription.dispose();
    _groupUrl.dispose();
    _groupPhoto.dispose();
    _price.dispose();
    _disclaimer.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      AppSnackbar.error(context, 'A foto deve ter no máximo 5 MB.');
      return;
    }
    final repository = ref.read(adminRepositoryProvider);
    if (repository == null) return;
    setState(() => _uploading = true);
    try {
      final url = await repository.uploadVipSupplierPhoto(
        bytes: bytes,
        filename: file.name.isEmpty ? 'group.jpg' : file.name,
      );
      if (!mounted) return;
      setState(() {
        _groupPhoto.text = url;
        _uploading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _uploading = false);
      AppSnackbar.error(context, 'Erro ao enviar foto: $error');
    }
  }

  Future<void> _save() async {
    final repository = ref.read(adminRepositoryProvider);
    if (repository == null) return;
    setState(() => _saving = true);
    try {
      await repository.saveVipSupplierSettings(
        VipSupplierSettings(
          title: _title.text,
          subtitle: _subtitle.text,
          groupTitle: _groupTitle.text,
          groupDescription: _groupDescription.text,
          groupUrl: _groupUrl.text,
          groupPhotoUrl: _groupPhoto.text,
          priceCents: Formatters.parseCurrencyToCents(_price.text),
          disclaimer: _disclaimer.text,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppSnackbar.error(context, 'Erro ao salvar configurações: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final photoUrl = _groupPhoto.text.trim();
    return AlertDialog(
      title: const Text('Configurar diretório VIP'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Título da página'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _subtitle,
                decoration: const InputDecoration(labelText: 'Subtítulo'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _groupTitle,
                decoration: const InputDecoration(
                  labelText: 'Título do grupo VIP',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _groupDescription,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Descrição do grupo',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _groupUrl,
                decoration: const InputDecoration(
                  labelText: 'Link do grupo VIP',
                  hintText: 'https://chat.whatsapp.com/...',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Preço de acesso (R\$)',
                  prefixText: 'R\$ ',
                  helperText:
                      'Pagamento único para liberar a lista. Use 0 para acesso gratuito.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _disclaimer,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Aviso exibido no rodapé',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Foto do grupo',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: photoUrl.isEmpty
                    ? Container(
                        height: 130,
                        color: context.palette.surfaceAlt,
                        alignment: Alignment.center,
                        child: Icon(
                          LucideIcons.image,
                          size: 30,
                          color: context.palette.textMuted,
                        ),
                      )
                    : RemoteImage(
                        url: resolveImageUrl(photoUrl),
                        height: 130,
                        fit: BoxFit.cover,
                      ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _uploading ? null : _pickPhoto,
                    icon: _uploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.upload, size: 16),
                    label: Text(_uploading ? 'Enviando...' : 'Enviar foto'),
                  ),
                  if (photoUrl.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => setState(() => _groupPhoto.clear()),
                      icon: const Icon(LucideIcons.trash2, size: 16),
                      label: const Text('Remover foto'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _groupPhoto,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'URL da foto'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving || _uploading ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Salvar'),
        ),
      ],
    );
  }
}
