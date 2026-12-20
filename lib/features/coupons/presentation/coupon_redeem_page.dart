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
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../auth/presentation/auth_shell.dart';

class CouponRedeemPage extends ConsumerStatefulWidget {
  const CouponRedeemPage({super.key});

  @override
  ConsumerState<CouponRedeemPage> createState() => _CouponRedeemPageState();
}

class _CouponRedeemPageState extends ConsumerState<CouponRedeemPage> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final code = _codeController.text.trim().toUpperCase();
    try {
      final repository = ref.read(couponRepositoryProvider);
      if (AppConfig.isDemo || repository == null) {
        throw const AppException(
          'A ativação de cupom exige conexão com o servidor.',
        );
      }
      final result = await repository.redeemCoupon(code: code);
      if (!mounted) return;
      ref.invalidate(subscriptionProvider);
      ref.invalidate(storeProvider);
      ref.invalidate(usageProvider);
      ref.invalidate(plansProvider);
      final expires = result.accessExpiresAt?.toLocal();
      AppSnackbar.success(
        context,
        expires == null
            ? 'Cupom ativado! Acesso liberado.'
            : 'Cupom ativado! Acesso liberado até ${Formatters.dateTime(expires)}.',
      );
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

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
    if (mounted) context.go('/sign-in');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AuthShell(
      maxWidth: 480,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: palette.primaryGradient,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.gift,
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Tenho outro cupom',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Informe um novo código promocional para liberar seu acesso ao Halmex.',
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
              controller: _codeController,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              autofocus: true,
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
              label: 'Ativar cupom',
              icon: LucideIcons.checkCircle2,
              loading: _submitting,
              expand: true,
              onPressed: _submitting ? null : _submit,
            ),
            const SizedBox(height: AppTokens.space4),
            OutlinedButton.icon(
              onPressed: () => context.go('/assinatura'),
              icon: const Icon(LucideIcons.creditCard, size: 17),
              label: const Text('Conhecer os planos e assinar'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: _signOut, child: const Text('Sair')),
          ],
        ),
      ),
    );
  }
}
