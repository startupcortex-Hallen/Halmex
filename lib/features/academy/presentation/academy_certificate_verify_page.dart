import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_scaffold.dart';
import 'academy_certificate_widgets.dart';

class AcademyCertificateVerifyPage extends ConsumerWidget {
  const AcademyCertificateVerifyPage({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(academyCertificateVerifyProvider(code));
    return Scaffold(
      body: SafeArea(
        child: PageScaffold(
          maxWidth: 900,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppLogo(height: 32),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => context.go('/'),
                    icon: const Icon(LucideIcons.arrowRight, size: 15),
                    label: const Text('Acessar o app'),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space6),
              Text(
                'Verificação de certificado',
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Confira a autenticidade de um certificado emitido pela HALMEX Academy.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppTokens.space5),
              result.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppTokens.space10),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => AppCard(
                  child: EmptyState(
                    icon: LucideIcons.alertTriangle,
                    title: 'Não foi possível verificar',
                    message: error.toString(),
                    actionLabel: 'Tentar novamente',
                    onAction: () =>
                        ref.invalidate(academyCertificateVerifyProvider(code)),
                  ),
                ),
                data: (verification) {
                  if (!verification.valid) {
                    return AppCard(
                      child: EmptyState(
                        icon: LucideIcons.xCircle,
                        title: 'Certificado inválido ou revogado',
                        message:
                            'O código $code não corresponde a um certificado válido. '
                            'Confira se digitou corretamente.',
                        actionLabel: 'Voltar ao app',
                        onAction: () => context.go('/'),
                      ),
                    );
                  }
                  final certificate = AcademyCertificate(
                    id: '',
                    code: verification.code ?? code,
                    studentName: verification.studentName ?? 'Aluno',
                    courseTitle: verification.courseTitle ?? 'Curso',
                    workloadMinutes: verification.workloadMinutes,
                    issuedAt: verification.issuedAt,
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AcademyCertificateCard(certificate: certificate),
                      const SizedBox(height: AppTokens.space5),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            color: context.palette.success,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Este certificado foi emitido e validado pelo backend da Academy.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          GradientButton(
                            label: 'Conhecer a Academy',
                            icon: LucideIcons.graduationCap,
                            onPressed: () => context.go('/cursos'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
