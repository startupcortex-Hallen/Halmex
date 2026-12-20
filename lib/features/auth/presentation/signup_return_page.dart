import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/checkout_session.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../core/utils/checkout_navigation.dart';
import 'auth_shell.dart';

class SignupReturnPage extends ConsumerStatefulWidget {
  const SignupReturnPage({super.key});

  @override
  ConsumerState<SignupReturnPage> createState() => _SignupReturnPageState();
}

class _SignupReturnPageState extends ConsumerState<SignupReturnPage> {
  String? _orderNsu;
  String? _transactionNsu;
  String? _slug;
  String? _email;
  String? _passwordToken;

  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _savingPassword = false;
  String? _passwordError;

  bool _initialized = false;
  bool _checking = false;
  bool _redirecting = false;
  bool _loading = true;
  String? _error;
  SignupCheckoutVerification? _verification;
  Timer? _pollTimer;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _savePassword() async {
    final password = _passwordController.text;
    if (password.length < 6) {
      setState(() => _passwordError = 'Use pelo menos 6 caracteres.');
      return;
    }
    if (password != _confirmController.text) {
      setState(() => _passwordError = 'As senhas não conferem.');
      return;
    }
    final orderNsu = _orderNsu ?? '';
    if (orderNsu.isEmpty) {
      setState(() => _passwordError = 'Pedido de pagamento não encontrado.');
      return;
    }
    final repository = ref.read(paymentRepositoryProvider);
    if (repository == null) {
      setState(() => _passwordError = 'Servidor indisponível no momento.');
      return;
    }

    setState(() {
      _savingPassword = true;
      _passwordError = null;
    });
    try {
      final email = await repository.setSignupPassword(
        orderNsu: orderNsu,
        password: password,
        passwordToken: _passwordToken,
      );
      await _clearPending();
      final signedIn = await ref
          .read(authControllerProvider.notifier)
          .signIn(email, password);
      if (!mounted) return;
      if (signedIn) {
        context.go('/');
        return;
      }
      final authError = ref.read(authControllerProvider).error;
      setState(() {
        _savingPassword = false;
        _passwordError =
            authError ?? 'Senha salva, mas não foi possível entrar automaticamente. Entre com seu e-mail e senha.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingPassword = false;
        _passwordError = error is AppException
            ? error.message
            : friendlyError(error);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final params = GoRouterState.of(context).uri.queryParameters;
    final orderNsu = params['order_nsu']?.trim();
    _orderNsu = (orderNsu != null && orderNsu.isNotEmpty)
        ? orderNsu
        : params['external_reference']?.trim();
    _transactionNsu = params['transaction_nsu']?.trim();
    _slug = params['slug']?.trim();
    _email = params['email']?.trim();
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      _passwordToken =
          prefs.getString(pendingSignupPasswordTokenKey)?.trim();
    } catch (_) {
      // Token indisponivel: pedidos legados seguem sem token.
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _verify();
    });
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
  }

  Future<void> _verify() async {
    if (_checking) return;
    final orderNsu = _orderNsu ?? '';
    if (orderNsu.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Pedido de pagamento não encontrado.';
        });
      }
      return;
    }
    final repository = ref.read(paymentRepositoryProvider);
    if (repository == null || AppConfig.isDemo) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Verificação indisponível no modo demonstração.';
        });
      }
      return;
    }

    _checking = true;
    try {
      final verification = await repository.verifySignupCheckout(
        orderNsu: orderNsu,
        transactionNsu: _transactionNsu,
        slug: _slug,
      );
      if (!mounted) return;
      final needsPassword =
          verification.completed &&
          (verification.purchaseType ?? 'signup') == 'signup' &&
          !verification.passwordSet;
      setState(() {
        _verification = verification;
        _error = null;
        _loading = false;
      });
      if (verification.failed ||
          (verification.completed && !needsPassword)) {
        await _clearPending();
      }
      if (verification.completed || verification.failed) {
        _pollTimer?.cancel();
        _pollTimer = null;
      } else if (verification.pending && _pollTimer == null) {
        _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
          if (mounted) _verify();
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is AppException ? error.message : friendlyError(error);
      });
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final verification = _verification;
    if (!_redirecting &&
        verification != null &&
        verification.completed &&
        auth.isAuthenticated) {
      _redirecting = true;
      final target = (verification.purchaseType ?? 'signup') == 'course'
          ? '/cursos/meus'
          : '/';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(target);
      });
    }
    if (_redirecting) {
      return AuthShell(
        maxWidth: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 18),
            Text(
              'Pagamento confirmado! Entrando na sua conta...',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      );
    }
    return AuthShell(maxWidth: 520, child: _buildContent(context));
  }

  Widget _buildContent(BuildContext context) {
    final palette = context.palette;
    if (_loading) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 18),
          Text(
            'Confirmando seu pagamento...',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Estamos consultando a InfinitePay e liberando sua conta.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
    }

    final verification = _verification;
    if (_error != null && verification == null) {
      return _StatusPanel(
        icon: LucideIcons.alertTriangle,
        color: palette.warning,
        title: 'Não foi possível confirmar agora',
        message: _error!,
        actions: [
          GradientButton(
            label: 'Voltar ao início',
            expand: true,
            onPressed: () => context.go('/sign-in'),
          ),
        ],
      );
    }

    if (verification == null) {
      return _StatusPanel(
        icon: LucideIcons.alertTriangle,
        color: palette.warning,
        title: 'Pedido não encontrado',
        message: 'Não localizamos os dados deste pagamento.',
        actions: [
          GradientButton(
            label: 'Escolher um plano',
            expand: true,
            onPressed: () => context.go('/sign-up'),
          ),
        ],
      );
    }

    if (verification.completed) {
      final purchaseType = verification.purchaseType ?? 'signup';
      final isSignup = purchaseType == 'signup';
      final isCourse = purchaseType == 'course';

      if (isSignup && !verification.passwordSet && (_orderNsu ?? '').isNotEmpty) {
        return _buildPasswordSetup(context, palette);
      }

      final title = isSignup
          ? (verification.passwordSet ? 'Conta pronta!' : 'Pagamento confirmado!')
          : isCourse
          ? 'Curso liberado!'
          : 'Plano atualizado!';
      final message = isSignup
          ? (verification.passwordSet
                ? 'Sua conta já está criada. Entre com seu e-mail e a senha que você definiu.'
                : 'Sua conta foi criada e o plano já está ativo. Entre com seu e-mail ou use '
                      '"Esqueci minha senha" caso ainda não tenha definido uma senha.')
          : isCourse
          ? 'Pagamento confirmado e matrícula liberada. O curso fica disponível enquanto '
                'seu plano HALMEX estiver ativo.'
          : 'Pagamento confirmado e seu plano foi atualizado com sucesso.';
      final actionLabel = isSignup
          ? 'Ir para entrar'
          : isCourse
          ? 'Ver meus cursos'
          : 'Ver meu plano';
      final actionIcon = isSignup
          ? LucideIcons.logIn
          : isCourse
          ? LucideIcons.graduationCap
          : LucideIcons.creditCard;
      final actionRoute = isSignup
          ? '/sign-in'
          : isCourse
          ? '/cursos/meus'
          : '/assinatura';

      return _StatusPanel(
        icon: LucideIcons.checkCircle2,
        color: palette.success,
        title: title,
        message: message,
        actions: [
          GradientButton(
            label: actionLabel,
            icon: actionIcon,
            expand: true,
            onPressed: () => context.go(actionRoute),
          ),
        ],
      );
    }

    if (verification.failed) {
      return _StatusPanel(
        icon: LucideIcons.xCircle,
        color: palette.danger,
        title: 'Pagamento não concluído',
        message: verification.status == 'refunded'
            ? 'Este pagamento foi estornado.'
            : 'O pagamento não foi aprovado ou o link expirou. Você pode tentar novamente.',
        actions: [
          GradientButton(
            label: 'Tentar novamente',
            expand: true,
            onPressed: () => context.go('/sign-up'),
          ),
          TextButton(
            onPressed: () => context.go('/sign-in'),
            child: const Text('Já tenho conta'),
          ),
        ],
      );
    }

    final waitingType = verification.purchaseType ?? 'signup';
    final waitingMessage = waitingType == 'signup'
        ? 'Assim que a InfinitePay confirmar o pagamento, sua conta será liberada '
              'e você vai criar sua senha para entrar. Estamos verificando automaticamente.'
        : 'Assim que a InfinitePay confirmar o pagamento, seu acesso será atualizado '
              'automaticamente. Estamos verificando para você.';
    return _StatusPanel(
      icon: LucideIcons.clock,
      color: palette.warning,
      title: 'Aguardando confirmação',
      message: waitingMessage,
      extra: _error != null
          ? Text(
              _error!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.warning,
              ),
            )
          : VerificationSummary(
              orderNsu: _orderNsu ?? '',
              email: _email ?? verification.emailMasked,
            ),
      actions: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
        GradientButton(
          label: 'Verificar novamente',
          icon: LucideIcons.refreshCw,
          expand: true,
          loading: _checking,
          onPressed: _checking ? null : _verify,
        ),
        TextButton(
          onPressed: () => context.go('/sign-in'),
          child: const Text('Ir para entrar'),
        ),
      ],
    );
  }

  Widget _buildPasswordSetup(BuildContext context, AppPalette palette) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(LucideIcons.checkCircle2, size: 46, color: palette.success),
        const SizedBox(height: 12),
        Text(
          'Pagamento confirmado!',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Sua conta e seu plano já estão ativos. Crie uma senha agora para entrar no HALMEX.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Criar senha',
            hintText: 'Mínimo de 6 caracteres',
            prefixIcon: const Icon(LucideIcons.lock, size: 18),
            suffixIcon: IconButton(
              tooltip: _obscurePassword ? 'Mostrar senha' : 'Ocultar senha',
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                size: 18,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _confirmController,
          obscureText: _obscurePassword,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _savingPassword ? null : _savePassword(),
          decoration: const InputDecoration(
            labelText: 'Confirmar senha',
            prefixIcon: Icon(LucideIcons.lock, size: 18),
          ),
        ),
        if (_passwordError != null) ...[
          const SizedBox(height: 12),
          Text(
            _passwordError!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.danger,
            ),
          ),
        ],
        const SizedBox(height: 18),
        GradientButton(
          label: 'Salvar senha e entrar',
          icon: LucideIcons.logIn,
          expand: true,
          loading: _savingPassword,
          onPressed: _savingPassword ? null : _savePassword,
        ),
        TextButton(
          onPressed: () => context.go('/sign-in'),
          child: const Text('Ir para entrar'),
        ),
      ],
    );
  }
}

class VerificationSummary extends StatelessWidget {
  const VerificationSummary({
    super.key,
    required this.orderNsu,
    this.email,
  });

  final String orderNsu;
  final String? email;

  @override
  Widget build(BuildContext context) {
    if (orderNsu.trim().isEmpty && (email?.trim().isEmpty ?? true)) {
      return const SizedBox.shrink();
    }
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (orderNsu.trim().isNotEmpty)
            Text(
              'Pedido: $orderNsu',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (email != null && email!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'E-mail: ${email!.trim()}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    this.extra,
    this.actions = const [],
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final Widget? extra;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, size: 46, color: color),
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
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (extra != null) ...[
          const SizedBox(height: 14),
          extra!,
        ],
        const SizedBox(height: 18),
        ...actions,
      ],
    );
  }
}
