import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/product_negotiation.dart';
import '../../../core/models/product_proposal.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/status_badge.dart';
import 'negotiation_widgets.dart';

class ProposalDetailPage extends ConsumerStatefulWidget {
  const ProposalDetailPage({super.key, required this.proposalId});

  final String proposalId;

  @override
  ConsumerState<ProposalDetailPage> createState() => _ProposalDetailPageState();
}

class _ProposalDetailPageState extends ConsumerState<ProposalDetailPage> {
  bool _acting = false;

  void _refreshAll() {
    ref.invalidate(proposalsProvider);
    ref.invalidate(proposalThreadProvider(widget.proposalId));
    ref.invalidate(proposalDetailProvider(widget.proposalId));
    ref.invalidate(notificationsProvider);
  }

  Future<void> _respond(ProductProposal proposal, bool accept) async {
    final messageController = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(accept ? 'Aceitar proposta?' : 'Recusar proposta?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              accept
                  ? 'A outra parte será avisada de que a proposta foi aceita. Combine os detalhes finais com ela.'
                  : 'A outra parte será avisada de que a proposta foi recusada.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: messageController,
              minLines: 2,
              maxLines: 4,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Mensagem (opcional)',
                hintText: 'Ex: Podemos fechar! Me chame no WhatsApp.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Voltar'),
          ),
          FilledButton(
            style: accept
                ? null
                : FilledButton.styleFrom(
                    backgroundColor: context.palette.danger,
                    foregroundColor: context.palette.onDanger,
                  ),
            onPressed: () =>
                Navigator.of(context).pop(messageController.text.trim()),
            child: Text(accept ? 'Aceitar proposta' : 'Recusar proposta'),
          ),
        ],
      ),
    );
    messageController.dispose();
    if (message == null || !mounted) return;
    setState(() => _acting = true);
    try {
      await ref
          .read(repositoryProvider)
          .respondProductProposal(
            proposal.id,
            accept ? ProposalStatus.accepted : ProposalStatus.rejected,
            message: message,
          );
      _refreshAll();
      if (mounted) {
        AppSnackbar.success(
          context,
          accept ? 'Proposta aceita.' : 'Proposta recusada.',
        );
      }
    } catch (error) {
      if (mounted) {
        AppSnackbar.error(context, 'Não foi possível responder: $error');
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _cancel(ProductProposal proposal) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Cancelar proposta?',
      message:
          'A proposta para "${proposal.productTitle}" será cancelada e a outra parte será avisada.',
      confirmLabel: 'Cancelar proposta',
      cancelLabel: 'Manter proposta',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _acting = true);
    try {
      await ref.read(repositoryProvider).cancelProductProposal(proposal.id);
      _refreshAll();
      if (mounted) AppSnackbar.success(context, 'Proposta cancelada.');
    } catch (error) {
      if (mounted) {
        AppSnackbar.error(context, 'Não foi possível cancelar: $error');
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final threadAsync = ref.watch(proposalThreadProvider(widget.proposalId));
    final userId = ref.watch(authStateProvider).user?.id;
    return PageScaffold(
      child: threadAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppTokens.space10),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => AppCard(
          child: EmptyState(
            icon: LucideIcons.alertTriangle,
            title: 'Erro ao carregar negociação',
            message: '$error',
            actionLabel: 'Voltar',
            onAction: () => context.go('/propostas'),
          ),
        ),
        data: (thread) {
          final latest = thread?.latest;
          if (thread == null || latest == null) {
            return AppCard(
              child: EmptyState(
                icon: LucideIcons.inbox,
                title: 'Negociação não encontrada',
                message:
                    'A negociação pode ter sido removida ou você não tem acesso a ela.',
                actionLabel: 'Voltar para propostas',
                onAction: () => context.go('/propostas'),
              ),
            );
          }
          final isBuyer = latest.isSentBy(userId);
          final pending = thread.pending;
          final pendingForMe = pending != null && pending.canRespond(userId);
          final pendingMine = pending != null && pending.canCancel(userId);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.go('/propostas'),
                  icon: const Icon(LucideIcons.arrowLeft, size: 16),
                  label: const Text('Voltar para propostas'),
                ),
              ),
              const SizedBox(height: AppTokens.space2),
              PageHeader(
                title: isBuyer ? 'Negociação enviada' : 'Negociação recebida',
                subtitle: latest.productTitle,
              ),
              const SizedBox(height: AppTokens.space4),
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ProposalStatusBadge(
                            status: latest.status,
                            compact: false,
                          ),
                          StatusBadge(
                            label: latest.offerType.label,
                            tone: BadgeTone.info,
                            icon: LucideIcons.repeat2,
                          ),
                          StatusBadge(
                            label: proposalRoundLabel(latest),
                            tone: BadgeTone.neutral,
                            icon: LucideIcons.history,
                          ),
                          if (latest.createdAt != null)
                            Text(
                              'Iniciada em ${Formatters.dateTime(latest.createdAt!)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.space4),
                      _TargetProductCard(proposal: latest),
                      if (!isBuyer) ...[
                        const SizedBox(height: AppTokens.space3),
                        _BuyerCard(proposal: latest),
                      ],
                      const SizedBox(height: AppTokens.space5),
                      const SectionLabel(
                        label: 'Ofertas da negociação',
                        icon: LucideIcons.repeat2,
                      ),
                      const SizedBox(height: AppTokens.space2),
                      for (final proposal in thread.proposals) ...[
                        _OfferRoundCard(
                          proposal: proposal,
                          totalRounds: thread.proposals.length,
                          userId: userId,
                          buyerName: proposal.buyerName,
                        ),
                        const SizedBox(height: AppTokens.space3),
                      ],
                      if (thread.events.isNotEmpty) ...[
                        const SizedBox(height: AppTokens.space2),
                        const SectionLabel(
                          label: 'Histórico',
                          icon: LucideIcons.history,
                        ),
                        const SizedBox(height: AppTokens.space2),
                        _HistoryTimeline(events: thread.events, userId: userId),
                        const SizedBox(height: AppTokens.space4),
                      ],
                      if (pendingForMe)
                        _ReceivedActions(
                          acting: _acting,
                          onAccept: () => _respond(pending, true),
                          onReject: () => _respond(pending, false),
                          onCounter: _acting
                              ? null
                              : () => context.go(
                                  '/propostas/${pending.id}/contraproposta',
                                ),
                        ),
                      if (pendingMine)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.palette.danger,
                            minimumSize: const Size(
                              0,
                              AppTokens.touchButton,
                            ),
                          ),
                          onPressed: _acting ? null : () => _cancel(pending),
                          icon: const Icon(LucideIcons.x, size: 16),
                          label: Text(
                            pending.senderRole == ProposalSenderRole.seller
                                ? 'Cancelar contraproposta'
                                : 'Cancelar proposta',
                          ),
                        ),
                      if (pending == null) _ClosedNotice(status: latest.status),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.space4),
            ],
          );
        },
      ),
    );
  }
}

class _ClosedNotice extends StatelessWidget {
  const _ClosedNotice({required this.status});

  final ProposalStatus status;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (icon, color, message) = switch (status) {
      ProposalStatus.accepted => (
        LucideIcons.checkCircle2,
        palette.success,
        'Negociação concluída. Combine a entrega e o pagamento diretamente com a outra parte.',
      ),
      ProposalStatus.rejected => (
        LucideIcons.xCircle,
        palette.danger,
        'Esta proposta foi recusada. Você pode enviar uma nova proposta ao anúncio.',
      ),
      ProposalStatus.canceled => (
        LucideIcons.ban,
        palette.textSecondary,
        'Esta proposta foi cancelada.',
      ),
      _ => (
        LucideIcons.clock,
        palette.warning,
        'Aguardando resposta da outra parte.',
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceivedActions extends StatelessWidget {
  const _ReceivedActions({
    required this.acting,
    required this.onAccept,
    required this.onReject,
    this.onCounter,
  });

  final bool acting;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback? onCounter;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth > 480;
            final acceptButton = GradientButton(
              label: 'Aceitar proposta',
              icon: LucideIcons.check,
              expand: true,
              loading: acting,
              onPressed: acting ? null : onAccept,
            );
            final rejectButton = OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: context.palette.danger,
                minimumSize: const Size(0, AppTokens.touchButton),
              ),
              onPressed: acting ? null : onReject,
              icon: const Icon(LucideIcons.x, size: 16),
              label: const Text('Recusar'),
            );
            if (wide) {
              return Row(
                children: [
                  Expanded(child: rejectButton),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: acceptButton),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [acceptButton, const SizedBox(height: 8), rejectButton],
            );
          },
        ),
        if (onCounter != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppTokens.touchButton),
            ),
            onPressed: onCounter,
            icon: const Icon(LucideIcons.repeat2, size: 16),
            label: const Text('Fazer contraproposta'),
          ),
        ],
      ],
    );
  }
}

class _OfferRoundCard extends StatelessWidget {
  const _OfferRoundCard({
    required this.proposal,
    required this.totalRounds,
    required this.userId,
    required this.buyerName,
  });

  final ProductProposal proposal;
  final int totalRounds;
  final String? userId;
  final String buyerName;

  String get _senderLabel {
    final isBuyer = proposal.isSentBy(userId);
    if (proposal.senderRole == ProposalSenderRole.seller) {
      return isBuyer ? 'Vendedor' : 'Você (vendedor)';
    }
    return isBuyer ? 'Você (comprador)' : buyerName;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLatest = proposal.offerRound == totalRounds;
    final images = proposal.offeredProductImageUrls;
    final who = _senderLabel;
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isLatest ? palette.primarySoft : palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(
                    color: isLatest ? palette.primary : palette.border,
                  ),
                ),
                child: Text(
                  '#${proposal.offerRound}',
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isLatest ? palette.primary : palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      proposalRoundLabel(proposal),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        who,
                        if (proposal.createdAt != null)
                          Formatters.dateTime(proposal.createdAt!),
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ProposalStatusBadge(status: proposal.status, compact: true),
            ],
          ),
          const SizedBox(height: 12),
          if (proposal.hasOfferedProduct) ...[
            Text(
              proposal.offeredProductName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if ((proposal.offeredProductCondition ?? '').trim().isNotEmpty)
                  StatusBadge(
                    label: proposal.offeredProductCondition!.trim(),
                    tone: BadgeTone.neutral,
                    compact: true,
                  ),
                if ((proposal.offeredProductCategory ?? '').trim().isNotEmpty)
                  StatusBadge(
                    label: proposal.offeredProductCategory!.trim(),
                    tone: BadgeTone.info,
                    compact: true,
                  ),
                if (proposal.offeredSource != null)
                  StatusBadge(
                    label: proposal.offeredSource!.label,
                    tone: BadgeTone.neutral,
                    compact: true,
                  ),
              ],
            ),
            if (proposal.offeredProductDescription.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                proposal.offeredProductDescription.trim(),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            if (images.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final url in images)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      child: SizedBox(
                        width: 76,
                        height: 76,
                        child: RemoteImage(url: url),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(color: palette.border),
            ),
            child: OfferValuesSummary(
              targetPriceCents: proposal.productPriceCents,
              offeredProductCents: proposal.offeredProductEstimatedCents,
              cashCents: proposal.cashCents,
              showProduct: proposal.offerType.includesProduct,
              showCash: proposal.offerType.includesCash,
            ),
          ),
          if (proposal.message.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  LucideIcons.messageCircle,
                  size: 15,
                  color: palette.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    proposal.message.trim(),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ],
          if (proposal.responseMessage.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.primarySoft,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    LucideIcons.reply,
                    size: 15,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      proposal.responseMessage.trim(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryTimeline extends StatelessWidget {
  const _HistoryTimeline({required this.events, required this.userId});

  final List<ProductProposalEvent> events;
  final String? userId;

  (IconData, Color) _style(ProposalEventType type, AppPalette palette) {
    return switch (type) {
      ProposalEventType.created => (LucideIcons.send, palette.primary),
      ProposalEventType.countered => (LucideIcons.repeat2, palette.info),
      ProposalEventType.accepted => (LucideIcons.checkCircle2, palette.success),
      ProposalEventType.rejected => (LucideIcons.xCircle, palette.danger),
      ProposalEventType.canceled => (LucideIcons.ban, palette.textSecondary),
    };
  }

  String _actor(ProductProposalEvent event) {
    if (event.actorRole == null) return 'Sistema';
    if (event.actorUserId != null && event.actorUserId == userId) {
      return 'Você';
    }
    return event.actorRole == ProposalSenderRole.seller
        ? 'Vendedor'
        : 'Comprador';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < events.length; index++) ...[
            Builder(
              builder: (context) {
                final event = events[index];
                final (icon, color) = _style(event.eventType, palette);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 14, color: color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  event.eventType.label,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleSmall,
                                ),
                              ),
                              if (event.createdAt != null)
                                Text(
                                  Formatters.dateTime(event.createdAt!),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.bodySmall,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _actor(event),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (event.message.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              event.message.trim(),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            if (index < events.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 13, top: 4, bottom: 4),
                child: Container(width: 2, height: 14, color: palette.border),
              ),
          ],
        ],
      ),
    );
  }
}

class _TargetProductCard extends StatelessWidget {
  const _TargetProductCard({required this.proposal});

  final ProductProposal proposal;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            child: SizedBox(
              width: 72,
              height: 72,
              child: RemoteImage(url: proposal.productImageUrl),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Produto anunciado',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  proposal.productTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  Formatters.currency(proposal.productPriceCents),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontFamily: 'Outfit',
                    color: context.palette.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuyerCard extends StatelessWidget {
  const _BuyerCard({required this.proposal});

  final ProductProposal proposal;

  Future<void> _openWhatsApp(BuildContext context) async {
    final phone = (proposal.buyerPhone ?? '').replaceAll(RegExp(r'\D'), '');
    if (phone.isEmpty) return;
    final uri = Uri.parse(
      'https://wa.me/$phone?text=Olá! Sobre sua proposta para ${proposal.productTitle}',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        AppSnackbar.error(context, 'Não foi possível abrir o WhatsApp.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = proposal.buyerPhone?.trim() ?? '';
    final email = proposal.buyerEmail?.trim() ?? '';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.user, size: 16, color: context.palette.primary),
              const SizedBox(width: 8),
              Text(
                'Identificação do comprador',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: context.palette.primarySoft,
                child: Text(
                  Formatters.initials(proposal.buyerName),
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: context.palette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      proposal.buyerName,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (proposal.buyerStoreName.trim().isNotEmpty)
                      Text(
                        proposal.buyerStoreName,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              if (phone.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _openWhatsApp(context),
                  icon: const Icon(LucideIcons.messageCircle, size: 15),
                  label: const Text('WhatsApp'),
                ),
            ],
          ),
          if (phone.isNotEmpty || email.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            if (phone.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.phone,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      Formatters.phone(phone),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            if (email.isNotEmpty)
              Row(
                children: [
                  Icon(
                    LucideIcons.mail,
                    size: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      email,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
