import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';

class ComoUsarPage extends StatelessWidget {
  const ComoUsarPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            title: 'Como usar',
            subtitle: 'Um guia rápido para tirar o máximo do BriquePRO.',
          ),
          const SizedBox(height: AppTokens.space5),
          _GuideSection(
            title: 'Comece pelo básico',
            icon: LucideIcons.rocket,
            steps: const [
              'Cadastre seus produtos com custo, preço e estoque.',
              'Registre vendas à vista, fiado ou com troca.',
              'Acompanhe o lucro e o estoque na Visão Geral.',
            ],
          ),
          _GuideSection(
            title: 'Radar de oportunidades',
            icon: LucideIcons.radar,
            steps: const [
              'Crie uma busca programada escolhendo marketplace, termo e faixa de preço.',
              'Defina a frequência e deixe a busca ativa.',
              'Veja os achados em Melhores Oportunidades e salve os que interessam.',
              'Confira sempre o IMEI antes de fechar a compra.',
            ],
          ),
          _GuideSection(
            title: 'Fiado e cobrança',
            icon: LucideIcons.coins,
            steps: const [
              'Registre o fiado com valor, entrada e número de parcelas.',
              'Use a tela Fiado para ver saldo e próximo vencimento.',
              'Toque em Receber para registrar pagamentos parciais ou totais.',
            ],
          ),
          _GuideSection(
            title: 'Ordens de serviço e garantias',
            icon: LucideIcons.wrench,
            steps: const [
              'Abra uma OS com cliente, aparelho e serviço combinado.',
              'Atualize para Pronta quando o serviço terminar.',
              'Marque como Entregue e acompanhe a garantia em Garantias.',
            ],
          ),
          _GuideSection(
            title: 'Documentos e recibos',
            icon: LucideIcons.fileText,
            steps: const [
              'Abra Documentos e escolha o modelo.',
              'Preencha cliente, descrição e valor.',
              'Gere o PDF, imprima ou envie pelo WhatsApp.',
            ],
          ),
          _GuideSection(
            title: 'Vitrine e marketplace',
            icon: LucideIcons.store,
            steps: const [
              'Configure o identificador e o WhatsApp em Minha loja.',
              'Ative a loja pública para compartilhar o link.',
              'No Marketplace, aceite os termos e publique seus produtos.',
            ],
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

class _GuideSection extends StatelessWidget {
  const _GuideSection({
    required this.title,
    required this.icon,
    required this.steps,
  });

  final String title;
  final IconData icon;
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(label: title, icon: icon),
          const SizedBox(height: AppTokens.space2),
          AppCard(
            child: Column(
              children: steps
                  .asMap()
                  .entries
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${entry.key + 1}',
                              style: const TextStyle(
                                fontFamily: 'Sora',
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              entry.value,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}
