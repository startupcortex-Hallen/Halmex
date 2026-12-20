import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/coupon.dart';
import '../../../core/providers/coupon_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/search_input.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class CouponManagerPage extends ConsumerWidget {
  const CouponManagerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminAsync = ref.watch(couponAdminStatusProvider);
    return PageScaffold(
      child: adminAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _RestrictedView(message: friendlyError(error)),
        data: (isAdmin) {
          if (!isAdmin) {
            return const _RestrictedView(
              message:
                  'Este módulo é exclusivo para contas autorizadas a gerenciar cupons.',
            );
          }
          if (ref.watch(couponRepositoryProvider) == null) {
            return const _RestrictedView(
              message:
                  'O Gerenciador de Cupons exige conexão real com o Supabase.',
            );
          }
          return const _CouponManagerContent();
        },
      ),
    );
  }
}

class _RestrictedView extends StatelessWidget {
  const _RestrictedView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PageHeader(
          title: 'Gerenciador de Cupons',
          subtitle: 'Acesso restrito',
        ),
        const SizedBox(height: AppTokens.space5),
        AppCard(
          child: EmptyState(
            icon: LucideIcons.lock,
            title: 'Acesso restrito',
            message: message,
            actionLabel: 'Voltar ao início',
            onAction: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }
}

class _CouponManagerContent extends ConsumerStatefulWidget {
  const _CouponManagerContent();

  @override
  ConsumerState<_CouponManagerContent> createState() =>
      _CouponManagerContentState();
}

class _CouponManagerContentState extends ConsumerState<_CouponManagerContent> {
  final _couponSearchController = TextEditingController();
  final _redemptionSearchController = TextEditingController();
  Timer? _couponDebounce;
  Timer? _redemptionDebounce;

  int _tab = 0;
  String _couponStatus = 'all';
  String _redemptionStatus = 'all';
  String? _campaignFilter;
  String _couponSearch = '';
  String _redemptionSearch = '';

  bool _loading = true;
  String? _error;
  List<Coupon> _coupons = const [];
  List<CouponRedemption> _redemptions = const [];
  CouponStats _stats = const CouponStats();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _couponDebounce?.cancel();
    _redemptionDebounce?.cancel();
    _couponSearchController.dispose();
    _redemptionSearchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final repository = ref.read(couponRepositoryProvider);
    if (repository == null) return;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait<dynamic>([
        repository.listCoupons(
          search: _couponSearch,
          status: _couponStatus,
          couponId: _campaignFilter,
        ),
        repository.listRedemptions(
          search: _redemptionSearch,
          status: _redemptionStatus,
          couponId: _campaignFilter,
        ),
        repository.getStats(),
      ]);
      if (!mounted) return;
      setState(() {
        _coupons = results[0] as List<Coupon>;
        _redemptions = results[1] as List<CouponRedemption>;
        _stats = results[2] as CouponStats;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is AppException ? error.message : friendlyError(error);
      });
    }
  }

  void _onCouponSearchChanged(String value) {
    _couponDebounce?.cancel();
    _couponSearch = value;
    _couponDebounce = Timer(const Duration(milliseconds: 350), _reload);
  }

  void _onRedemptionSearchChanged(String value) {
    _redemptionDebounce?.cancel();
    _redemptionSearch = value;
    _redemptionDebounce = Timer(const Duration(milliseconds: 350), _reload);
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) AppSnackbar.success(context, 'Código $code copiado.');
  }

  Future<void> _shareCoupon(Coupon coupon) async {
    final appUrl = AppConfig.publicAppUrl.trim();
    final link = appUrl.isEmpty ? '' : ' Acesse: $appUrl';
    await SharePlus.instance.share(
      ShareParams(
        text:
            'Use o cupom ${coupon.code} no Halmex e ganhe ${coupon.durationDays} '
            '${coupon.durationDays == 1 ? 'dia' : 'dias'} de acesso grátis.$link',
        subject: 'Cupom HALMEX ${coupon.code}',
      ),
    );
  }

  Future<void> _setStatus(Coupon coupon, String status) async {
    final repository = ref.read(couponRepositoryProvider);
    if (repository == null) return;
    if (status == 'canceled') {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Cancelar cupom?',
        message:
            'O código ${coupon.code} não poderá mais ser resgatado. '
            'Os resgates já realizados continuam válidos até o vencimento.',
        confirmLabel: 'Cancelar cupom',
        cancelLabel: 'Manter',
        destructive: true,
      );
      if (confirmed != true) return;
    }
    try {
      await repository.setStatus(couponId: coupon.id, status: status);
      if (!mounted) return;
      AppSnackbar.success(context, switch (status) {
        'canceled' => 'Cupom cancelado.',
        'paused' => 'Cupom pausado.',
        _ => 'Cupom reativado.',
      });
      await _reload();
    } catch (error) {
      if (mounted) {
        AppSnackbar.error(
          context,
          error is AppException ? error.message : friendlyError(error),
        );
      }
    }
  }

  Future<void> _openCouponDialog([Coupon? coupon]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _CouponFormDialog(coupon: coupon),
    );
    if (saved == true && mounted) {
      AppSnackbar.success(
        context,
        coupon == null ? 'Cupom criado com sucesso.' : 'Cupom atualizado.',
      );
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeader(
          title: 'Gerenciador de Cupons',
          subtitle: 'Cupons de acesso temporário, resgates e conversão',
          actions: [
            OutlinedButton.icon(
              onPressed: _loading ? null : _reload,
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: const Text('Atualizar'),
            ),
            GradientButton(
              label: 'Novo cupom',
              icon: LucideIcons.plus,
              compact: true,
              onPressed: () => _openCouponDialog(),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space4),
        ResponsiveGrid(
          mobile: 2,
          tablet: 3,
          desktop: 5,
          children: [
            StatCard(
              label: 'Cupons',
              value: '${_stats.totalCoupons}',
              footer: '${_stats.activeCoupons} ativos',
              icon: LucideIcons.tag,
              compact: Responsive.isMobile(context),
            ),
            StatCard(
              label: 'Resgates',
              value: '${_stats.totalRedemptions}',
              footer: '${_stats.totalPeople} pessoas',
              icon: LucideIcons.gift,
              compact: Responsive.isMobile(context),
            ),
            StatCard(
              label: 'Ativos',
              value: '${_stats.activeAccesses}',
              footer: 'Em uso agora',
              icon: LucideIcons.checkCircle2,
              valueColor: context.palette.success,
              compact: Responsive.isMobile(context),
            ),
            StatCard(
              label: 'Expirados',
              value: '${_stats.expiredAccesses}',
              footer: 'Acessos vencidos',
              icon: LucideIcons.clock,
              valueColor: context.palette.warning,
              compact: Responsive.isMobile(context),
            ),
            StatCard(
              label: 'Plano pago',
              value: '${_stats.paidConversions}',
              footer: 'Convertidos',
              icon: LucideIcons.trendingUp,
              valueColor: context.palette.primary,
              compact: Responsive.isMobile(context),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterPill(
              label: 'Cupons',
              icon: LucideIcons.tag,
              selected: _tab == 0,
              onTap: () => setState(() => _tab = 0),
            ),
            FilterPill(
              label: 'Resgates e leads',
              icon: LucideIcons.users,
              selected: _tab == 1,
              onTap: () => setState(() => _tab = 1),
            ),
            FilterPill(
              label: 'Conversão',
              icon: LucideIcons.trendingUp,
              selected: _tab == 2,
              onTap: () => setState(() => _tab = 2),
            ),
            if (_stats.campaigns.isNotEmpty)
              SizedBox(
                width: 230,
                child: DropdownButtonFormField<String>(
                  initialValue: _campaignFilter ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Campanha',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Todas as campanhas'),
                    ),
                    ..._stats.campaigns.map(
                      (campaign) => DropdownMenuItem(
                        value: campaign.couponId,
                        child: Text(
                          '${campaign.campaignName} · ${campaign.code}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _campaignFilter = (value ?? '').isEmpty ? null : value;
                    });
                    _reload();
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: AppTokens.space4),
        if (_error != null) ...[
          AppCard(
            child: Text(
              'Não foi possível carregar os cupons: $_error',
              style: TextStyle(color: context.palette.danger),
            ),
          ),
          const SizedBox(height: AppTokens.space3),
        ],
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(AppTokens.space10),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_tab == 0)
          _buildCouponsTab(context)
        else if (_tab == 1)
          _buildRedemptionsTab(context)
        else
          _buildConversionTab(context),
        const SizedBox(height: AppTokens.space4),
      ],
    );
  }

  Widget _buildCouponsTab(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchInput(
          controller: _couponSearchController,
          hintText: 'Buscar campanha, código ou descrição...',
          onChanged: _onCouponSearchChanged,
          onClear: () {
            _couponSearchController.clear();
            _couponSearch = '';
            _reload();
          },
        ),
        const SizedBox(height: AppTokens.space3),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final item in const [
                ('all', 'Todos'),
                ('active', 'Ativos'),
                ('expired', 'Expirados'),
                ('unused', 'Não utilizados'),
                ('paused', 'Pausados'),
                ('canceled', 'Cancelados'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterPill(
                    label: item.$2,
                    selected: _couponStatus == item.$1,
                    onTap: () {
                      setState(() => _couponStatus = item.$1);
                      _reload();
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space4),
        if (_coupons.isEmpty)
          AppCard(
            child: EmptyState(
              icon: LucideIcons.tag,
              title: 'Nenhum cupom encontrado',
              message:
                  'Crie um novo cupom ou ajuste os filtros de busca para ver os cupons.',
              actionLabel: 'Novo cupom',
              onAction: () => _openCouponDialog(),
            ),
          )
        else
          Column(
            children: _coupons
                .map(
                  (coupon) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _CouponCard(
                      coupon: coupon,
                      onEdit: () => _openCouponDialog(coupon),
                      onCopy: () => _copyCode(coupon.code),
                      onShare: () => _shareCoupon(coupon),
                      onPause: coupon.effectiveStatus == 'active'
                          ? () => _setStatus(coupon, 'paused')
                          : coupon.effectiveStatus == 'paused'
                          ? () => _setStatus(coupon, 'active')
                          : null,
                      onCancel: coupon.effectiveStatus == 'canceled'
                          ? null
                          : () => _setStatus(coupon, 'canceled'),
                    ),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildRedemptionsTab(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchInput(
          controller: _redemptionSearchController,
          hintText: 'Buscar loja, e-mail ou código...',
          onChanged: _onRedemptionSearchChanged,
          onClear: () {
            _redemptionSearchController.clear();
            _redemptionSearch = '';
            _reload();
          },
        ),
        const SizedBox(height: AppTokens.space3),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final item in const [
                ('all', 'Todos'),
                ('active', 'Ativos'),
                ('expired', 'Expirados'),
                ('paid', 'Plano pago'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterPill(
                    label: item.$2,
                    selected: _redemptionStatus == item.$1,
                    onTap: () {
                      setState(() => _redemptionStatus = item.$1);
                      _reload();
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space4),
        if (_redemptions.isEmpty)
          AppCard(
            child: EmptyState(
              icon: LucideIcons.users,
              title: 'Nenhum resgate encontrado',
              message:
                  'Os usuários que ativarem um cupom aparecerão aqui com loja, e-mail, validade e status.',
            ),
          )
        else
          Column(
            children: _redemptions
                .map(
                  (redemption) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _RedemptionCard(redemption: redemption),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildConversionTab(BuildContext context) {
    final palette = context.palette;
    final total = _stats.totalRedemptions;
    final stillUsing = _stats.stillUsing;
    final converted = _stats.paidConversions;
    final expired = _stats.expiredAccesses;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Funil de conversão dos cupons',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Entraram por cupom, continuam usando o Halmex e contrataram um plano pago.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              _ConversionRow(
                label: 'Entraram por cupom',
                value: total,
                total: total,
                color: palette.info,
              ),
              _ConversionRow(
                label: 'Continuam usando',
                value: stillUsing,
                total: total,
                color: palette.primary,
              ),
              _ConversionRow(
                label: 'Contrataram plano pago',
                value: converted,
                total: total,
                color: palette.success,
              ),
              _ConversionRow(
                label: 'Acesso expirado',
                value: expired,
                total: total,
                color: palette.warning,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space4),
        if (_stats.campaigns.isEmpty)
          AppCard(
            child: EmptyState(
              icon: LucideIcons.barChart3,
              title: 'Sem campanhas ainda',
              message:
                  'Crie um cupom para acompanhar a conversão por campanha.',
              actionLabel: 'Novo cupom',
              onAction: () => _openCouponDialog(),
            ),
          )
        else
          ResponsiveGrid(
            mobile: 1,
            tablet: 2,
            desktop: 3,
            children: _stats.campaigns
                .map((campaign) => _CampaignConversionCard(campaign: campaign))
                .toList(),
          ),
      ],
    );
  }
}

class _CouponFormDialog extends ConsumerStatefulWidget {
  const _CouponFormDialog({this.coupon});

  final Coupon? coupon;

  @override
  ConsumerState<_CouponFormDialog> createState() => _CouponFormDialogState();
}

class _CouponFormDialogState extends ConsumerState<_CouponFormDialog> {
  late final TextEditingController _campaignController;
  late final TextEditingController _codeController;
  late final TextEditingController _durationController;
  late final TextEditingController _maxController;
  late final TextEditingController _descriptionController;
  late DateTime _validFrom;
  late DateTime _validUntil;
  late String _status;
  bool _saving = false;
  bool _generating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final coupon = widget.coupon;
    _campaignController = TextEditingController(
      text: coupon?.campaignName ?? '',
    );
    _codeController = TextEditingController(text: coupon?.code ?? '');
    _durationController = TextEditingController(
      text: '${coupon?.durationDays ?? 3}',
    );
    _maxController = TextEditingController(
      text: '${coupon?.maxRedemptions ?? 100}',
    );
    _descriptionController = TextEditingController(
      text: coupon?.description ?? '',
    );
    final now = DateTime.now();
    _validFrom = coupon?.validFrom.toLocal() ?? now;
    _validUntil =
        coupon?.validUntil.toLocal() ?? now.add(const Duration(days: 30));
    _status = coupon?.effectiveStatus == 'expired'
        ? 'active'
        : (coupon?.effectiveStatus ?? 'active');
    if (_status == 'canceled') _status = 'canceled';
  }

  @override
  void dispose() {
    _campaignController.dispose();
    _codeController.dispose();
    _durationController.dispose();
    _maxController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _generateCode() async {
    final repository = ref.read(couponRepositoryProvider);
    if (repository == null || _generating) return;
    setState(() => _generating = true);
    try {
      final code = await repository.generateCode(prefix: 'HALMEX');
      if (mounted) _codeController.text = code;
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is AppException ? error.message : friendlyError(error);
        });
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _pickDate({required bool start}) async {
    final initial = start ? _validFrom : _validUntil;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _validFrom = DateTime(picked.year, picked.month, picked.day);
        if (_validUntil.isBefore(_validFrom)) {
          _validUntil = _validFrom.add(const Duration(days: 30));
        }
      } else {
        _validUntil = DateTime(
          picked.year,
          picked.month,
          picked.day,
          23,
          59,
          59,
        );
      }
    });
  }

  Future<void> _save() async {
    final repository = ref.read(couponRepositoryProvider);
    if (repository == null || _saving) return;
    final name = _campaignController.text.trim();
    final duration = int.tryParse(_durationController.text.trim()) ?? 0;
    final maxRedemptions = int.tryParse(_maxController.text.trim()) ?? 0;
    final coupon = widget.coupon;
    final code = _codeController.text.trim().toUpperCase();
    if (name.length < 2) {
      setState(() => _error = 'Informe o nome da campanha.');
      return;
    }
    if (duration < 1 || duration > 3650) {
      setState(() => _error = 'Informe uma duração entre 1 e 3650 dias.');
      return;
    }
    if (maxRedemptions < 1 || maxRedemptions > 1000000) {
      setState(
        () => _error = 'Informe uma quantidade máxima entre 1 e 1.000.000.',
      );
      return;
    }
    if (!_validUntil.isAfter(_validFrom)) {
      setState(
        () => _error =
            'A data de encerramento deve ser posterior à data de início.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (coupon == null) {
        await repository.createCoupon(
          campaignName: name,
          code: code.isEmpty ? null : code,
          durationDays: duration,
          validFrom: _validFrom,
          validUntil: _validUntil,
          maxRedemptions: maxRedemptions,
          description: _descriptionController.text.trim(),
        );
      } else {
        await repository.updateCoupon(
          couponId: coupon.id,
          campaignName: name,
          code: coupon.canEditCode ? code : null,
          durationDays: duration,
          validFrom: _validFrom,
          validUntil: _validUntil,
          maxRedemptions: maxRedemptions,
          description: _descriptionController.text.trim(),
          status: _status,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is AppException ? error.message : friendlyError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final coupon = widget.coupon;
    final codeLocked = coupon != null && !coupon.canEditCode;
    final palette = context.palette;
    return AlertDialog(
      title: Text(coupon == null ? 'Novo cupom' : 'Editar cupom'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.dangerSoft,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(
                      color: palette.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _campaignController,
                decoration: const InputDecoration(
                  labelText: 'Nome interno da campanha *',
                  hintText: 'Ex: Lançamento Dezembro',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codeController,
                      enabled: !codeLocked,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: 'Código do cupom',
                        hintText: 'HALMEX3DIAS',
                        helperText: codeLocked
                            ? 'Bloqueado após o primeiro resgate'
                            : 'Deixe vazio para gerar automaticamente',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: OutlinedButton.icon(
                      onPressed: codeLocked || _generating
                          ? null
                          : _generateCode,
                      icon: _generating
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.refreshCw, size: 15),
                      label: const Text('Gerar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _durationController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Duração (dias) *',
                        suffixText: 'dias',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _maxController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Máx. de resgates *',
                        suffixText: 'usos',
                      ),
                    ),
                  ),
                ],
              ),
              if (coupon != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Alterações de duração e validade valem apenas para novos resgates.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DateButton(
                      label: 'Início da validade',
                      date: _validFrom,
                      onTap: () => _pickDate(start: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DateButton(
                      label: 'Encerramento da validade',
                      date: _validUntil,
                      onTap: () => _pickDate(start: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descriptionController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Descrição ou finalidade',
                  hintText: 'Ex: Presente para amigos e clientes',
                ),
              ),
              if (coupon != null) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    if (coupon.effectiveStatus != 'canceled')
                      const DropdownMenuItem(
                        value: 'active',
                        child: Text('Ativo'),
                      ),
                    if (coupon.effectiveStatus != 'canceled')
                      const DropdownMenuItem(
                        value: 'paused',
                        child: Text('Pausado'),
                      ),
                    const DropdownMenuItem(
                      value: 'canceled',
                      child: Text('Cancelado'),
                    ),
                  ],
                  onChanged: coupon.effectiveStatus == 'canceled'
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _status = value);
                          }
                        },
                ),
              ],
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
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(coupon == null ? 'Criar cupom' : 'Salvar'),
        ),
      ],
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(LucideIcons.calendar, size: 16),
        ),
        child: Text(Formatters.date(date)),
      ),
    );
  }
}

class _CouponCard extends StatelessWidget {
  const _CouponCard({
    required this.coupon,
    required this.onEdit,
    required this.onCopy,
    required this.onShare,
    this.onPause,
    this.onCancel,
  });

  final Coupon coupon;
  final VoidCallback onEdit;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback? onPause;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = switch (coupon.effectiveStatus) {
      'active' => BadgeTone.success,
      'paused' => BadgeTone.warning,
      'canceled' => BadgeTone.danger,
      _ => BadgeTone.neutral,
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                child: Icon(LucideIcons.tag, color: palette.primary, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      coupon.campaignName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      coupon.description.isEmpty
                          ? 'Sem descrição'
                          : coupon.description,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: coupon.statusLabel, tone: tone),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(color: palette.border),
                ),
                child: Text(
                  coupon.code,
                  style: TextStyle(
                    fontFamily: 'GeistMono',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: palette.primary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onCopy,
                icon: const Icon(LucideIcons.copy, size: 14),
                label: const Text('Copiar'),
              ),
              OutlinedButton.icon(
                onPressed: onShare,
                icon: const Icon(LucideIcons.share2, size: 14),
                label: const Text('Compartilhar'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              _InfoItem(
                icon: LucideIcons.clock,
                label:
                    '${coupon.durationDays} ${coupon.durationDays == 1 ? 'dia' : 'dias'} de acesso',
              ),
              _InfoItem(
                icon: LucideIcons.calendar,
                label:
                    '${Formatters.date(coupon.validFrom.toLocal())} até ${Formatters.date(coupon.validUntil.toLocal())}',
              ),
              _InfoItem(
                icon: LucideIcons.target,
                label:
                    '${coupon.redemptionsCount}/${coupon.maxRedemptions} resgates',
              ),
              _InfoItem(
                icon: LucideIcons.checkCircle2,
                label: '${coupon.activeGrants} ativos',
              ),
              _InfoItem(
                icon: LucideIcons.trendingUp,
                label: '${coupon.convertedCount} em plano pago',
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: coupon.usageProgress,
              minHeight: 6,
              backgroundColor: palette.border.withValues(alpha: 0.5),
              valueColor: AlwaysStoppedAnimation<Color>(
                coupon.usageProgress >= 0.9 ? palette.warning : palette.primary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${coupon.remainingRedemptions} resgate(s) restante(s)',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(LucideIcons.edit3, size: 15),
                label: const Text('Editar'),
              ),
              if (onPause != null)
                TextButton.icon(
                  onPressed: onPause,
                  icon: Icon(
                    coupon.effectiveStatus == 'paused'
                        ? LucideIcons.playCircle
                        : LucideIcons.pauseCircle,
                    size: 15,
                  ),
                  label: Text(
                    coupon.effectiveStatus == 'paused' ? 'Reativar' : 'Pausar',
                  ),
                ),
              if (onCancel != null)
                TextButton.icon(
                  onPressed: onCancel,
                  style: TextButton.styleFrom(foregroundColor: palette.danger),
                  icon: const Icon(LucideIcons.ban, size: 15),
                  label: const Text('Cancelar cupom'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: context.palette.textSecondary),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _RedemptionCard extends StatelessWidget {
  const _RedemptionCard({required this.redemption});

  final CouponRedemption redemption;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                child: Icon(
                  LucideIcons.store,
                  color: palette.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      redemption.storeName.isEmpty
                          ? 'Loja sem nome'
                          : redemption.storeName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      redemption.email,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge(
                    label: redemption.statusLabel,
                    tone: redemption.isActive
                        ? BadgeTone.success
                        : BadgeTone.neutral,
                    compact: true,
                  ),
                  if (redemption.convertedToPaid) ...[
                    const SizedBox(height: 4),
                    const StatusBadge(
                      label: 'PLANO PAGO',
                      tone: BadgeTone.info,
                      compact: true,
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              _InfoItem(
                icon: LucideIcons.tag,
                label: '${redemption.couponCode} · ${redemption.campaignName}',
              ),
              _InfoItem(
                icon: LucideIcons.clock,
                label:
                    'Resgatado em ${Formatters.dateTime(redemption.redeemedAt.toLocal())}',
              ),
              _InfoItem(
                icon: LucideIcons.calendar,
                label:
                    'Vence em ${Formatters.dateTime(redemption.accessExpiresAt.toLocal())}',
              ),
              _InfoItem(
                icon: LucideIcons.gift,
                label: '${redemption.durationDays} dias concedidos',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConversionRow extends StatelessWidget {
  const _ConversionRow({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
  });

  final String label;
  final int value;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = total <= 0 ? 0.0 : (value / total).clamp(0.0, 1.0);
    final percent = total <= 0 ? 0 : ((value / total) * 100).round();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Text(
                '$value · $percent%',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: context.palette.border.withValues(alpha: 0.45),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _CampaignConversionCard extends StatelessWidget {
  const _CampaignConversionCard({required this.campaign});

  final CouponCampaignStats campaign;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final conversion = campaign.redemptions <= 0
        ? 0
        : ((campaign.paidConversions / campaign.redemptions) * 100).round();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  campaign.campaignName,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              StatusBadge(
                label: campaign.code,
                tone: BadgeTone.info,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _MetricLine(label: 'Entraram', value: '${campaign.redemptions}'),
          _MetricLine(
            label: 'Acessos ativos',
            value: '${campaign.activeAccesses}',
          ),
          _MetricLine(
            label: 'Acessos expirados',
            value: '${campaign.expiredAccesses}',
          ),
          _MetricLine(
            label: 'Continuam usando',
            value: '${campaign.stillUsing}',
          ),
          _MetricLine(
            label: 'Plano pago',
            value: '${campaign.paidConversions} ($conversion%)',
            color: palette.success,
          ),
        ],
      ),
    );
  }
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color ?? context.palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
