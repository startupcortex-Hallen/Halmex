import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/plan.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/plan_price.dart';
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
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
                        label: 'Começar teste grátis de 3 dias',
                        icon: LucideIcons.gift,
                        onPressed: () => context.go('/sign-up?plano=trial'),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => context.go('/sign-up'),
                        child: const Text('Já sei qual plano quero'),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '3 dias grátis sem cartão · Pagamento único por ciclo via Pix e cartão · Sem renovação automática',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 24),
                      const _TrialBanner(),
                      const SizedBox(height: 24),
                      plansAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(AppTokens.space10),
                          child: CircularProgressIndicator(),
                        ),
                        error: (error, _) => AppCard(
                          child: EmptyState(
                            icon: LucideIcons.alertTriangle,
                            title: 'Não foi possível carregar os planos',
                            message:
                                'Tente novamente em instantes ou fale com o suporte.',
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
                                message:
                                    'Os planos estão em configuração. Fale com o suporte para assinar.',
                              ),
                            );
                          }
                          return LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 900
                                  ? 3
                                  : 1;
                              final width =
                                  (constraints.maxWidth - (columns - 1) * 12) /
                                  columns;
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

class _TrialBanner extends StatelessWidget {
  const _TrialBanner();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Teste grátis por 3 dias', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Sem cartão e sem cobrança automática. Libere o app agora e escolha seu plano depois.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: palette.textSecondary,
            height: 1.4,
          ),
        ),
      ],
    );
    final icon = Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        gradient: palette.primaryGradient,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: const Icon(LucideIcons.gift, color: Colors.white, size: 22),
    );

    return Container(
      padding: const EdgeInsets.all(AppTokens.space4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            palette.primary.withValues(alpha: palette.isDark ? 0.18 : 0.12),
            palette.primary.withValues(alpha: 0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: palette.primary.withValues(alpha: 0.35)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final button = GradientButton(
            label: 'Testar grátis',
            icon: LucideIcons.rocket,
            compact: true,
            onPressed: () => context.go('/sign-up?plano=trial'),
          );
          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    icon,
                    const SizedBox(width: 14),
                    Expanded(child: text),
                  ],
                ),
                const SizedBox(height: 14),
                GradientButton(
                  label: 'Testar grátis',
                  icon: LucideIcons.rocket,
                  expand: true,
                  onPressed: () => context.go('/sign-up?plano=trial'),
                ),
              ],
            );
          }
          return Row(
            children: [
              icon,
              const SizedBox(width: 14),
              Expanded(child: text),
              const SizedBox(width: 14),
              button,
            ],
          );
        },
      ),
    );
  }
}

class _PlanCard extends ConsumerWidget {
  const _PlanCard({required this.plan});

  final Plan plan;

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
              if (plan.popular)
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
          const SizedBox(height: 14),
          _Limit(
            label: 'Buscas ao mesmo tempo',
            value: '${plan.limits.searches}',
          ),
          _Limit(
            label: 'Varredura mínima',
            value: '${plan.limits.frequencyMinutes} min',
          ),
          _Limit(
            label: 'Validador de IMEI',
            value: '${plan.limits.imeiPerMonth}/mês',
          ),
          _Limit(
            label: 'IA de negociação e anúncio',
            value: '${plan.limits.aiPerMonth}/mês',
          ),
          _Limit(
            label: 'Anúncios no marketplace',
            value: '${plan.limits.listings} ativos',
          ),
          _Limit(
            label: 'Lista VIP de Fornecedores',
            value: 'Inclusa',
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Assinar ${plan.name}',
            icon: LucideIcons.creditCard,
            expand: true,
            onPressed: () =>
                context.go('/sign-up?plano=${Uri.encodeQueryComponent(plan.slug)}'),
          ),
          const SizedBox(height: 8),
          Text(
            'Lista VIP inclusa. Cursos da Academy vendidos à parte, em compra única. '
            'Pagamento via InfinitePay — Pix e cartão.',
            style: Theme.of(context).textTheme.bodySmall,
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
