import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/gradient_button.dart';
import 'auth_shell.dart';

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _canResendConfirmation = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _canResendConfirmation = false);
    final ok = await ref
        .read(authControllerProvider.notifier)
        .signIn(_emailController.text, _passwordController.text);
    if (!mounted) return;
    if (ok) {
      final from = GoRouterState.of(context).uri.queryParameters['from'];
      if (from != null &&
          from.startsWith('/') &&
          !from.startsWith('//') &&
          !from.startsWith('/sign-in')) {
        context.go(from);
      } else {
        context.go('/');
      }
    } else {
      final error = ref.read(authControllerProvider).error;
      if (error != null) {
        AppSnackbar.error(context, error);
        if (error == 'Confirme seu e-mail antes de entrar.') {
          setState(() => _canResendConfirmation = true);
        }
      }
    }
  }

  Future<void> _resendConfirmation() async {
    final ok = await ref
        .read(authControllerProvider.notifier)
        .resendConfirmation(_emailController.text);
    if (!mounted) return;
    if (ok) {
      setState(() => _canResendConfirmation = false);
      AppSnackbar.success(
        context,
        'E-mail de confirmação reenviado. Verifique sua caixa de entrada.',
      );
      return;
    }
    final error = ref.read(authControllerProvider).error;
    if (error != null) AppSnackbar.error(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return AuthShell(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Entrar no HALMEX',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Use o e-mail da sua conta para acessar o HALMEX.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTokens.space6),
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
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Senha',
                hintText: '••••••••',
                prefixIcon: const Icon(LucideIcons.lock, size: 18),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Mostrar senha' : 'Ocultar senha',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                    size: 18,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Informe sua senha.';
                if (value.length < 6) {
                  return 'A senha precisa ter pelo menos 6 caracteres.';
                }
                return null;
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.go('/forgot-password'),
                child: const Text('Esqueceu sua senha?'),
              ),
            ),
            const SizedBox(height: AppTokens.space2),
            GradientButton(
              label: 'Entrar',
              loading: auth.loading,
              expand: true,
              onPressed: _submit,
            ),
            if (_canResendConfirmation) ...[
              const SizedBox(height: AppTokens.space2),
              TextButton.icon(
                onPressed: auth.loading ? null : _resendConfirmation,
                icon: const Icon(LucideIcons.mail, size: 16),
                label: const Text('Reenviar e-mail de confirmação'),
              ),
            ],
            const SizedBox(height: AppTokens.space4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Não tem conta?',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                TextButton(
                  onPressed: () => context.go('/sign-up'),
                  child: const Text('Cadastre-se'),
                ),
              ],
            ),
            if (AppConfig.isDemo)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.palette.infoSoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(
                    color: context.palette.info.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  'Modo demonstração: qualquer e-mail e senha entram no ambiente local.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 10,
                    color: context.palette.info,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
