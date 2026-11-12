import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/plan.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/status_badge.dart';

class PublicPlansPage extends ConsumerWidget {
  const PublicPlansPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(plansProvider);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    const AppLogo(height: 32),
                    const Spacer(),
                    TextButton(
                      onPressed: () => context.go('/sign-in'),
                      child: const Text('Entrar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      Text(
                        'PLANOS HALMEX',
                        style: TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          color: context.palette.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Buscas automáticas, alertas de oportunidades e controle do seu negócio',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Monitoramos o Enjoei em tempo real e avisamos quando surgir um achado. Negocie com IA, anuncie, controle estoque, vendas e fiado — em qualquer ciclo.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 20),
                      GradientButton(
                        label: 'Começar 3 dias grátis',
                        icon: LucideIcons.rocket,
                        onPressed: () => context.go('/sign-up'),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Sem cartão · 1 busca automática durante o teste',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 32),
                      plansAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(AppTokens.space10),
                          child: CircularProgressIndicator(),
                        ),
                        error: (error, _) => AppCard(
                          child: EmptyState(
                            icon: LucideIcons.alertTriangle,
                            title: 'Não foi possível carregar os planos',
                            message: 'Tente novamente em instantes ou fale com o suporte.',
                            actionLabel: 'Tentar novamente',
                            onAction: () => ref.invalidate(plansProvider),
                          ),
                        ),
                        data: (plans) {
                          if (plans.isEmpty) {
                            return AppCard(
                              child: EmptyState(
                                icon: LucideIcons.creditCard,
                                title: 'Nenhum plano disponível',
                                message: 'Os planos estão em configuração. Fale com o suporte para assinar.',
                              ),
                            );
                          }
                          return LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 900 ? 3 : 1;
                              final width =
                                  (constraints.maxWidth - (columns - 1) * 12) / columns;
                              return Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: plans
                                    .map(
                                      (plan) => SizedBox(
                                        width: width,
                                        child: _PlanCard(plan: plan),
                                      ),
                                    )
                                    .toList(),
                              );
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 40),
                      Text(
                        '© ${DateTime.now().year} HALMEX. Todos os direitos reservados.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final checkout = plan.checkoutUrl?.trim() ?? '';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(plan.name, style: Theme.of(context).textTheme.titleLarge)),
              if (plan.popular) const StatusBadge(label: 'Mais popular', tone: BadgeTone.success),
            ],
          ),
          const SizedBox(height: 6),
          Text(plan.description, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(
            Formatters.currency(plan.priceCents),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontFamily: 'Outfit',
                  color: context.palette.primary,
                ),
          ),
          Text(
            plan.cycleMonths == 1 ? 'por mês' : 'a cada ${plan.cycleMonths} meses',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          _Limit(label: 'Buscas ao mesmo tempo', value: '${plan.limits.searches}'),
          _Limit(label: 'Varredura mínima', value: '${plan.limits.frequencyMinutes} min'),
          _Limit(label: 'Validador de IMEI', value: '${plan.limits.imeiPerMonth}/mês'),
          _Limit(label: 'IA de negociação e anúncio', value: '${plan.limits.aiPerMonth}/mês'),
          _Limit(label: 'Anúncios no marketplace', value: '${plan.limits.listings} ativos'),
          const SizedBox(height: 16),
          if (checkout.isEmpty)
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
                  AppConfig.hasSupportWhatsApp
                      ? 'Fale com o suporte para liberar sua assinatura.'
                      : 'O checkout será liberado em breve.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (AppConfig.hasSupportWhatsApp) ...[
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(
                        'https://wa.me/${AppConfig.supportWhatsApp}?text=Quero assinar o plano ${plan.name}.',
                      ),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(LucideIcons.messageCircle, size: 16),
                    label: const Text('Falar no WhatsApp'),
                  ),
                ],
              ],
            )
          else
            GradientButton(
              label: 'Assinar ${plan.name}',
              expand: true,
              onPressed: () => launchUrl(
                Uri.parse(checkout),
                mode: LaunchMode.externalApplication,
              ),
            ),
        ],
      ),
    );
  }
}

class _Limit extends StatelessWidget {
  const _Limit({required this.label, required this.value});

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
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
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
