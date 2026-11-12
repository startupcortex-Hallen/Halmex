import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/pix_payload.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/section_label.dart';

Future<void> showPixDialog(BuildContext context, WidgetRef ref) async {
  final store = await ref.read(storeProvider.future);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => _PixDialog(
      keyValue: store.pixKey ?? 'Chave Pix não configurada',
      receiver: store.pixReceiverName ?? store.name,
      city: store.pixReceiverCity ?? store.city ?? 'BRASIL',
      bank: store.bankName ?? 'Banco não informado',
    ),
  );
}

class _PixDialog extends StatelessWidget {
  const _PixDialog({
    required this.keyValue,
    required this.receiver,
    required this.city,
    required this.bank,
  });

  final String keyValue;
  final String receiver;
  final String city;
  final String bank;

  @override
  Widget build(BuildContext context) {
    final configured = !keyValue.contains('não configurada');
    final payload = configured
        ? PixPayload.build(
            key: keyValue,
            merchantName: receiver,
            merchantCity: city,
          )
        : '';

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.qrCode, color: context.palette.primary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'QR Code PIX',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space4),
              if (!configured)
                AppCard(
                  gradient: false,
                  child: Row(
                    children: [
                      Icon(LucideIcons.alertTriangle, color: context.palette.warning),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Configure sua chave Pix em Configurações para gerar o QR Code.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    ),
                    child: QrImageView(
                      data: payload,
                      size: 220,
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
                const SizedBox(height: AppTokens.space4),
                AppCard(
                  gradient: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionLabel(label: 'Recebedor', icon: LucideIcons.user),
                      const SizedBox(height: 6),
                      Text(receiver, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text('$bank · $city', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 12),
                      SectionLabel(label: 'Chave Pix', icon: LucideIcons.key),
                      const SizedBox(height: 6),
                      Text(keyValue, style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                GradientButton(
                  label: 'Copiar código Pix',
                  icon: LucideIcons.copy,
                  expand: true,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: payload));
                    if (context.mounted) {
                      AppSnackbar.success(context, 'Código Pix copiado.');
                    }
                  },
                ),
                const SizedBox(height: AppTokens.space2),
                Center(
                  child: Text(
                    'Valor livre · QR gerado com a chave da loja',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
