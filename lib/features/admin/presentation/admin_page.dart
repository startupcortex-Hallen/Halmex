import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).user;
    if (user?.isPlatformAdmin != true) {
      return PageScaffold(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeader(title: 'Administração'),
            const SizedBox(height: AppTokens.space5),
            AppCard(
              child: EmptyState(
                icon: LucideIcons.lock,
                title: 'Acesso restrito',
                message: 'Esta área é exclusiva para administradores da plataforma.',
                actionLabel: 'Voltar ao início',
                onAction: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      );
    }

    final store = ref.watch(storeProvider).valueOrNull;
    final plans = ref.watch(plansProvider).valueOrNull ?? [];
    final subscription = ref.watch(subscriptionProvider).valueOrNull;
    final usage = ref.watch(usageProvider).valueOrNull ?? [];
    final searches = ref.watch(searchesProvider).valueOrNull ?? [];
    final opportunities = ref.watch(opportunitiesProvider).valueOrNull ?? [];
    final isMobile = Responsive.isMobile(context);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Administração',
            subtitle: 'Visão geral da plataforma',
            actions: [
              OutlinedButton.icon(
                onPressed: () async {
                  final uri = Uri.parse(
                    'https://supabase.com/dashboard/project/tbckigurtfwpgnuhrapr',
                  );
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
                icon: const Icon(LucideIcons.externalLink, size: 16),
                label: const Text('Abrir Supabase'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          ResponsiveGrid(
            mobile: 2,
            tablet: 2,
            desktop: 4,
            children: [
              StatCard(
                label: 'Lojas',
                value: '1',
                footer: store?.name ?? '—',
                icon: LucideIcons.store,
                compact: isMobile,
              ),
              StatCard(
                label: 'Assinaturas',
                value: subscription == null ? '0' : '1',
                footer: subscription?.status ?? 'Sem assinatura',
                icon: LucideIcons.creditCard,
                compact: isMobile,
              ),
              StatCard(
                label: 'Planos ativos',
                value: '${plans.length}',
                footer: 'Catálogo comercial',
                icon: LucideIcons.layers,
                compact: isMobile,
              ),
              StatCard(
                label: 'Oportunidades',
                value: '${opportunities.length}',
                footer: '${searches.length} busca(s)',
                icon: LucideIcons.radar,
                compact: isMobile,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Planos', icon: LucideIcons.layers),
          const SizedBox(height: AppTokens.space2),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: plans
                  .map(
                    (plan) => ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primarySoft,
                        child: const Icon(LucideIcons.creditCard, size: 17, color: AppColors.primary),
                      ),
                      title: Text(plan.name),
                      subtitle: Text(
                        '${plan.limits.searches} buscas · ${plan.limits.frequencyMinutes} min · ${plan.limits.aiPerMonth} IA/mês',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            Formatters.currency(plan.priceCents),
                            style: const TextStyle(
                              fontFamily: 'Outfit',
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          Text(
                            plan.cycleMonths == 1 ? 'mensal' : '${plan.cycleMonths} meses',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 9),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Uso e cotas', icon: LucideIcons.barChart3),
          const SizedBox(height: AppTokens.space2),
          AppCard(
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
                              Expanded(child: Text(item.feature, style: Theme.of(context).textTheme.titleSmall)),
                              Text('${item.used}/${item.limit}', style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: item.progress.clamp(0, 1),
                              minHeight: 6,
                              backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                              valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Integrações', icon: LucideIcons.plug),
          const SizedBox(height: AppTokens.space2),
          AppCard(
            child: Column(
              children: [
                _IntegrationRow(
                  icon: LucideIcons.creditCard,
                  name: 'Kiwify',
                  description: 'Checkout, assinaturas e webhooks',
                  status: 'A configurar',
                  tone: BadgeTone.warning,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  icon: LucideIcons.bot,
                  name: 'IA local / DeepSeek',
                  description: 'Fallback local grátis; DeepSeek opcional',
                  status: 'Fallback ativo',
                  tone: BadgeTone.success,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  icon: LucideIcons.smartphone,
                  name: 'Validador de IMEI',
                  description: 'Infosimples/Anatel',
                  status: 'A configurar',
                  tone: BadgeTone.warning,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  icon: LucideIcons.messageCircle,
                  name: 'Telegram',
                  description: 'Alertas de oportunidades',
                  status: 'A configurar',
                  tone: BadgeTone.warning,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Ações administrativas', icon: LucideIcons.settings),
          const SizedBox(height: AppTokens.space2),
          AppCard(
            child: Column(
              children: [
                Text(
                  'A gestão completa de usuários, lojas, pagamentos e inadimplência será habilitada com as credenciais administrativas do Supabase.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                GradientButton(
                  label: 'Atualizar dados',
                  icon: LucideIcons.refreshCw,
                  expand: true,
                  onPressed: () {
                    ref.invalidate(plansProvider);
                    ref.invalidate(subscriptionProvider);
                    ref.invalidate(usageProvider);
                    ref.invalidate(searchesProvider);
                    ref.invalidate(opportunitiesProvider);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

class _IntegrationRow extends StatelessWidget {
  const _IntegrationRow({
    required this.icon,
    required this.name,
    required this.description,
    required this.status,
    required this.tone,
  });

  final IconData icon;
  final String name;
  final String description;
  final String status;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: Theme.of(context).textTheme.titleSmall),
              Text(description, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        StatusBadge(label: status, tone: tone, compact: true),
      ],
    );
  }
}
