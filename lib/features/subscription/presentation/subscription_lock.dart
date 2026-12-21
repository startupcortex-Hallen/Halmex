import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/plan.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/checkout_navigation.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/status_badge.dart';
import 'trial_dialogs.dart';

class SubscriptionGate extends ConsumerStatefulWidget {
  const SubscriptionGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SubscriptionGate> createState() => _SubscriptionGateState();
}

class _SubscriptionGateState extends ConsumerState<SubscriptionGate> {
  Timer? _timer;
  String? _trialDialogDay;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleTrialStatusDialog(Subscription subscription) {
    final now = DateTime.now();
    final today = '${now.year}-${now.month}-${now.day}';
    if (_trialDialogDay == today) return;
    _trialDialogDay = today;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      var shouldShow = true;
      try {
        final prefs = ref.read(sharedPreferencesProvider);
        final key = 'trial_status_dialog_${subscription.id}';
        if (prefs.getString(key) == today) {
          shouldShow = false;
        } else {
          await prefs.setString(key, today);
        }
      } catch (_) {
        // Prefer not to hide the trial warning if local storage fails.
      }
      if (!shouldShow || !mounted) return;
      await showTrialStatusDialog(
        context: context,
        subscription: subscription,
        onSeePlans: () {
          if (mounted) context.go('/assinatura');
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final location = GoRouterState.of(context).matchedLocation;
    if (AppConfig.isDemo || auth.user?.isPlatformAdmin == true) {
      return widget.child;
    }
    if (location == '/assinatura' || location == '/admin/cupons') {
      return widget.child;
    }

    final subscriptionAsync = ref.watch(subscriptionProvider);
    if (subscriptionAsync.isLoading && !subscriptionAsync.hasValue) {
      return const _GateLoading();
    }
    final subscription = subscriptionAsync.valueOrNull;
    if (subscription == null || !subscription.isActive) {
      return SubscriptionLockScreen(
        subscription: subscription,
        error: subscriptionAsync.hasError
            ? subscriptionAsync.error.toString()
            : null,
      );
    }
    if (subscription.isTrial) {
      _scheduleTrialStatusDialog(subscription);
    }
    return widget.child;
  }
}

class _GateLoading extends StatelessWidget {
  const _GateLoading();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.palette.backgroundGradient),
        child: const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class SubscriptionLockScreen extends ConsumerStatefulWidget {
  const SubscriptionLockScreen({super.key, this.subscription, this.error});

  final Subscription? subscription;
  final String? error;

  @override
  ConsumerState<SubscriptionLockScreen> createState() =>
      _SubscriptionLockScreenState();
}

class _SubscriptionLockScreenState extends ConsumerState<SubscriptionLockScreen>
    with WidgetsBindingObserver {
  String? _orderNsu;
  String? _checkoutUrl;
  String? _email;
  bool _verifying = false;
  String? _verifyMessage;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final prefs = ref.read(sharedPreferencesProvider);
    _orderNsu = prefs.getString(pendingSignupOrderKey)?.trim();
    _checkoutUrl = prefs.getString(pendingSignupCheckoutUrlKey)?.trim();
    _email = prefs.getString(pendingSignupEmailKey)?.trim();
    if (_orderNsu != null && _orderNsu!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _verifyPending();
      });
      _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (mounted && !_verifying) _verifyPending();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _verifyPending();
    }
  }

  Future<void> _clearPending() async {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.remove(pendingSignupOrderKey);
      await prefs.remove(pendingSignupEmailKey);
      await prefs.remove(pendingSignupProviderKey);
      await prefs.remove(pendingSignupAtKey);
      await prefs.remove(pendingSignupCheckoutUrlKey);
      await prefs.remove(pendingSignupPasswordTokenKey);
    } catch (_) {
      // Best effort cleanup.
    }
    _orderNsu = null;
    _checkoutUrl = null;
  }

  Future<void> _verifyPending() async {
    final orderNsu = _orderNsu ?? '';
    if (orderNsu.isEmpty || _verifying) return;
    final repository = ref.read(paymentRepositoryProvider);
    if (repository == null) return;
    _verifying = true;
    if (mounted) setState(() {});
    try {
      final verification = await repository.verifySignupCheckout(
        orderNsu: orderNsu,
      );
      if (!mounted) return;
      if (verification.completed) {
        await _clearPending();
        _pollTimer?.cancel();
        ref.invalidate(subscriptionProvider);
        ref.invalidate(storeProvider);
        ref.invalidate(usageProvider);
        ref.invalidate(plansProvider);
        if (mounted) setState(() {});
        return;
      }
      if (verification.failed) {
        await _clearPending();
        _pollTimer?.cancel();
        if (mounted) {
          setState(() {
            _verifyMessage =
                'O pagamento não foi aprovado ou o link expirou. Escolha um plano para tentar novamente.';
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _verifyMessage = 'Aguardando a InfinitePay confirmar o pagamento...';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _verifyMessage = error is AppException
              ? error.message
              : friendlyError(error);
        });
      }
    } finally {
      _verifying = false;
    }
  }

  Future<void> _continuePayment() async {
    final url = _checkoutUrl ?? '';
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      AppSnackbar.error(context, 'Link de pagamento indisponível.');
      return;
    }
    final opened = await openCheckoutUri(uri);
    if (!opened && mounted) {
      AppSnackbar.error(context, 'Não foi possível abrir o pagamento.');
    }
  }

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
    if (mounted) context.go('/sign-in');
  }

  Plan? _highlightPlan(List<Plan> plans) {
    if (plans.isEmpty) return null;
    for (final plan in plans) {
      if (plan.popular) return plan;
    }
    return plans.first;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final auth = ref.watch(authStateProvider);
    final couponActivationError = auth.couponActivationError;
    final trialActivationError = auth.trialActivationError;
    final subscription = widget.subscription;
    final expired = subscription != null;
    final trialExpired = subscription?.isTrialExpired ?? false;
    final couponExpired = subscription?.isCouponExpired ?? false;
    final hasPending = (_orderNsu ?? '').isNotEmpty;
    final plans = ref.watch(plansProvider).valueOrNull ?? const <Plan>[];
    final highlight = trialExpired || couponExpired
        ? _highlightPlan(plans)
        : null;
    final title = couponExpired
        ? 'Seu período gratuito terminou!'
        : trialExpired
        ? 'Seus 3 dias grátis terminaram'
        : expired
        ? 'Seu plano expirou'
        : 'Ative seu plano para continuar';
    final trialEnd = subscription?.trialEnd?.toLocal();
    final message = couponExpired
        ? 'Esperamos que você tenha aproveitado o Halmex. Para continuar utilizando todas as ferramentas da sua loja, escolha um plano ou informe um novo cupom de acesso.'
        : trialExpired
        ? 'Seu teste grátis terminou em ${trialEnd == null ? 'breve' : Formatters.dateTime(trialEnd)}. '
              'Assine para continuar com o Radar, IA, IMEI e todas as ferramentas do HALMEX.'
        : expired
        ? 'Sua assinatura terminou em ${Formatters.date(subscription.currentPeriodEnd.toLocal())}. '
              'Renove com InfinitePay para liberar o HALMEX novamente.'
        : hasPending
        ? 'Sua conta já está criada. Finalize o pagamento de ${_email ?? 'sua conta'} na InfinitePay para entrar no app.'
        : 'Escolha um plano e pague com Pix ou cartão pela InfinitePay para liberar seu acesso.';
    final badgeLabel = couponExpired
        ? 'PERÍODO GRATUITO ENCERRADO'
        : trialExpired
        ? 'TESTE GRÁTIS ENCERRADO'
        : expired
        ? 'PLANO EXPIRADO'
        : hasPending
        ? 'PAGAMENTO PENDENTE'
        : 'ACESSO BLOQUEADO';
    final badgeTone = couponExpired || trialExpired
        ? BadgeTone.warning
        : expired
        ? BadgeTone.danger
        : BadgeTone.info;
    final icon = couponExpired || trialExpired
        ? LucideIcons.hourglass
        : expired
        ? LucideIcons.lock
        : LucideIcons.clock;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.backgroundGradient),
        child: Stack(
          children: [
            Positioned(
              top: -140,
              right: -80,
              child: Container(
                width: 380,
                height: 380,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      palette.primary.withValues(
                        alpha: palette.isDark ? 0.14 : 0.10,
                      ),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -180,
              left: -100,
              child: Container(
                width: 420,
                height: 420,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      palette.warning.withValues(
                        alpha: palette.isDark ? 0.08 : 0.05,
                      ),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppTokens.pagePaddingMobile),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Container(
                      padding: const EdgeInsets.all(AppTokens.space6),
                      decoration: BoxDecoration(
                        gradient: palette.cardGradient,
                        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                        border: Border.all(color: palette.border),
                        boxShadow: [
                          BoxShadow(
                            color: palette.shadow.withValues(
                              alpha: palette.isDark ? 0.42 : 0.12,
                            ),
                            blurRadius: 40,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: trialExpired
                                    ? palette.primaryGradient
                                    : null,
                                color: trialExpired
                                    ? null
                                    : palette.warningSoft,
                                border: Border.all(
                                  color: trialExpired
                                      ? palette.primary.withValues(alpha: 0.4)
                                      : palette.warning.withValues(alpha: 0.35),
                                ),
                                boxShadow: trialExpired
                                    ? [
                                        BoxShadow(
                                          color: palette.primary.withValues(
                                            alpha: 0.28,
                                          ),
                                          blurRadius: 24,
                                          offset: const Offset(0, 10),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Icon(
                                icon,
                                size: 30,
                                color: trialExpired
                                    ? Colors.white
                                    : palette.warning,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Center(
                            child: StatusBadge(
                              label: badgeLabel,
                              tone: badgeTone,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            message,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: palette.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          if (widget.error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Não foi possível consultar a assinatura agora. Tente novamente em instantes.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: palette.warning,
                              ),
                            ),
                          ],
                          if (couponActivationError != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(AppTokens.space3),
                              decoration: BoxDecoration(
                                color: palette.warningSoft,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusMd,
                                ),
                                border: Border.all(
                                  color: palette.warning.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Text(
                                'Não foi possível ativar seu cupom: $couponActivationError',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: palette.warning,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          if (trialActivationError != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(AppTokens.space3),
                              decoration: BoxDecoration(
                                color: palette.warningSoft,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusMd,
                                ),
                                border: Border.all(
                                  color: palette.warning.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Text(
                                'Não foi possível ativar seu teste grátis: $trialActivationError',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: palette.warning,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          if (trialExpired || couponExpired) ...[
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(AppTokens.space4),
                              decoration: BoxDecoration(
                                color: palette.surfaceAlt,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusMd,
                                ),
                                border: Border.all(color: palette.border),
                              ),
                              child: Column(
                                children: const [
                                  _LockBenefit(
                                    icon: LucideIcons.radar,
                                    label:
                                        'Buscas automáticas e alertas de oportunidades',
                                  ),
                                  _LockBenefit(
                                    icon: LucideIcons.sparkles,
                                    label:
                                        'IA de negociação e criação de anúncios',
                                  ),
                                  _LockBenefit(
                                    icon: LucideIcons.smartphone,
                                    label:
                                        'Validador de IMEI e gestão completa da loja',
                                  ),
                                ],
                              ),
                            ),
                            if (highlight != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(AppTokens.space3),
                                decoration: BoxDecoration(
                                  color: palette.primarySoft,
                                  borderRadius: BorderRadius.circular(
                                    AppTokens.radiusMd,
                                  ),
                                  border: Border.all(
                                    color: palette.primary.withValues(
                                      alpha: 0.28,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      LucideIcons.tag,
                                      size: 18,
                                      color: palette.primary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        highlight.hasDiscount
                                            ? 'Plano ${highlight.name} com ${highlight.discountPercent}% de desconto: '
                                                  '${Formatters.currency(highlight.priceCents)}'
                                            : 'Plano ${highlight.name}: '
                                                  '${Formatters.currency(highlight.priceCents)}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: palette.textPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                          if (hasPending) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(AppTokens.space4),
                              decoration: BoxDecoration(
                                color: palette.primarySoft,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusMd,
                                ),
                                border: Border.all(
                                  color: palette.primary.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Pagamento em andamento',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _verifyMessage ??
                                        'Já pagou? Verifique automaticamente ou continue no checkout.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: _verifying
                                        ? null
                                        : _verifyPending,
                                    icon: _verifying
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            LucideIcons.refreshCw,
                                            size: 16,
                                          ),
                                    label: const Text('Já paguei — verificar'),
                                  ),
                                  if ((_checkoutUrl ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                      onPressed: _continuePayment,
                                      icon: const Icon(
                                        LucideIcons.externalLink,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Continuar no checkout',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ] else if (_verifyMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _verifyMessage!,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          if (trialExpired || couponExpired) ...[
                            const SizedBox(height: 16),
                            Text(
                              'Sem cobrança automática — escolha o plano quando quiser.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          const SizedBox(height: 20),
                          GradientButton(
                            label: couponExpired
                                ? 'Conhecer os planos e assinar'
                                : trialExpired
                                ? 'Assinar agora'
                                : expired
                                ? 'Renovar agora'
                                : 'Escolher plano',
                            icon: LucideIcons.creditCard,
                            expand: true,
                            onPressed: () => context.go('/assinatura'),
                          ),
                          if (couponExpired) ...[
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => context.go('/resgatar-cupom'),
                                icon: const Icon(LucideIcons.gift, size: 17),
                                label: const Text('Tenho outro cupom'),
                              ),
                            ),
                          ] else if (!hasPending) ...[
                            const SizedBox(height: 4),
                            TextButton.icon(
                              onPressed: () => context.go('/resgatar-cupom'),
                              icon: const Icon(LucideIcons.gift, size: 16),
                              label: const Text('Tenho um cupom de acesso'),
                            ),
                          ],
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _signOut,
                            child: const Text('Sair'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LockBenefit extends StatelessWidget {
  const _LockBenefit({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: context.palette.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
