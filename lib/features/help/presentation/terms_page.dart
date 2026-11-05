import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';

class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            title: 'Termos de Serviço',
            subtitle: 'Condições de uso do BriquePRO.',
          ),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                _Clause(
                  title: '1. Objeto',
                  body: 'O BriquePRO é uma ferramenta de gestão para revendedores, com controle de estoque, vendas, fiado, ordens de serviço, garantias, documentos e monitoramento de oportunidades.',
                ),
                _Clause(
                  title: '2. Conta e responsabilidade',
                  body: 'Você é responsável pelas informações cadastradas, pela guarda da senha e pelas negociações realizadas. O BriquePRO não participa de compras, vendas ou entregas entre usuários.',
                ),
                _Clause(
                  title: '3. Marketplaces',
                  body: 'A exibição de anúncios de terceiros depende de fontes autorizadas. O BriquePRO não garante disponibilidade, veracidade, procedência ou conclusão de negócios anunciados.',
                ),
                _Clause(
                  title: '4. Planos e pagamentos',
                  body: 'Os planos possuem limites de uso descritos na contratação. Pagamentos são processados pelo provedor indicado no checkout. O acesso é liberado após a confirmação do pagamento.',
                ),
                _Clause(
                  title: '5. Cancelamento',
                  body: 'Você pode cancelar a qualquer momento. O acesso permanece até o fim do período pago, respeitando eventuais condições de garantia do provedor.',
                ),
                _Clause(
                  title: '6. Uso proibido',
                  body: 'É proibido usar o sistema para fraude, falsificação, anúncio de item de procedência duvidosa, violação de direitos de terceiros ou descumprimento da legislação.',
                ),
                _Clause(
                  title: '7. Privacidade',
                  body: 'O tratamento de dados segue a Política de Privacidade e a LGPD. Você pode solicitar exportação ou exclusão dos seus dados pelos canais de suporte.',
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

class _Clause extends StatelessWidget {
  const _Clause({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(body, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
