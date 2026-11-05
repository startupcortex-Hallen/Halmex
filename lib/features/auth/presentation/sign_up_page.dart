import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/gradient_button.dart';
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
  bool _obscure = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authControllerProvider.notifier).signUp(
          _nameController.text,
          _emailController.text,
          _passwordController.text,
        );
    if (!mounted) return;
    if (ok) {
      context.go('/');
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
              'Comece grátis no BriquePRO',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              '3 dias grátis · sem cartão. Crie sua loja e organize suas vendas.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: AppTokens.space6),
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nome da loja',
                hintText: 'Ex: MT Briques',
                prefixIcon: Icon(LucideIcons.store, size: 18),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return 'Informe o nome da loja.';
                return null;
              },
            ),
            const SizedBox(height: AppTokens.space4),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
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
            const SizedBox(height: AppTokens.space4),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Senha',
                hintText: 'Mínimo de 6 caracteres',
                prefixIcon: const Icon(LucideIcons.lock, size: 18),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Mostrar senha' : 'Ocultar senha',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff, size: 18),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Crie uma senha.';
                if (value.length < 6) return 'A senha precisa ter pelo menos 6 caracteres.';
                return null;
              },
            ),
            const SizedBox(height: AppTokens.space5),
            GradientButton(
              label: 'Criar conta grátis',
              loading: auth.loading,
              expand: true,
              onPressed: _submit,
            ),
            const SizedBox(height: AppTokens.space4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Já tem conta?', style: Theme.of(context).textTheme.bodySmall),
                TextButton(
                  onPressed: () => context.go('/sign-in'),
                  child: const Text('Entrar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
