import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/providers/coupon_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/gradient_button.dart';
import 'auth_shell.dart';

class CouponSignUpPage extends ConsumerStatefulWidget {
  const CouponSignUpPage({super.key});

  @override
  ConsumerState<CouponSignUpPage> createState() => _CouponSignUpPageState();
}

class _CouponSignUpPageState extends ConsumerState<CouponSignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _storeController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _codeController = TextEditingController();

  bool _obscure = true;
  bool _submitting = false;
  String? _error;
  String? _confirmationEmail;

  @override
  void dispose() {
    _nameController.dispose();
    _storeController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Crie uma senha para continuar.';
    if (password.length < 8) return 'Use pelo menos 8 caracteres.';
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Use letras e números na senha.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final name = _nameController.text.trim();
    final storeName = _storeController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final code = _codeController.text.trim().toUpperCase();

    try {
      final repository = ref.read(couponRepositoryProvider);
      if (!AppConfig.isDemo && repository != null) {
        final precheck = await repository.precheck(code: code, email: email);
        if (!mounted) return;
        if (!precheck.valid) {
          throw AppException(
            precheck.message.isNotEmpty
                ? precheck.message
                : 'Cupom inválido ou indisponível.',
          );
        }
        if (!precheck.emailAvailable) {
          throw const AppException(
            'Este e-mail já está cadastrado. Entre para acessar sua conta.',
          );
        }
      }

      final result = await ref
          .read(authControllerProvider.notifier)
          .signUpWithCoupon(
            name: name,
            storeName: storeName,
            email: email,
            password: password,
            couponCode: code,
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
      setState(() {
        _submitting = false;
        _error = error is AppException ? error.message : friendlyError(error);
      });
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

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      maxWidth: 560,
      child: _confirmationEmail != null
          ? _buildConfirmation(context)
          : _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    final palette = context.palette;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Icon(LucideIcons.gift, color: palette.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Cadastro com cupom',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Crie sua loja gratuitamente',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Utilize seu cupom para começar a experimentar o Halmex sem realizar pagamento agora.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(AppTokens.space3),
              decoration: BoxDecoration(
                color: palette.dangerSoft,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(
                  color: palette.danger.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    LucideIcons.alertTriangle,
                    size: 18,
                    color: palette.danger,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space4),
          ],
          TextFormField(
            controller: _nameController,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
              labelText: 'Nome completo',
              prefixIcon: Icon(LucideIcons.user, size: 18),
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.length < 2) return 'Informe seu nome completo.';
              if (text.length > 120) return 'Use no máximo 120 caracteres.';
              return null;
            },
          ),
          const SizedBox(height: AppTokens.space4),
          TextFormField(
            controller: _storeController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Nome da loja',
              hintText: 'Ex: MT Briques',
              prefixIcon: Icon(LucideIcons.store, size: 18),
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.length < 2) return 'Informe o nome da loja.';
              if (text.length > 80) return 'Use no máximo 80 caracteres.';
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
              if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                return 'Informe um e-mail válido.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppTokens.space4),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscure,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: 'Senha',
              hintText: 'Mínimo de 8 caracteres, com letras e números',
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
            validator: _validatePassword,
          ),
          const SizedBox(height: AppTokens.space4),
          TextFormField(
            controller: _confirmController,
            obscureText: _obscure,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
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
          const SizedBox(height: AppTokens.space4),
          TextFormField(
            controller: _codeController,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitting ? null : _submit(),
            decoration: const InputDecoration(
              labelText: 'Código do cupom',
              hintText: 'Ex: HALMEX3DIAS',
              prefixIcon: Icon(LucideIcons.tag, size: 18),
            ),
            validator: (value) {
              final code = (value ?? '').trim().toUpperCase();
              if (code.isEmpty) return 'Informe o código do cupom.';
              if (code.length < 4 || code.length > 32) {
                return 'O código deve ter entre 4 e 32 caracteres.';
              }
              if (!RegExp(r'^[A-Z0-9_-]+$').hasMatch(code)) {
                return 'Use apenas letras, números, hífen ou underscore.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppTokens.space5),
          GradientButton(
            label: 'Criar minha conta com cupom',
            icon: LucideIcons.gift,
            loading: _submitting,
            expand: true,
            onPressed: _submitting ? null : _submit,
          ),
          const SizedBox(height: AppTokens.space3),
          Text(
            'O período gratuito começa assim que o cupom for ativado. O e-mail da conta precisa ser confirmado antes do primeiro acesso.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppTokens.space4),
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
          TextButton(
            onPressed: () => context.go('/sign-up'),
            child: const Text('Voltar para os planos'),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmation(BuildContext context) {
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
          'Enviamos um link de confirmação para $email. '
          'Depois de confirmar, entre no Halmex para ativar sua loja com o cupom. '
          'O cupom só é consumido quando a ativação for concluída.',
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
}
