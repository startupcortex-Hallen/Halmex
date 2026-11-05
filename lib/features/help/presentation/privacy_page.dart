import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            title: 'Política de Privacidade',
            subtitle: 'Como tratamos seus dados.',
          ),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                _Clause(
                  title: 'Dados que coletamos',
                  body: 'Nome, e-mail, telefone, dados da loja, produtos, clientes, vendas, fiados, ordens de serviço e registros de uso das ferramentas.',
                ),
                _Clause(
                  title: 'Finalidade',
                  body: 'Operar o sistema, gerar documentos, calcular limites de plano, enviar alertas, prestar suporte e melhorar o produto.',
                ),
                _Clause(
                  title: 'Compartilhamento',
                  body: 'Usamos provedores de infraestrutura, pagamento, analytics e comunicação estritamente para operar o serviço. Não vendemos seus dados.',
                ),
                _Clause(
                  title: 'Segurança',
                  body: 'Aplicamos isolamento por loja, RLS no banco, controle de acesso por papel, validação no servidor e registro de auditoria.',
                ),
                _Clause(
                  title: 'Seus direitos',
                  body: 'Você pode solicitar acesso, correção, exportação ou exclusão dos dados pessoais, conforme a LGPD.',
                ),
                _Clause(
                  title: 'Retenção',
                  body: 'Mantemos os dados enquanto a conta estiver ativa e pelo prazo necessário para obrigações legais, fiscais e de auditoria.',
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
