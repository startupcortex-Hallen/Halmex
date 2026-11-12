import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/status_badge.dart';
import 'academy_actions.dart';
import 'academy_widgets.dart';

class AcademyCheckoutPage extends ConsumerStatefulWidget {
  const AcademyCheckoutPage({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<AcademyCheckoutPage> createState() =>
      _AcademyCheckoutPageState();
}

class _AcademyCheckoutPageState extends ConsumerState<AcademyCheckoutPage> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(academyCourseDetailProvider(widget.slug));
    return detailAsync.when(
      loading: () =>
          const PageScaffold(child: Center(child: CircularProgressIndicator())),
      error: (error, _) => PageScaffold(
        child: EmptyState(
          icon: LucideIcons.alertTriangle,
          title: 'Checkout indisponível',
          message: error.toString(),
          actionLabel: 'Voltar',
          onAction: () => context.go('/cursos/catalogo'),
        ),
      ),
      data: (detail) => _build(context, detail),
    );
  }

  Widget _build(BuildContext context, AcademyCourseDetail detail) {
    final course = detail.course;
    if (detail.hasAccess) {
      return PageScaffold(
        child: EmptyState(
          icon: LucideIcons.checkCircle2,
          title: 'Você já tem acesso',
          message: 'Este curso já está liberado na sua conta.',
          actionLabel: 'Abrir curso',
          onAction: () => context.go('/cursos/${course.slug}/player'),
        ),
      );
    }

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Checkout',
            subtitle: course.title,
            breadcrumb: TextButton.icon(
              onPressed: () => context.go('/cursos/curso/${course.slug}'),
              icon: const Icon(LucideIcons.arrowLeft, size: 16),
              label: const Text('Detalhes do curso'),
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 860;
              final summary = _Summary(detail: detail);
              final payment = _PaymentPanel(
                course: course,
                loading: _loading,
                onConfirm: () => _confirm(course),
              );
              if (!wide) {
                return Column(
                  children: [
                    summary,
                    const SizedBox(height: AppTokens.space4),
                    payment,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: summary),
                  const SizedBox(width: AppTokens.space5),
                  SizedBox(width: 380, child: payment),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirm(AcademyCourse course) async {
    setState(() => _loading = true);
    try {
      final result = await ref
          .read(academyRepositoryProvider)
          .checkout(course.id);
      academyRefreshStudentData(ref, slug: course.slug);
      if (!mounted) return;
      setState(() => _loading = false);
      final lessonId = result.enrollment.nextLessonId;
      final accessCourse = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Row(
            children: [
              Icon(LucideIcons.checkCircle2, color: context.palette.success),
              const SizedBox(width: 8),
              const Expanded(child: Text('Matrícula liberada')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (result.demo) ...[
                const AcademyDemoBadge(label: 'Pagamento 100% simulado'),
                const SizedBox(height: 12),
                Text(
                  'Pedido de teste criado. Nenhum valor foi cobrado.',
                  style: Theme.of(dialogContext).textTheme.bodyMedium,
                ),
                if (result.order != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Pedido: ${result.order!['provider_order_id'] ?? result.order!['id']}',
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                  Text(
                    'Status: ${result.order!['status']}',
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                ],
              ] else ...[
                Text(
                  'Sua matrícula foi criada e o curso está liberado.',
                  style: Theme.of(dialogContext).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'A liberação foi feita pelo backend, com preço validado no servidor.',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Ver meus cursos'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(LucideIcons.play, size: 16),
              label: const Text('Acessar curso'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (accessCourse == true) {
        context.go(
          '/cursos/${course.slug}/player${lessonId == null ? '' : '?lesson=$lessonId'}',
        );
      } else {
        context.go('/cursos/meus');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      AppSnackbar.error(context, error.toString());
    }
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.detail});

  final AcademyCourseDetail detail;

  @override
  Widget build(BuildContext context) {
    final course = detail.course;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AcademyCover(
            url: course.coverUrl,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          ),
          const SizedBox(height: AppTokens.space4),
          Text(course.title, style: Theme.of(context).textTheme.headlineSmall),
          if (course.subtitle.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              course.subtitle,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: AppTokens.space4),
          _row(context, 'Instrutor', course.instructorName),
          _row(
            context,
            'Carga horária',
            academyFormatWorkload(course.workloadMinutes),
          ),
          _row(
            context,
            'Aulas',
            '${course.lessonsCount} em ${course.modulesCount} módulos',
          ),
          _row(context, 'Nível', academyLevelLabel(course.level)),
          _row(
            context,
            'Certificado',
            course.certificateEnabled ? 'Incluído' : 'Não incluído',
          ),
          const SizedBox(height: AppTokens.space4),
          const Divider(),
          const SizedBox(height: AppTokens.space3),
          Text(
            'O que você recebe',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppTokens.space2),
          const _Benefit(
            icon: LucideIcons.playCircle,
            text: 'Acesso ao player com retomada e velocidade',
          ),
          const _Benefit(
            icon: LucideIcons.fileText,
            text: 'Materiais complementares das aulas',
          ),
          const _Benefit(
            icon: LucideIcons.smartphone,
            text: 'Assista no celular ou computador',
          ),
          if (course.certificateEnabled)
            const _Benefit(
              icon: LucideIcons.award,
              text: 'Certificado digital verificável',
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: context.palette.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _PaymentPanel extends StatelessWidget {
  const _PaymentPanel({
    required this.course,
    required this.loading,
    required this.onConfirm,
  });

  final AcademyCourse course;
  final bool loading;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AcademyDemoBadge(),
          const SizedBox(height: AppTokens.space4),
          Text(
            'Demonstração de checkout',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Esta versão usa PAYMENT_MODE=simulation. O backend cria um pedido de teste e libera a matrícula. '
            'Nenhum dado de cartão é solicitado e nenhum valor é cobrado.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.5),
          ),
          const SizedBox(height: AppTokens.space5),
          Container(
            padding: const EdgeInsets.all(AppTokens.space4),
            decoration: BoxDecoration(
              color: palette.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.currency(course.priceCents),
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const StatusBadge(
                  label: 'SIMULADO',
                  tone: BadgeTone.warning,
                  compact: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          GradientButton(
            label: 'Confirmar pagamento simulado',
            icon: LucideIcons.shieldCheck,
            expand: true,
            loading: loading,
            onPressed: loading ? null : onConfirm,
          ),
          const SizedBox(height: AppTokens.space3),
          Row(
            children: [
              Icon(LucideIcons.lock, size: 13, color: palette.success),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Preço validado no backend. O cliente não pode alterar valores nem criar matrículas diretamente.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space3),
          TextButton.icon(
            onPressed: () => context.go('/cursos/curso/${course.slug}'),
            icon: const Icon(LucideIcons.arrowLeft, size: 15),
            label: const Text('Voltar aos detalhes'),
          ),
        ],
      ),
    );
  }
}
