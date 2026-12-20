import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/vip_supplier.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_url.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/search_input.dart';
import '../../../shared/widgets/status_badge.dart';

class VipSuppliersPage extends ConsumerStatefulWidget {
  const VipSuppliersPage({super.key});

  @override
  ConsumerState<VipSuppliersPage> createState() => _VipSuppliersPageState();
}

class _VipSuppliersPageState extends ConsumerState<VipSuppliersPage> {
  final _searchController = TextEditingController();
  static const _pageSize = 6;

  String _search = '';
  String _state = 'all';
  int _page = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final directoryAsync = ref.watch(vipSupplierDirectoryProvider);
    return directoryAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => PageScaffold(
        child: AppCard(child: Text('Erro ao carregar fornecedores: $error')),
      ),
      data: (directory) => _buildDirectory(context, directory),
    );
  }

  Widget _buildDirectory(BuildContext context, VipSupplierDirectory directory) {
    if (!directory.hasAccess) {
      return _buildPaywall(context, directory);
    }
    final settings = directory.settings;
    final states = directory.states;
    final filtered = _filter(directory.suppliers);
    final pageCount = filtered.isEmpty
        ? 1
        : (filtered.length / _pageSize).ceil();
    final currentPage = _page.clamp(0, pageCount - 1);
    final pageItems = filtered
        .skip(currentPage * _pageSize)
        .take(_pageSize)
        .toList();

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(title: settings.title, subtitle: settings.subtitle),
          const SizedBox(height: AppTokens.space4),
          if (settings.groupTitle.trim().isNotEmpty || settings.hasGroup) ...[
            _GroupCard(
              settings: settings,
              onOpen: settings.hasGroup
                  ? () => _openLink(context, settings.groupUrl!)
                  : null,
              onCopy: settings.hasGroup
                  ? () => _copyGroupLink(context, settings.groupUrl!)
                  : null,
            ),
            const SizedBox(height: AppTokens.space4),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final searchInput = SearchInput(
                controller: _searchController,
                hintText: 'Buscar fornecedor, cidade ou tag...',
                onChanged: (value) => setState(() {
                  _search = value;
                  _page = 0;
                }),
                onClear: () => setState(() {
                  _search = '';
                  _page = 0;
                }),
              );
              final filters = _StateFilters(
                selected: _state,
                states: states,
                onSelect: (value) => setState(() {
                  _state = value;
                  _page = 0;
                }),
              );
              if (constraints.maxWidth < 720) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    searchInput,
                    const SizedBox(height: AppTokens.space3),
                    filters,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: searchInput),
                  const SizedBox(width: AppTokens.space3),
                  filters,
                ],
              );
            },
          ),
          const SizedBox(height: AppTokens.space4),
          Text(
            _summary(filtered.length, currentPage, pageItems.length),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppTokens.space2),
          if (filtered.isEmpty)
            AppCard(
              child: EmptyState(
                icon: LucideIcons.users,
                title: 'Nenhum fornecedor encontrado',
                message: _search.isNotEmpty || _state != 'all'
                    ? 'Ajuste a busca ou limpe os filtros para ver todos os contatos.'
                    : 'Novos contatos serão publicados em breve.',
              ),
            )
          else
            ResponsiveGrid(
              mobile: 1,
              tablet: 2,
              desktop: 3,
              children: pageItems
                  .map(
                    (supplier) => _SupplierCard(
                      supplier: supplier,
                      onOpen: supplier.primaryLink == null
                          ? null
                          : () => _openSupplier(context, supplier),
                      onOpenExternal:
                          (supplier.linkUrl?.trim().isNotEmpty ?? false)
                          ? () => _openLink(context, supplier.linkUrl!.trim())
                          : null,
                    ),
                  )
                  .toList(),
            ),
          if (pageCount > 1) ...[
            const SizedBox(height: AppTokens.space4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Página anterior',
                  onPressed: currentPage > 0
                      ? () => setState(() => _page = currentPage - 1)
                      : null,
                  icon: const Icon(LucideIcons.chevronLeft, size: 18),
                ),
                Text(
                  'Página ${currentPage + 1} de $pageCount',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                IconButton(
                  tooltip: 'Próxima página',
                  onPressed: currentPage < pageCount - 1
                      ? () => setState(() => _page = currentPage + 1)
                      : null,
                  icon: const Icon(LucideIcons.chevronRight, size: 18),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppTokens.space4),
          _DisclaimerCard(text: settings.disclaimer),
        ],
      ),
    );
  }

  String _summary(int filteredCount, int page, int pageLength) {
    if (filteredCount == 0) return 'Nenhum fornecedor';
    final start = page * _pageSize + 1;
    final end = page * _pageSize + pageLength;
    final label = filteredCount == 1 ? 'fornecedor' : 'fornecedores';
    return 'Mostrando $start–$end de $filteredCount $label';
  }

  List<VipSupplier> _filter(List<VipSupplier> suppliers) {
    final query = _search.trim().toLowerCase();
    return suppliers.where((supplier) {
      final matchesState =
          _state == 'all' ||
          (supplier.state ?? '').trim().toUpperCase() == _state;
      if (!matchesState) return false;
      if (query.isEmpty) return true;
      final haystack = [
        supplier.name,
        supplier.description,
        supplier.tags,
        supplier.city ?? '',
        supplier.state ?? '',
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  Future<void> _openSupplier(BuildContext context, VipSupplier supplier) async {
    final url = supplier.whatsappUrl != null
        ? '${supplier.whatsappUrl}?text=${Uri.encodeComponent('Olá! Vi seu contato na lista de fornecedores HALMEX.')}'
        : supplier.linkUrl!;
    await _openLink(context, url);
  }

  Future<void> _openLink(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      AppSnackbar.error(context, 'Link inválido.');
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      AppSnackbar.error(context, 'Não foi possível abrir o link.');
    }
  }

  Future<void> _copyGroupLink(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) {
      AppSnackbar.success(context, 'Link do grupo copiado.');
    }
  }

  Widget _buildPaywall(BuildContext context, VipSupplierDirectory directory) {
    final settings = directory.settings;
    final palette = context.palette;
    final theme = Theme.of(context);
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(title: settings.title, subtitle: settings.subtitle),
          const SizedBox(height: AppTokens.space4),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: palette.primaryGradient,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusMd,
                                ),
                              ),
                              child: const Icon(
                                LucideIcons.users,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Lista VIP de Fornecedores',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    'Acesso por pagamento único',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              label: directory.isPurchasePending
                                  ? 'PENDENTE'
                                  : 'ACESSO PAGO',
                              tone: directory.isPurchasePending
                                  ? BadgeTone.warning
                                  : BadgeTone.info,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 8,
                          children: [
                            Text(
                              Formatters.currency(settings.priceCents),
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontFamily: 'Outfit',
                                color: palette.primary,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                'pagamento único',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Tenha acesso aos contatos selecionados de fornecedores e ao '
                          '${settings.groupTitle}. O pagamento é único e libera o acesso na hora.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        if (directory.isPurchasePending) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(AppTokens.space3),
                            decoration: BoxDecoration(
                              color: palette.warningSoft,
                              borderRadius: BorderRadius.circular(
                                AppTokens.radiusMd,
                              ),
                              border: Border.all(
                                color: palette.warning.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.clock,
                                  size: 18,
                                  color: palette.warning,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Seu pagamento está em processamento. Assim que for confirmado, a lista será liberada automaticamente.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        GradientButton(
                          label:
                              'Comprar acesso por ${Formatters.currency(settings.priceCents)}',
                          icon: LucideIcons.externalLink,
                          expand: true,
                          onPressed: () =>
                              _openLink(context, AppConfig.suppliersProductUrl),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pagamento seguro e acesso liberado pela Kiwify.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.space4),
                  _DisclaimerCard(text: settings.disclaimer),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StateFilters extends StatelessWidget {
  const _StateFilters({
    required this.selected,
    required this.states,
    required this.onSelect,
  });

  final String selected;
  final List<String> states;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterPill(
              label: 'Todos',
              selected: selected == 'all',
              onTap: () => onSelect('all'),
            ),
          ),
          ...states.map(
            (state) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterPill(
                label: state,
                selected: selected == state,
                onTap: () => onSelect(state),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.settings,
    required this.onOpen,
    required this.onCopy,
  });

  final VipSupplierSettings settings;
  final VoidCallback? onOpen;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 640;
          final photo = _GroupPhoto(settings: settings);
          final content = Padding(
            padding: const EdgeInsets.all(AppTokens.space5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.sparkles,
                      size: 16,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'CURADORIA HALMEX',
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                        color: palette.primary,
                      ),
                    ),
                    const Spacer(),
                    StatusBadge(
                      label: settings.hasGroup ? 'GRUPO ATIVO' : 'EM BREVE',
                      tone: settings.hasGroup
                          ? BadgeTone.success
                          : BadgeTone.warning,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  settings.groupTitle,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontFamily: 'Sora',
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (settings.groupDescription.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    settings.groupDescription,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    GradientButton(
                      label: 'Entrar no grupo VIP',
                      icon: LucideIcons.messageCircle,
                      onPressed: onOpen,
                    ),
                    if (onCopy != null)
                      OutlinedButton.icon(
                        onPressed: onCopy,
                        icon: const Icon(LucideIcons.copy, size: 16),
                        label: const Text('Copiar link'),
                      ),
                  ],
                ),
              ],
            ),
          );
          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [photo, content],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 240, height: 176, child: photo),
              Expanded(child: content),
            ],
          );
        },
      ),
    );
  }
}

class _GroupPhoto extends StatelessWidget {
  const _GroupPhoto({required this.settings});

  final VipSupplierSettings settings;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final url = settings.groupPhotoUrl?.trim() ?? '';
    final placeholder = Container(
      height: 176,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.primary.withValues(alpha: 0.30), palette.surfaceAlt],
        ),
      ),
      child: Icon(LucideIcons.users, size: 44, color: palette.primary),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: url.isEmpty
          ? placeholder
          : RemoteImage(
              url: resolveImageUrl(url),
              fit: BoxFit.cover,
              height: 176,
              placeholder: placeholder,
            ),
    );
  }
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({
    required this.supplier,
    this.onOpen,
    this.onOpenExternal,
  });

  final VipSupplier supplier;
  final VoidCallback? onOpen;
  final VoidCallback? onOpenExternal;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final photoUrl = supplier.photoUrl?.trim() ?? '';
    final avatar = Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        gradient: palette.primaryGradient,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      ),
      alignment: Alignment.center,
      child: Text(
        supplier.initials,
        style: TextStyle(
          fontFamily: 'Sora',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: palette.onPrimary,
        ),
      ),
    );
    final hasWhatsapp = supplier.whatsappUrl != null;
    final hasExternal = (supplier.linkUrl?.trim().isNotEmpty ?? false);
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                child: photoUrl.isEmpty
                    ? avatar
                    : RemoteImage(
                        url: resolveImageUrl(photoUrl),
                        width: 64,
                        height: 64,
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (supplier.location.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.mapPin,
                            size: 13,
                            color: palette.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              supplier.location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (supplier.description.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              supplier.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textSecondary),
            ),
          ],
          if (supplier.tagList.isNotEmpty) ...[
            const SizedBox(height: 10),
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
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.primarySoft,
                      foregroundColor: palette.primary,
                    ),
                    onPressed: onOpen,
                    icon: Icon(
                      hasWhatsapp
                          ? LucideIcons.messageCircle
                          : LucideIcons.externalLink,
                      size: 15,
                    ),
                    label: Text(hasWhatsapp ? 'WhatsApp' : 'Abrir link'),
                  ),
                ),
              ),
              if (hasWhatsapp && hasExternal) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Abrir outro link',
                  onPressed: onOpenExternal,
                  icon: const Icon(LucideIcons.externalLink, size: 18),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.shieldAlert, size: 18, color: palette.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
