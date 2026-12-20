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
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';

class SubscriptionGate extends ConsumerStatefulWidget {
  const SubscriptionGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SubscriptionGate> createState() => _SubscriptionGateState();
}

class _SubscriptionGateState extends ConsumerState<SubscriptionGate> {
  Timer? _timer;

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

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (AppConfig.isDemo || auth.user?.isPlatformAdmin == true) {
      return widget.child;
    }
    final location = GoRouterState.of(context).matchedLocation;
    if (location == '/assinatura') {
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
    return widget.child;
  }
}

class _GateLoading extends StatelessWidget {
  const _GateLoading();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: context.palette.backgroundGradient,
        ),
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final subscription = widget.subscription;
    final expired = subscription != null;
    final hasPending = (_orderNsu ?? '').isNotEmpty;
    final title = expired ? 'Seu plano expirou' : 'Ative seu plano para continuar';
    final message = expired
        ? 'Sua assinatura terminou em ${Formatters.date(subscription.currentPeriodEnd)}. '
              'Renove com InfinitePay para liberar o HALMEX novamente.'
        : hasPending
        ? 'Sua conta já está criada. Finalize o pagamento de ${_email ?? 'sua conta'} na InfinitePay para entrar no app.'
        : 'Escolha um plano e pague com Pix ou cartão pela InfinitePay para liberar seu acesso.';

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.backgroundGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppTokens.pagePaddingMobile),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: AppCard(
                  padding: const EdgeInsets.all(AppTokens.space6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        expired ? LucideIcons.lock : LucideIcons.clock,
                        size: 44,
                        color: palette.warning,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                      if (widget.error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Não foi possível consultar a assinatura agora. Tente novamente em instantes.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: palette.warning,
                          ),
                        ),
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
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _verifyMessage ??
                                    'Já pagou? Verifique automaticamente ou continue no checkout.',
                                style: Theme.of(context).textTheme.bodySmall,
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
                                  label: const Text('Continuar no checkout'),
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
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 20),
                      GradientButton(
                        label: expired ? 'Renovar agora' : 'Escolher plano',
                        icon: LucideIcons.creditCard,
                        expand: true,
                        onPressed: () => context.go('/assinatura'),
                      ),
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
      ),
    );
  }
}
