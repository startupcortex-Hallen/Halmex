import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import 'academy_certificate_widgets.dart';

class AcademyCertificatesPage extends ConsumerWidget {
  const AcademyCertificatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final certificates = ref.watch(academyCertificatesProvider);
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Certificados',
            subtitle: 'Seus certificados digitais verificáveis.',
            actions: [
              OutlinedButton.icon(
                onPressed: () => showAcademyVerifyDialog(context, ref),
                icon: const Icon(LucideIcons.shieldCheck, size: 16),
                label: const Text('Verificar certificado'),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/cursos/meus'),
                icon: const Icon(LucideIcons.graduationCap, size: 16),
                label: const Text('Meus cursos'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          certificates.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => EmptyState(
              icon: LucideIcons.alertTriangle,
              title: 'Erro ao carregar certificados',
              message: error.toString(),
              actionLabel: 'Tentar novamente',
              onAction: () => ref.invalidate(academyCertificatesProvider),
            ),
            data: (items) {
              if (items.isEmpty) {
                return EmptyState(
                  icon: LucideIcons.award,
                  title: 'Nenhum certificado ainda',
                  message:
                      'Conclua todas as aulas de um curso para emitir seu certificado digital.',
                  actionLabel: 'Ver meus cursos',
                  onAction: () => context.go('/cursos/meus'),
                );
              }
              return ResponsiveGrid(
                mobile: 1,
                tablet: 1,
                desktop: 2,
                children: items
                    .map(
                      (certificate) => GestureDetector(
                        onTap: () =>
                            showAcademyCertificateDialog(context, certificate),
                        child: AcademyCertificateCard(
                          certificate: certificate,
                          compact: true,
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

Future<void> showAcademyVerifyDialog(BuildContext context, WidgetRef ref) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _VerifyCertificateDialog(),
  );
}

class _VerifyCertificateDialog extends ConsumerStatefulWidget {
  const _VerifyCertificateDialog();

  @override
  ConsumerState<_VerifyCertificateDialog> createState() =>
      _VerifyCertificateDialogState();
}

class _VerifyCertificateDialogState
    extends ConsumerState<_VerifyCertificateDialog> {
  final _controller = TextEditingController();
  AcademyCertificateVerification? _result;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _controller.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(academyRepositoryProvider)
          .verifyCertificate(code);
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Verificar certificado'),
      content: SizedBox(
        width: 430,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Código do certificado',
                hintText: 'ACD-0000-0000',
              ),
              onSubmitted: (_) => _verify(),
            ),
            if (_loading) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: context.palette.danger, fontSize: 12),
              ),
            ],
            if (_result != null) ...[
              const SizedBox(height: 16),
              if (_result!.valid)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppTokens.space4),
                  decoration: BoxDecoration(
                    color: context.palette.successSoft,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(
                      color: context.palette.success.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            color: context.palette.success,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Certificado válido',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: context.palette.success,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(_result!.studentName ?? '—'),
                      Text(_result!.courseTitle ?? '—'),
                      Text('Código: ${_result!.code ?? '—'}'),
                    ],
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppTokens.space4),
                  decoration: BoxDecoration(
                    color: context.palette.dangerSoft,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(
                      color: context.palette.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    'Certificado não encontrado ou revogado.',
                    style: TextStyle(
                      color: context.palette.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
        FilledButton.icon(
          onPressed: _loading ? null : _verify,
          icon: const Icon(LucideIcons.search, size: 15),
          label: const Text('Verificar'),
        ),
      ],
    );
  }
}
