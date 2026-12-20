import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/plan.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/plan_price.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/status_badge.dart';
import 'plan_checkout.dart';
import 'trial_dialogs.dart';

class SubscriptionPage extends ConsumerWidget {
  const SubscriptionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscriptionAsync = ref.watch(subscriptionProvider);
    final plansAsync = ref.watch(plansProvider);
    final usageAsync = ref.watch(usageProvider);
    final store = ref.watch(storeProvider).valueOrNull;
    final activeSubscription = subscriptionAsync.valueOrNull;
    final activePlanId = (activeSubscription?.isActive ?? false)
        ? activeSubscription!.planId
        : null;

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(title: 'Minha Assinatura'),
          const SizedBox(height: AppTokens.space5),
          subscriptionAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) =>
                AppCard(child: Text('Erro ao carregar assinatura: $error')),
            data: (subscription) {
              final isActive = subscription?.isActive ?? false;
              final isTrialActive = subscription?.isTrialActive ?? false;
              final isTrialExpired = subscription?.isTrialExpired ?? false;
              final isCouponActive = subscription?.isCouponActive ?? false;
              final isCouponExpired = subscription?.isCouponExpired ?? false;
              final plan = plansAsync.valueOrNull
                  ?.where((e) => e.id == subscription?.planId)
                  .firstOrNull;
              final trialEnd = subscription?.trialEnd?.toLocal();
              final couponEnd = subscription?.currentPeriodEnd.toLocal();
              return AppCard(
                child: Column(
                  children: [
                    Text(
                      isCouponActive
                          ? 'ACESSO POR CUPOM ATIVO'
                          : isCouponExpired
                          ? 'PERÍODO GRATUITO ENCERRADO'
                          : isTrialActive
                          ? 'TESTE GRÁTIS ATIVO'
                          : isTrialExpired
                          ? 'TESTE GRÁTIS ENCERRADO'
                          : isActive
                          ? 'ASSINATURA ATIVA'
                          : 'SEM ASSINATURA ATIVA',
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                        color: isActive
                            ? context.palette.primary
                            : context.palette.warning,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isCouponActive
                          ? 'Acesso por cupom'
                          : isTrialActive
                          ? 'Seus 3 dias grátis'
                          : 'Sua assinatura',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isCouponActive
                          ? 'Seu acesso gratuito por cupom está ativo e termina em '
                                '${couponEnd == null ? 'breve' : Formatters.dateTime(couponEnd)}. '
                                'Aproveite todas as ferramentas do HALMEX.'
                          : isTrialActive
                          ? 'Seu teste grátis está ativo e termina em '
                                '${trialEnd == null ? 'breve' : Formatters.dateTime(trialEnd)}. '
                                'Aproveite todas as ferramentas do HALMEX.'
                          : isActive
                          ? 'Você está com o plano ${plan?.name ?? store?.planName ?? 'PRO'} ativo — buscas nos três sites e todas as ferramentas do app liberadas.'
                          : isCouponExpired
                          ? 'Seu período gratuito terminou. Escolha um plano ou informe um novo cupom de acesso.'
                          : isTrialExpired
                          ? 'Seu teste grátis terminou. Escolha um plano para liberar buscas automáticas, IA, IMEI e a vitrine pública.'
                          : 'Escolha um plano para liberar buscas automáticas, IA, IMEI e a vitrine pública.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (isActive && subscription != null) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          StatusBadge(
                            label: subscription.isCoupon
                                ? 'Acesso por cupom'
                                : subscription.isTrial
                                ? 'Teste grátis'
                                : 'Ativa',
                            tone: subscription.isCoupon
                                ? BadgeTone.info
                                : subscription.isTrial
                                ? BadgeTone.warning
                                : BadgeTone.success,
                          ),
                          if (subscription.currentPeriodEnd.isAfter(
                            DateTime.now(),
                          ))
                            StatusBadge(
                              label:
                                  '${subscription.isTrial || subscription.isCoupon ? 'Termina em' : 'Vence em'} '
                                  '${Formatters.date(subscription.currentPeriodEnd.toLocal())}',
                              tone: BadgeTone.info,
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.center,
                      children: [
                        if (isTrialActive && subscription != null)
                          TextButton.icon(
                            onPressed: () => showTrialStatusDialog(
                              context: context,
                              subscription: subscription,
                            ),
                            icon: const Icon(LucideIcons.gift, size: 16),
                            label: const Text('Ver detalhes do teste'),
                          ),
                        TextButton.icon(
                          onPressed: () {
                            refreshCheckoutStatus(ref);
                            AppSnackbar.info(context, 'Assinatura atualizada.');
                          },
                          icon: const Icon(LucideIcons.refreshCw, size: 16),
                          label: const Text('Atualizar status'),
                        ),
                        if (AppConfig.hasSupportWhatsApp)
                          TextButton.icon(
                            onPressed: () => _openWhatsApp(context),
                            icon: const Icon(
                              LucideIcons.messageCircle,
                              size: 16,
                            ),
                            label: const Text(
                              'Pagou e não liberou? Falar no WhatsApp',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Uso do mês', icon: LucideIcons.barChart3),
          const SizedBox(height: AppTokens.space2),
          usageAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) =>
                AppCard(child: Text('Erro ao carregar uso: $error')),
            data: (usage) => AppCard(
              child: Column(
                children: usage
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.feature,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                ),
                                Text(
                                  '${item.used}/${item.limit}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: item.progress.clamp(0, 1),
                                minHeight: 6,
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  item.progress >= 0.9
                                      ? context.palette.warning
                                      : context.palette.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(
            label: 'Planos disponíveis',
            icon: LucideIcons.creditCard,
          ),
          const SizedBox(height: AppTokens.space2),
          plansAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) =>
                AppCard(child: Text('Erro ao carregar planos: $error')),
            data: (plans) => ResponsiveGrid(
              mobile: 1,
              tablet: 2,
              desktop: 3,
              children: plans
                  .map(
                    (plan) => _PlanCard(
                      plan: plan,
                      isCurrent: plan.id == activePlanId,
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }

  void _openWhatsApp(BuildContext context) {
    if (!AppConfig.hasSupportWhatsApp) {
      AppSnackbar.info(context, 'Canal de suporte ainda não configurado.');
      return;
    }
    final url = Uri.parse(
      'https://wa.me/${AppConfig.supportWhatsApp}?text=Olá! Preciso de ajuda com minha assinatura.',
    );
    launchUrl(url, mode: LaunchMode.externalApplication);
  }
}

class _PlanCard extends ConsumerWidget {
  const _PlanCard({required this.plan, this.isCurrent = false});

  final Plan plan;
  final bool isCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (isCurrent)
                const StatusBadge(label: 'Seu plano', tone: BadgeTone.info)
              else if (plan.popular)
                const StatusBadge(
                  label: 'Mais popular',
                  tone: BadgeTone.success,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(plan.description, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          PlanPrice(plan: plan),
          const SizedBox(height: 12),
          _PlanLimit(
            label: 'Buscas simultâneas',
            value: '${plan.limits.searches}',
          ),
          _PlanLimit(
            label: 'Varredura mínima',
            value: '${plan.limits.frequencyMinutes} min',
          ),
          _PlanLimit(
            label: 'Validador de IMEI',
            value: '${plan.limits.imeiPerMonth}/mês',
          ),
          _PlanLimit(
            label: 'IA de negociação e anúncio',
            value: '${plan.limits.aiPerMonth}/mês',
          ),
          _PlanLimit(
            label: 'Anúncios no marketplace',
            value: '${plan.limits.listings} ativos',
          ),
          const SizedBox(height: 14),
          if (ref.watch(paymentRepositoryProvider) != null) ...[
            GradientButton(
              label: isCurrent
                  ? 'Renovar ${plan.name} com InfinitePay'
                  : 'Pagar com InfinitePay',
              icon: LucideIcons.creditCard,
              expand: true,
              onPressed: () => startInfinitePayPlanCheckout(
                context: context,
                ref: ref,
                plan: plan,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isCurrent
                  ? 'A renovação soma o período ao vencimento atual.'
                  : 'Pagamento único por ciclo via InfinitePay (Pix ou cartão).',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ] else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const GradientButton(
                  label: 'Checkout em configuração',
                  expand: true,
                  onPressed: null,
                ),
                const SizedBox(height: 8),
                Text(
                  'O pagamento está disponível apenas no aplicativo conectado ao servidor.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PlanLimit extends StatelessWidget {
  const _PlanLimit({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(LucideIcons.check, size: 13, color: context.palette.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Sora',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
