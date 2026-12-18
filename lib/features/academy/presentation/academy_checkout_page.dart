import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/checkout_navigation.dart';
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

    final paidCourse = !course.isFree && course.priceCents > 0;
    if (paidCourse && !detail.hasActivePlan) {
      return PageScaffold(
        child: EmptyState(
          icon: LucideIcons.lock,
          title: 'Plano inativo',
          message:
              'Os cursos da Academy são compra única e não recorrente, e ficam disponíveis '
              'enquanto seu plano HALMEX estiver ativo. Ative ou renove seu plano para continuar.',
          actionLabel: 'Ver meu plano',
          onAction: () => context.go('/assinatura'),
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
              final hasPaymentRepository =
                  ref.watch(paymentRepositoryProvider) != null;
              final payment = _PaymentPanel(
                course: course,
                loading: _loading,
                paidCourse: paidCourse,
                hasPaymentRepository: hasPaymentRepository,
                onConfirmInfinitePay: () => _startInfinitePay(course),
                onConfirmDemo: () => _confirm(course),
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

  Future<void> _startInfinitePay(AcademyCourse course) async {
    final repository = ref.read(paymentRepositoryProvider);
    if (repository == null) {
      AppSnackbar.info(context, 'Pagamento indisponível no modo demonstração.');
      return;
    }
    setState(() => _loading = true);
    var loadingOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _CheckoutLoadingDialog(),
    );

    try {
      final session = await repository.createInfinitepayCourseCheckout(
        courseId: course.id,
      );
      final uri = Uri.tryParse(session.checkoutUrl);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw const AppException('Link de checkout indisponível.');
      }
      if (kIsWeb) {
        if (loadingOpen && mounted) {
          Navigator.of(context, rootNavigator: true).pop();
          loadingOpen = false;
        }
        if (mounted) setState(() => _loading = false);
        final opened = await openCheckoutUri(uri);
        if (!opened) {
          throw const AppException('Não foi possível abrir o pagamento.');
        }
        return;
      }
      final opened = await openCheckoutUri(uri);
      if (!opened) {
        throw const AppException(
          'Não foi possível abrir o navegador para o pagamento.',
        );
      }

      if (loadingOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        loadingOpen = false;
      }
      if (!mounted) return;
      setState(() => _loading = false);

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Pagamento aberto no navegador'),
          content: const Text(
            'Finalize o pagamento na InfinitePay (Pix ou cartão). Ao voltar, '
            'toque em "Verificar pagamento" para liberar o curso.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Fechar'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await _verifyInfinitePay(course, session.orderNsu);
              },
              child: const Text('Verificar pagamento'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (loadingOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        loadingOpen = false;
      }
      if (mounted) {
        setState(() => _loading = false);
        AppSnackbar.error(context, friendlyError(error));
      }
    } finally {
      if (loadingOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
  }

  Future<void> _verifyInfinitePay(AcademyCourse course, String orderNsu) async {
    final repository = ref.read(paymentRepositoryProvider);
    if (repository == null) return;
    try {
      AppSnackbar.info(context, 'Consultando o pagamento...');
      final verification = await repository.verifySignupCheckout(
        orderNsu: orderNsu,
      );
      academyRefreshStudentData(ref, slug: course.slug);
      if (!mounted) return;
      if (verification.completed) {
        AppSnackbar.success(context, 'Pagamento aprovado! Curso liberado.');
      } else if (verification.failed) {
        AppSnackbar.error(
          context,
          'O pagamento não foi aprovado. Tente novamente com outro método.',
        );
      } else {
        AppSnackbar.info(
          context,
          'A InfinitePay ainda não confirmou o pagamento. '
          'Aguarde alguns instantes e verifique novamente.',
        );
      }
    } catch (error) {
      if (mounted) AppSnackbar.error(context, friendlyError(error));
    }
  }

}

class _CheckoutLoadingDialog extends StatelessWidget {
  const _CheckoutLoadingDialog();

  @override
  Widget build(BuildContext context) {
    return const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('Preparando o checkout seguro...')),
          ],
        ),
      ),
    );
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
    required this.paidCourse,
    required this.hasPaymentRepository,
    required this.onConfirmInfinitePay,
    required this.onConfirmDemo,
  });

  final AcademyCourse course;
  final bool loading;
  final bool paidCourse;
  final bool hasPaymentRepository;
  final VoidCallback onConfirmInfinitePay;
  final VoidCallback onConfirmDemo;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final onlinePayment = paidCourse && hasPaymentRepository;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onlinePayment)
            const StatusBadge(
              label: 'PAGAMENTO ÚNICO',
              tone: BadgeTone.info,
              compact: true,
            )
          else
            const AcademyDemoBadge(),
          const SizedBox(height: AppTokens.space4),
          Text(
            onlinePayment
                ? 'Pagamento'
                : course.isFree
                ? 'Acesso gratuito'
                : 'Demonstração de checkout',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            onlinePayment
                ? 'Compra única e não recorrente. Pague com Pix ou cartão pela InfinitePay. '
                      'O curso fica disponível enquanto seu plano HALMEX estiver ativo.'
                : course.isFree
                ? 'Este curso é gratuito. A matrícula é criada pelo backend.'
                : 'Esta versão usa PAYMENT_MODE=simulation. O backend cria um pedido de teste e libera a matrícula. '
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
                        paidCourse ? 'Total (compra única)' : 'Total',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        course.isFree
                            ? 'Grátis'
                            : Formatters.currency(course.priceCents),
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
                StatusBadge(
                  label: onlinePayment
                      ? 'NÃO RECORRENTE'
                      : course.isFree
                      ? 'GRÁTIS'
                      : 'SIMULADO',
                  tone: onlinePayment || course.isFree
                      ? BadgeTone.info
                      : BadgeTone.warning,
                  compact: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          if (onlinePayment) ...[
            GradientButton(
              label: 'Pagar com InfinitePay',
              icon: LucideIcons.creditCard,
              expand: true,
              loading: loading,
              onPressed: loading ? null : onConfirmInfinitePay,
            ),
            const SizedBox(height: 8),
            Text(
              'Pagamento seguro via InfinitePay — Pix e cartão.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ] else
            GradientButton(
              label: course.isFree
                  ? 'Matricular grátis'
                  : 'Confirmar pagamento simulado',
              icon: course.isFree
                  ? LucideIcons.graduationCap
                  : LucideIcons.shieldCheck,
              expand: true,
              loading: loading,
              onPressed: loading ? null : onConfirmDemo,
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
