import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/imei_validation.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';

class ImeiValidatorPage extends ConsumerStatefulWidget {
  const ImeiValidatorPage({super.key});

  @override
  ConsumerState<ImeiValidatorPage> createState() => _ImeiValidatorPageState();
}

class _ImeiValidatorPageState extends ConsumerState<ImeiValidatorPage> {
  final _controller = TextEditingController();
  ImeiValidation? _validation;
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _validate() async {
    final digits = _controller.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 15) {
      AppSnackbar.error(context, 'O IMEI precisa ter 15 números.');
      return;
    }
    setState(() {
      _loading = true;
      _validation = null;
    });
    try {
      final result = await ref.read(repositoryProvider).validateImei(digits);
      ref.invalidate(imeiHistoryProvider);
      if (!mounted) return;
      setState(() => _validation = result);
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro na consulta: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Validador de IMEI',
            subtitle: 'Confira se o aparelho está regular antes de fechar a compra',
            actions: [
              OutlinedButton.icon(
                onPressed: () => context.go('/ferramentas/validador-imei/historico'),
                icon: const Icon(LucideIcons.history, size: 16),
                label: const Text('Ver histórico'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel(label: 'Guia rápido', icon: LucideIcons.bookOpen),
                const SizedBox(height: 8),
                Text(
                  'IMEI são os 15 números que identificam o aparelho, não a linha com DDD. A consulta mostra a situação ligada a esse aparelho.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                const _Step(number: '1', text: 'Achar: *#06#, sobre o telefone, ou nota da caixa.'),
                const _Step(number: '2', text: 'Colar abaixo: só números (espaços ignorados). 15/15 e dígito verificador conferem antes de consultar.'),
                const _Step(number: '3', text: 'Consultar situação. O mesmo IMEI reaproveita o último retorno desta conta.'),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Consultar', icon: LucideIcons.smartphone),
          const SizedBox(height: AppTokens.space2),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(15),
                  ],
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Número do IMEI',
                    hintText: 'Digite ou cole os 15 números',
                    prefixIcon: Icon(LucideIcons.hash, size: 18),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_controller.text.length}/15 · Só números; a verificação confere se a sequência está completa.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                GradientButton(
                  label: 'Consultar situação',
                  icon: LucideIcons.search,
                  loading: _loading,
                  expand: true,
                  onPressed: _controller.text.length == 15 && !_loading ? _validate : null,
                ),
              ],
            ),
          ),
          if (_validation != null) ...[
            const SizedBox(height: AppTokens.space4),
            _ResultCard(validation: _validation!),
          ],
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.validation});

  final ImeiValidation validation;

  @override
  Widget build(BuildContext context) {
    final (icon, color, title) = switch (validation) {
      ImeiValidation(regular: true) => (
          LucideIcons.checkCircle2,
          context.palette.success,
          'IMEI regular',
        ),
      ImeiValidation(regular: false) => (
          LucideIcons.xCircle,
          context.palette.danger,
          'IMEI irregular ou inválido',
        ),
      _ => (
          LucideIcons.info,
          context.palette.warning,
          'Verificação parcial',
        ),
    };

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 24, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(validation.result, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 8),
                Text(
                  validation.providerLabel,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                if (validation.isFallback) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Sem consulta oficial neste momento: o resultado acima não confirma restrição de roubo, perda ou furto.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.palette.warning,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.palette.primarySoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
                  number,
                  style: TextStyle(
                fontFamily: 'Sora',
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: context.palette.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    );
  }
}
