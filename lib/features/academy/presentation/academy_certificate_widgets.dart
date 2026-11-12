import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/models/academy.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/public_links.dart';
import '../../../shared/widgets/status_badge.dart';

class AcademyCertificateCard extends StatelessWidget {
  const AcademyCertificateCard({
    super.key,
    required this.certificate,
    this.compact = false,
    this.showQr = true,
  });

  final AcademyCertificate certificate;
  final bool compact;
  final bool showQr;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final verifyUrl = publicCertificateUrl(certificate.code);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? AppTokens.space4 : AppTokens.space6),
      decoration: BoxDecoration(
        gradient: palette.cardGradient,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(
          color: palette.primary.withValues(alpha: 0.35),
          width: 1.4,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -22,
            child: Icon(
              LucideIcons.award,
              size: compact ? 90 : 160,
              color: palette.primary.withValues(alpha: 0.08),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'HALMEX ACADEMY',
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                        color: palette.primary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (certificate.isRevoked)
                    const StatusBadge(
                      label: 'REVOGADO',
                      tone: BadgeTone.danger,
                      compact: true,
                    )
                  else
                    const StatusBadge(
                      label: 'CERTIFICADO VÁLIDO',
                      tone: BadgeTone.success,
                      compact: true,
                      icon: LucideIcons.shieldCheck,
                    ),
                ],
              ),
              SizedBox(height: compact ? AppTokens.space4 : AppTokens.space6),
              Text(
                'CERTIFICADO DE CONCLUSÃO',
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: compact ? 10 : 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                certificate.studentName,
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: compact ? 20 : 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'concluiu o curso',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                certificate.courseTitle,
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: compact ? 15 : 20,
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
              SizedBox(height: compact ? AppTokens.space4 : AppTokens.space5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 18,
                      runSpacing: 8,
                      children: [
                        _Meta(
                          label: 'Carga horária',
                          value: certificate.workloadLabel,
                        ),
                        _Meta(
                          label: 'Emitido em',
                          value: certificate.issuedAt == null
                              ? '—'
                              : Formatters.date(certificate.issuedAt!),
                        ),
                        _Meta(
                          label: 'Código',
                          value: certificate.code,
                          mono: true,
                        ),
                      ],
                    ),
                  ),
                  if (showQr && verifyUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: QrImageView(
                          data: verifyUrl,
                          size: compact ? 52 : 74,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Colors.black,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: AppTokens.space5),
                Row(
                  children: [
                    Icon(
                      LucideIcons.shieldCheck,
                      size: 14,
                      color: palette.success,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Verifique a autenticidade em ${verifyUrl ?? 'halmex.app/certificado'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.label, required this.value, this.mono = false});

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 8,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            color: palette.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: TextStyle(
            fontFamily: mono ? 'GeistMono' : 'Sora',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

Future<void> showAcademyCertificateDialog(
  BuildContext context,
  AcademyCertificate certificate,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.space4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AcademyCertificateCard(certificate: certificate),
              const SizedBox(height: AppTokens.space4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: certificate.code),
                      );
                      if (context.mounted) {
                        AppSnackbar.success(context, 'Código copiado.');
                      }
                    },
                    icon: const Icon(LucideIcons.copy, size: 15),
                    label: const Text('Copiar código'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Fechar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
