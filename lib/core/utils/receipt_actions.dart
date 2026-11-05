import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../models/fiado.dart';
import '../models/sale.dart';
import '../models/service_order.dart';
import '../models/warranty.dart';
import '../providers/app_providers.dart';
import '../utils/app_snackbar.dart';
import '../utils/document_pdf.dart';
import '../utils/formatters.dart';

class ReceiptActions {
  const ReceiptActions._();

  static Future<void> shareSale(BuildContext context, WidgetRef ref, Sale sale) async {
    final store = ref.read(storeProvider).valueOrNull;
    final bytes = await DocumentPdf.build(
      title: 'Recibo de Compra e Venda',
      storeName: store?.name ?? 'Minha loja',
      storeDocument: store?.documentEmitterDocument ?? '',
      customerName: sale.customerName,
      description: sale.items.map((e) => '${e.quantity}x ${e.productName}').join(', '),
      amountCents: sale.totalCents,
      date: sale.soldAt,
      terms: 'Forma de pagamento: ${sale.paymentType.label}.${sale.warrantyDays > 0 ? ' Garantia de ${sale.warrantyDays} dias.' : ''} ${sale.notes}'.trim(),
    );
    if (!context.mounted) return;
    await _shareAndSave(
      context,
      ref,
      bytes: bytes,
      filename: 'recibo-venda-${sale.id}',
      type: 'purchase_receipt',
      referenceType: 'sale',
      referenceId: sale.id,
      metadata: {'customer_name': sale.customerName, 'amount_cents': sale.totalCents},
    );
  }

  static Future<void> shareFiado(BuildContext context, WidgetRef ref, Fiado fiado) async {
    final store = ref.read(storeProvider).valueOrNull;
    final installments = fiado.installments
        .map((item) => 'Parcela ${item.number}: ${Formatters.currency(item.amountCents)} em ${Formatters.date(item.dueDate)}')
        .join('\n');
    final bytes = await DocumentPdf.build(
      title: 'Termo de Fiado',
      storeName: store?.name ?? 'Minha loja',
      storeDocument: store?.documentEmitterDocument ?? '',
      customerName: fiado.customerName,
      description: '${fiado.description}\n\n$installments',
      amountCents: fiado.totalCents,
      date: fiado.createdAt,
      terms: 'Saldo em aberto: ${Formatters.currency(fiado.remainingCents)}.',
    );
    if (!context.mounted) return;
    await _shareAndSave(
      context,
      ref,
      bytes: bytes,
      filename: 'termo-fiado-${fiado.id}',
      type: 'fiado_term',
      referenceType: 'fiado',
      referenceId: fiado.id,
      metadata: {'customer_name': fiado.customerName, 'amount_cents': fiado.totalCents},
    );
  }

  static Future<void> shareServiceOrder(BuildContext context, WidgetRef ref, ServiceOrder order) async {
    final store = ref.read(storeProvider).valueOrNull;
    final bytes = await DocumentPdf.build(
      title: 'Comprovante de Entrada',
      storeName: store?.name ?? 'Minha loja',
      storeDocument: store?.documentEmitterDocument ?? '',
      customerName: order.customerName,
      description: '${order.device}\nIMEI/série: ${order.imei ?? '—'}\nServiço: ${order.serviceDescription}\nEstado: ${order.entryCondition ?? '—'}',
      amountCents: order.totalCents,
      date: order.openedAt,
      terms: order.estimatedDelivery == null
          ? 'Sem previsão de entrega.'
          : 'Previsão de entrega: ${Formatters.date(order.estimatedDelivery!)}.',
    );
    if (!context.mounted) return;
    await _shareAndSave(
      context,
      ref,
      bytes: bytes,
      filename: 'os-entrada-${order.id}',
      type: 'service_entry',
      referenceType: 'service_order',
      referenceId: order.id,
      metadata: {'customer_name': order.customerName, 'device': order.device},
    );
  }

  static Future<void> shareWarranty(BuildContext context, WidgetRef ref, Warranty warranty) async {
    final store = ref.read(storeProvider).valueOrNull;
    final bytes = await DocumentPdf.build(
      title: 'Termo de Garantia',
      storeName: store?.name ?? 'Minha loja',
      storeDocument: store?.documentEmitterDocument ?? '',
      customerName: warranty.customerName,
      description: warranty.productName,
      amountCents: 0,
      date: warranty.startsAt,
      terms: '${warranty.terms}\nVigência: ${Formatters.date(warranty.startsAt)} a ${Formatters.date(warranty.endsAt)}.',
    );
    if (!context.mounted) return;
    await _shareAndSave(
      context,
      ref,
      bytes: bytes,
      filename: 'garantia-${warranty.id}',
      type: 'warranty_term',
      referenceType: 'warranty',
      referenceId: warranty.id,
      metadata: {'customer_name': warranty.customerName, 'product_name': warranty.productName},
    );
  }

  static Future<void> _shareAndSave(
    BuildContext context,
    WidgetRef ref, {
    required Uint8List bytes,
    required String filename,
    required String type,
    required String referenceType,
    required String referenceId,
    required Map<String, dynamic> metadata,
  }) async {
    final repo = ref.read(repositoryProvider);
    String? storagePath;
    try {
      storagePath = await repo.uploadDocumentPdf(
        bytes: bytes,
        filename: filename,
      );
    } catch (_) {
      storagePath = null;
    }
    try {
      await repo.saveDocumentRecord(
        type: type,
        referenceType: referenceType,
        referenceId: referenceId,
        number: 'DOC-${DateTime.now().millisecondsSinceEpoch}',
        metadata: metadata,
        storagePath: storagePath,
      );
    } catch (_) {
      // The PDF is still shared even if the audit record fails.
    }
    await Printing.sharePdf(bytes: bytes, filename: '$filename.pdf');
    if (context.mounted) {
      AppSnackbar.success(context, 'Documento gerado e registrado.');
    }
  }
}
