import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/checkout_session.dart';
import '../../../core/models/plan.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/checkout_navigation.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/plan_price.dart';
import '../../../shared/widgets/status_badge.dart';
import 'auth_shell.dart';

class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key});

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  String? _selectedPlanSlug;
  bool _selectionInitialized = false;
  bool _trialMode = false;
  bool _submitting = false;
  String? _pendingOrderNsu;
  String? _pendingEmail;
  String? _confirmationEmail;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    final orderNsu = prefs.getString(pendingSignupOrderKey)?.trim() ?? '';
    final savedAt = prefs.getInt(pendingSignupAtKey) ?? 0;
    final fresh =
        savedAt > 0 &&
        DateTime.now().millisecondsSinceEpoch - savedAt <
            const Duration(hours: 24).inMilliseconds;
    if (orderNsu.isNotEmpty && fresh) {
      _pendingOrderNsu = orderNsu;
      _pendingEmail = prefs.getString(pendingSignupEmailKey)?.trim();
    }
  }

  Future<void> _rememberPending(SignupCheckout session, String email) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(pendingSignupOrderKey, session.orderNsu);
    await prefs.setString(pendingSignupEmailKey, email);
    await prefs.setString(pendingSignupProviderKey, session.provider);
    await prefs.setString(pendingSignupCheckoutUrlKey, session.checkoutUrl);
    final passwordToken = session.passwordToken?.trim() ?? '';
    if (passwordToken.isNotEmpty) {
      await prefs.setString(pendingSignupPasswordTokenKey, passwordToken);
    } else {
      await prefs.remove(pendingSignupPasswordTokenKey);
    }
    await prefs.setInt(
      pendingSignupAtKey,
      DateTime.now().millisecondsSinceEpoch,
    );
    if (mounted) {
      setState(() {
        _pendingOrderNsu = session.orderNsu;
        _pendingEmail = email;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submitTrial() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider.notifier);
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (AppConfig.isDemo || ref.read(paymentRepositoryProvider) == null) {
      final ok = await auth.signIn(email, 'demo');
      if (!mounted) return;
      if (ok) {
        context.go('/');
      } else {
        final error = ref.read(authControllerProvider).error;
        if (error != null) AppSnackbar.error(context, error);
      }
      return;
    }

    setState(() => _submitting = true);
    try {
      final result = await auth.signUpWithTrial(
        storeName: _nameController.text.trim(),
        email: email,
        password: password,
      );
      if (!mounted) return;
      if (result.requiresEmailConfirmation) {
        setState(() {
          _submitting = false;
          _confirmationEmail = email;
        });
        return;
      }
      if (result.error != null) {
        throw AppException(result.error!);
      }
      ref.invalidate(subscriptionProvider);
      ref.invalidate(storeProvider);
      ref.invalidate(usageProvider);
      ref.invalidate(plansProvider);
      setState(() => _submitting = false);
      context.go('/');
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      AppSnackbar.error(
        context,
        error is AppException ? error.message : friendlyError(error),
      );
    }
  }

  Future<void> _resendConfirmation() async {
    final email = _confirmationEmail;
    if (email == null) return;
    final ok = await ref
        .read(authControllerProvider.notifier)
        .resendConfirmation(email);
    if (!mounted) return;
    if (ok) {
      AppSnackbar.success(
        context,
        'E-mail de confirmação reenviado. Verifique sua caixa de entrada.',
      );
    } else {
      final error = ref.read(authControllerProvider).error;
      if (error != null) AppSnackbar.error(context, error);
    }
  }

  Future<void> _submit(Plan plan) async {
    if (!_formKey.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider.notifier);
    if (AppConfig.isDemo || ref.read(paymentRepositoryProvider) == null) {
      final ok = await auth.signIn(_emailController.text, 'demo');
      if (!mounted) return;
      if (ok) {
        context.go('/');
      } else {
        final error = ref.read(authControllerProvider).error;
        if (error != null) AppSnackbar.error(context, error);
      }
      return;
    }

    setState(() => _submitting = true);
    try {
      final repository = ref.read(paymentRepositoryProvider)!;
      final storeName = _nameController.text.trim();
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final session = await repository.createSignupCheckout(
        planSlug: plan.slug,
        storeName: storeName,
        email: email,
        password: password,
      );
      final uri = Uri.tryParse(session.checkoutUrl);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw const AppException('Link de pagamento inválido.');
      }
      await _rememberPending(session, email);

      if (kIsWeb) {
        final signedIn = await auth.signIn(email, password);
        if (!signedIn) {
          final error = ref.read(authControllerProvider).error;
          throw AppException(
            error ??
                'Conta criada, mas não foi possível entrar automaticamente. Entre com seu e-mail e senha.',
          );
        }
        final opened = await openCheckoutUri(uri);
        if (!opened) {
          throw const AppException('Não foi possível abrir o pagamento.');
        }
        if (mounted) setState(() => _submitting = false);
        return;
      }

      final opened = await openCheckoutUri(uri);
      if (!opened) {
        throw const AppException(
          'Não foi possível abrir o navegador para o pagamento.',
        );
      }
      final signedIn = await auth.signIn(email, password);
      if (!mounted) return;
      if (!signedIn) {
        final error = ref.read(authControllerProvider).error;
        throw AppException(
          error ??
              'Conta criada, mas não foi possível entrar automaticamente. Entre com seu e-mail e senha.',
        );
      }
      setState(() => _submitting = false);
    } catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        AppSnackbar.error(
          context,
          error is AppException ? error.message : friendlyError(error),
        );
      }
    }
  }

  Widget _buildTrialConfirmation(BuildContext context) {
    final palette = context.palette;
    final email = _confirmationEmail!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Icon(LucideIcons.mailCheck, size: 48, color: palette.primary),
        const SizedBox(height: 14),
        Text(
          'Confirme seu e-mail',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Se este e-mail ainda não tem conta, enviamos um link de confirmação para $email. '
          'Depois de confirmar, entre no HALMEX para ativar seus 3 dias grátis. '
          'O teste só começa depois da confirmação. '
          'Se você já tem conta, use o botão abaixo para entrar.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        GradientButton(
          label: 'Ir para entrar',
          icon: LucideIcons.logIn,
          expand: true,
          onPressed: () => context.go('/sign-in'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _resendConfirmation,
          child: const Text('Reenviar e-mail de confirmação'),
        ),
        TextButton(
          onPressed: () => setState(() => _confirmationEmail = null),
          child: const Text('Usar outro e-mail'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final plansAsync = ref.watch(plansProvider);
    final queryPlan = GoRouterState.of(context).uri.queryParameters['plano'];
    if (_confirmationEmail != null) {
      return AuthShell(maxWidth: 560, child: _buildTrialConfirmation(context));
    }
    return AuthShell(
      maxWidth: 560,
      child: plansAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppTokens.space8),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Não foi possível carregar os planos',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Tente novamente em instantes.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            GradientButton(
              label: 'Tentar novamente',
              expand: true,
              onPressed: () => ref.invalidate(plansProvider),
            ),
          ],
        ),
        data: (plans) {
          if (!_selectionInitialized) {
            _selectionInitialized = true;
            _trialMode = queryPlan == 'trial';
          }
          if (plans.isEmpty) {
            return Text(
              'Nenhum plano disponível no momento. Fale com o suporte.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            );
          }
          final selected = plans.firstWhere(
            (plan) => plan.slug == (_selectedPlanSlug ?? queryPlan),
            orElse: () => plans.firstWhere(
              (plan) => plan.popular,
              orElse: () => plans.first,
            ),
          );
          if (!_trialMode) _selectedPlanSlug = selected.slug;

          return Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_pendingOrderNsu != null) ...[
                  AppCard(
                    padding: const EdgeInsets.all(AppTokens.space3),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.clock,
                          size: 18,
                          color: context.palette.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Você tem um pagamento em andamento',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Continue para confirmar e criar sua senha.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            final uri = Uri(
                              path: '/signup-return',
                              queryParameters: {
                                'order_nsu': _pendingOrderNsu!,
                                if ((_pendingEmail ?? '').isNotEmpty)
                                  'email': _pendingEmail!,
                              },
                            );
                            context.go(uri.toString());
                          },
                          child: const Text('Continuar'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.space4),
                ],
                Text(
                  _trialMode
                      ? 'Comece seus 3 dias grátis'
                      : 'Assine e crie sua conta',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  _trialMode
                      ? 'Crie sua conta, confirme seu e-mail e libere o HALMEX por 3 dias. Sem cartão e sem cobrança automática.'
                      : 'Crie sua senha, pague via InfinitePay e entre direto no app. Sem renovação automática.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppTokens.space5),
                Text(
                  'Escolha seu plano',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppTokens.space2),
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _TrialOption(
                        selected: _trialMode,
                        onTap: () => setState(() => _trialMode = true),
                      ),
                    ),
                    ...plans.map(
                      (plan) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _PlanOption(
                          plan: plan,
                          selected: !_trialMode && plan.slug == selected.slug,
                          onTap: () => setState(() {
                            _trialMode = false;
                            _selectedPlanSlug = plan.slug;
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space2),
                if (_trialMode)
                  const _TrialSummary()
                else
                  _SelectedPlanSummary(plan: selected),
                const SizedBox(height: AppTokens.space4),
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nome da loja',
                    hintText: 'Ex: MT Briques',
                    prefixIcon: Icon(LucideIcons.store, size: 18),
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.length < 2) return 'Informe o nome da loja.';
                    if (text.length > 80) {
                      return 'Use no máximo 80 caracteres.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppTokens.space4),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'seu@email.com',
                    prefixIcon: Icon(LucideIcons.mail, size: 18),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (email.isEmpty) return 'Informe seu e-mail.';
                    if (!email.contains('@') || !email.contains('.')) {
                      return 'Informe um e-mail válido.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppTokens.space4),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: InputDecoration(
                    labelText: 'Criar senha',
                    hintText: 'Mínimo de 6 caracteres',
                    prefixIcon: const Icon(LucideIcons.lock, size: 18),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword
                          ? 'Mostrar senha'
                          : 'Ocultar senha',
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(
                        _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 18,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Crie uma senha para entrar.';
                    }
                    if (value.length < 6) {
                      return 'A senha precisa ter pelo menos 6 caracteres.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppTokens.space4),
                TextFormField(
                  controller: _confirmController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  onFieldSubmitted: (_) =>
                      _trialMode ? _submitTrial() : _submit(selected),
                  decoration: const InputDecoration(
                    labelText: 'Confirmar senha',
                    prefixIcon: Icon(LucideIcons.lock, size: 18),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Confirme sua senha.';
                    }
                    if (value != _passwordController.text) {
                      return 'As senhas não conferem.';
                    }
                    return null;
                  },
                ),
                if (_trialMode) ...[
                  const SizedBox(height: AppTokens.space5),
                  GradientButton(
                    label: 'Começar teste grátis de 3 dias',
                    icon: LucideIcons.gift,
                    loading: _submitting,
                    expand: true,
                    onPressed: _submitting ? null : _submitTrial,
                  ),
                  const SizedBox(height: AppTokens.space3),
                  Text(
                    'Sem cobrança agora. Confirme seu e-mail para ativar o teste e, ao terminar, escolha um plano para continuar.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ] else ...[
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    'Forma de pagamento',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppTokens.space2),
                  _PaymentOption(
                    icon: LucideIcons.smartphone,
                    title: 'InfinitePay',
                    subtitle: 'Pix e cartão · pagamento rápido e seguro',
                    selected: true,
                    onTap: null,
                  ),
                  const SizedBox(height: AppTokens.space5),
                  GradientButton(
                    label:
                        'Pagar ${Formatters.currency(selected.priceCents)} com InfinitePay',
                    icon: LucideIcons.creditCard,
                    loading: _submitting,
                    expand: true,
                    onPressed: _submitting ? null : () => _submit(selected),
                  ),
                  const SizedBox(height: AppTokens.space3),
                  Text(
                    kIsWeb
                        ? 'Você será levado para o checkout seguro da InfinitePay e volta automaticamente '
                              'já logado assim que o pagamento for confirmado.'
                        : 'Pagamento único do ciclo escolhido. Após a confirmação na InfinitePay, '
                              'você entra automaticamente na sua conta já criada.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: AppTokens.space4),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => context.go('/sign-up-cupom'),
                    icon: const Icon(LucideIcons.gift, size: 17),
                    label: const Text('Tenho um cupom de acesso'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(AppTokens.touchButton),
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Já tem conta?',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    TextButton(
                      onPressed: () => context.go('/sign-in'),
                      child: const Text('Entrar'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppTokens.durationFast,
        curve: AppTokens.curveStandard,
        padding: const EdgeInsets.all(AppTokens.space4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          color: selected ? palette.primarySoft : palette.surfaceAlt,
          border: Border.all(
            color: selected ? palette.primary : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? palette.primary : palette.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              ),
              child: Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : palette.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            Icon(
              selected ? LucideIcons.checkCircle2 : LucideIcons.circle,
              size: 18,
              color: selected ? palette.primary : palette.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _TrialOption extends StatelessWidget {
  const _TrialOption({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          color: selected ? palette.primarySoft : palette.surfaceAlt,
          border: Border.all(
            color: selected ? palette.primary : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? LucideIcons.checkCircle2 : LucideIcons.circle,
              size: 18,
              color: selected ? palette.primary : palette.textMuted,
            ),
            const SizedBox(width: 10),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: palette.primaryGradient,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              ),
              child: const Icon(
                LucideIcons.gift,
                size: 18,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Teste grátis por 3 dias',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const StatusBadge(
                        label: 'GRÁTIS',
                        tone: BadgeTone.success,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sem cartão · confirme o e-mail para liberar',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrialSummary extends StatelessWidget {
  const _TrialSummary();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Incluído no teste grátis',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          const _SummaryLine(
            icon: LucideIcons.gift,
            text: 'Acesso ao HALMEX por 3 dias',
          ),
          const _SummaryLine(
            icon: LucideIcons.shieldCheck,
            text: 'Sem cartão e sem renovação automática',
          ),
          const _SummaryLine(
            icon: LucideIcons.clock,
            text: 'Avisamos quando o teste estiver perto de acabar',
          ),
          const _SummaryLine(
            icon: LucideIcons.creditCard,
            text: 'Ao final, você escolhe o plano para continuar',
          ),
        ],
      ),
    );
  }
}

class _PlanOption extends StatelessWidget {
  const _PlanOption({
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final Plan plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          color: selected ? palette.primarySoft : palette.surfaceAlt,
          border: Border.all(
            color: selected ? palette.primary : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? LucideIcons.checkCircle2 : LucideIcons.circle,
              size: 18,
              color: selected ? palette.primary : palette.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          plan.name,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      if (plan.popular)
                        Text(
                          'Mais popular',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: palette.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  PlanPrice(plan: plan, compact: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedPlanSummary extends StatelessWidget {
  const _SelectedPlanSummary({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Incluído no plano ${plan.name}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          _SummaryLine(
            icon: LucideIcons.users,
            text:
                'Cursos, comunidade e Lista de Fornecedores vendidos à parte no Marketplace',
          ),
          _SummaryLine(
            icon: LucideIcons.radar,
            text:
                '${plan.limits.searches} buscas simultâneas · varredura a cada ${plan.limits.frequencyMinutes} min',
          ),
          _SummaryLine(
            icon: LucideIcons.smartphone,
            text: 'Validador de IMEI: ${plan.limits.imeiPerMonth}/mês',
          ),
          _SummaryLine(
            icon: LucideIcons.sparkles,
            text:
                'IA: ${plan.limits.aiChatPerMonth ?? plan.limits.aiPerMonth} conversas e '
                '${plan.limits.aiAdsPerMonth ?? plan.limits.aiPerMonth} anúncios/mês',
          ),
          _SummaryLine(
            icon: LucideIcons.store,
            text: 'Anúncios no marketplace: ${plan.limits.listings} ativos',
          ),
          if (plan.hasDiscount)
            _SummaryLine(
              icon: LucideIcons.tag,
              text:
                  '${plan.discountPercent}% de desconto: de ${Formatters.currency(plan.compareAtPriceCents!)} '
                  'por ${Formatters.currency(plan.priceCents)} (economize ${Formatters.currency(plan.savingsCents)})',
            ),
          const SizedBox(height: 4),
          Text(
            'Cursos da Academy são vendidos à parte, em compra única, e ficam disponíveis enquanto seu plano estiver ativo.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: context.palette.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
