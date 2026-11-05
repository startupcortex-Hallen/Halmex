import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/gradient_button.dart';
import 'auth_shell.dart';

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authControllerProvider.notifier).resetPassword(_emailController.text);
    if (!mounted) return;
    if (ok) {
      AppSnackbar.success(context, 'Se o e-mail existir, enviaremos o link de recuperação.');
      context.go('/sign-in');
    } else {
      final error = ref.read(authControllerProvider).error;
      if (error != null) AppSnackbar.error(context, error);
    }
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
            Text(
              'Recuperar senha',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Informe seu e-mail e enviaremos um link para redefinir sua senha.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: AppTokens.space6),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Email',
                hintText: 'seu@email.com',
                prefixIcon: Icon(LucideIcons.mail, size: 18),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return 'Informe seu e-mail.';
                if (!value.contains('@')) return 'Informe um e-mail válido.';
                return null;
              },
            ),
            const SizedBox(height: AppTokens.space5),
            GradientButton(
              label: 'Enviar link',
              loading: auth.loading,
              expand: true,
              onPressed: _submit,
            ),
            const SizedBox(height: AppTokens.space4),
            Center(
              child: TextButton.icon(
                onPressed: () => context.go('/sign-in'),
                icon: const Icon(LucideIcons.arrowLeft, size: 16),
                label: const Text('Voltar para login'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
