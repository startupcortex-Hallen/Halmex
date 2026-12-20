import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/product_negotiation.dart';
import '../../../core/models/product_proposal.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/status_badge.dart';
import 'negotiation_widgets.dart';

class ProposalsPage extends ConsumerStatefulWidget {
  const ProposalsPage({super.key});

  @override
  ConsumerState<ProposalsPage> createState() => _ProposalsPageState();
}

class _ProposalsPageState extends ConsumerState<ProposalsPage> {
  bool _showReceived = true;
  ProposalStatus? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final proposalsAsync = ref.watch(proposalsProvider);
    final userId = ref.watch(authStateProvider).user?.id;
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Propostas',
            subtitle: 'Trocas, tornas e contrapropostas',
            actions: [
              OutlinedButton.icon(
                onPressed: () => context.go('/repasses'),
                icon: const Icon(LucideIcons.store, size: 16),
                label: const Text('Explorar marketplace'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          proposalsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(
              child: EmptyState(
                icon: LucideIcons.alertTriangle,
                title: 'Erro ao carregar propostas',
                message: '$error',
                actionLabel: 'Tentar novamente',
                onAction: () => ref.invalidate(proposalsProvider),
              ),
            ),
            data: (proposals) {
              // Uma entrada por thread (mostra a oferta mais recente).
              final threads = latestProposalsByThread(proposals);
              final received = threads
                  .where((proposal) => !proposal.isSentBy(userId))
                  .toList();
              final sent = threads
                  .where((proposal) => proposal.isSentBy(userId))
                  .toList();
              final receivedPending = received
                  .where((proposal) => proposal.status.isPending)
                  .length;
              final sentPending = sent
                  .where((proposal) => proposal.status.isPending)
                  .length;
              final baseItems = _showReceived ? received : sent;
              final items = _statusFilter == null
                  ? baseItems
                  : baseItems
                        .where((proposal) => proposal.status == _statusFilter)
                        .toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _SummaryPill(
                        icon: LucideIcons.inbox,
                        label: 'Recebidas',
                        value: '${received.length}',
                        highlight: _showReceived,
                        onTap: () => setState(() => _showReceived = true),
                      ),
                      _SummaryPill(
                        icon: LucideIcons.send,
                        label: 'Enviadas',
                        value: '${sent.length}',
                        highlight: !_showReceived,
                        onTap: () => setState(() => _showReceived = false),
                      ),
                      _SummaryPill(
                        icon: LucideIcons.clock,
                        label: 'Aguardando',
                        value:
                            '${_showReceived ? receivedPending : sentPending}',
                        highlight: false,
                        onTap: null,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space3),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterPill(
                        label: 'Todas',
                        selected: _statusFilter == null,
                        onTap: () => setState(() => _statusFilter = null),
                      ),
                      FilterPill(
                        label: 'Aguardando',
                        selected: _statusFilter == ProposalStatus.pending,
                        onTap: () => setState(
                          () => _statusFilter = ProposalStatus.pending,
                        ),
                      ),
                      FilterPill(
                        label: 'Aceitas',
                        selected: _statusFilter == ProposalStatus.accepted,
                        onTap: () => setState(
                          () => _statusFilter = ProposalStatus.accepted,
                        ),
                      ),
                      FilterPill(
                        label: 'Recusadas',
                        selected: _statusFilter == ProposalStatus.rejected,
                        onTap: () => setState(
                          () => _statusFilter = ProposalStatus.rejected,
                        ),
                      ),
                      FilterPill(
                        label: 'Canceladas',
                        selected: _statusFilter == ProposalStatus.canceled,
                        onTap: () => setState(
                          () => _statusFilter = ProposalStatus.canceled,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    _showReceived
                        ? 'Negociações que outros lojistas iniciaram com seus produtos.'
                        : 'Negociações que você iniciou com produtos de outros lojistas.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.space3),
                  if (items.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: _statusFilter != null
                            ? LucideIcons.filter
                            : _showReceived
                            ? LucideIcons.inbox
                            : LucideIcons.send,
                        title: _statusFilter != null
                            ? 'Nenhuma proposta com este status'
                            : _showReceived
                            ? 'Nenhuma proposta recebida'
                            : 'Nenhuma proposta enviada',
                        message: _statusFilter != null
                            ? 'Limpe o filtro para ver todas as negociações.'
                            : _showReceived
                            ? 'Ative "Aceita negociação" nos seus produtos e publique no marketplace para receber propostas.'
                            : 'Encontre um produto no marketplace e envie sua proposta de troca ou dinheiro.',
                        actionLabel: _statusFilter != null
                            ? 'Limpar filtro'
                            : _showReceived
                            ? 'Ver meus produtos'
                            : 'Explorar marketplace',
                        onAction: () {
                          if (_statusFilter != null) {
                            setState(() => _statusFilter = null);
                          } else {
                            context.go(_showReceived ? '/produtos' : '/repasses');
                          }
                        },
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 900 ? 2 : 1;
                        final width =
                            (constraints.maxWidth - (columns - 1) * 12) /
                            columns;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: items
                              .map(
                                (proposal) => SizedBox(
                                  width: width,
                                  child: _ProposalCard(
                                    proposal: proposal,
                                    showReceived: _showReceived,
                                    userId: userId,
                                  ),
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.highlight,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: highlight ? palette.primarySoft : palette.surface,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: highlight ? palette.primary : palette.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: highlight
                    ? palette.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 12,
                  fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                  color: highlight
                      ? palette.primary
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                value,
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: highlight ? palette.primary : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.proposal,
    required this.showReceived,
    required this.userId,
  });

  final ProductProposal proposal;
  final bool showReceived;
  final String? userId;

  String? _actionHint() {
    if (!proposal.status.isPending) return null;
    if (proposal.canRespond(userId)) return 'Aguardando sua resposta';
    return showReceived
        ? 'Aguardando o comprador'
        : 'Aguardando o vendedor';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final difference = proposal.differenceCents;
    final differenceText = difference > 0
        ? 'Faltam ${Formatters.currency(difference)}'
        : difference < 0
        ? '${Formatters.currency(-difference)} acima do anunciado'
        : 'Valores iguais';
    final differenceColor = difference > 0
        ? palette.warning
        : difference < 0
        ? palette.success
        : palette.primary;
    final hint = _actionHint();
    final lastDate = proposal.lastActivityAt;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.go('/propostas/${proposal.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: SizedBox(
                  width: 62,
                  height: 62,
                  child: RemoteImage(url: proposal.productImageUrl),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      proposal.productTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Formatters.currency(proposal.productPriceCents),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontFamily: 'Outfit',
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ProposalStatusBadge(status: proposal.status),
                        if (proposal.isCounterProposal)
                          StatusBadge(
                            label: 'Rodada ${proposal.offerRound}',
                            tone: BadgeTone.info,
                            icon: LucideIcons.repeat2,
                            compact: true,
                          ),
                        if (showReceived)
                          Text(
                            'De ${proposal.buyerName}',
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        else if (proposal.senderRole ==
                            ProposalSenderRole.seller)
                          Text(
                            'Contraproposta do vendedor',
                            style: Theme.of(
                              context,
                            ).textTheme.bodySmall?.copyWith(
                              color: palette.warning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                switch (proposal.offerType) {
                  ProposalOfferType.cash => LucideIcons.banknote,
                  ProposalOfferType.trade => LucideIcons.repeat2,
                  ProposalOfferType.tradePlusCash => LucideIcons.coins,
                },
                size: 15,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  proposalOfferSummary(proposal),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (hint != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: proposal.canRespond(userId)
                    ? palette.warningSoft
                    : palette.surfaceAlt,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              ),
              child: Text(
                hint,
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: proposal.canRespond(userId)
                      ? palette.warning
                      : palette.textSecondary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  differenceText,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: differenceColor,
                  ),
                ),
              ),
              if (lastDate != null)
                Text(
                  Formatters.date(lastDate),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(width: 4),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
