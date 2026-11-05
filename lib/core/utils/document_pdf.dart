import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class DocumentPdf {
  const DocumentPdf._();

  static Future<Uint8List> build({
    required String title,
    required String storeName,
    required String storeDocument,
    required String customerName,
    required String description,
    required int amountCents,
    required DateTime date,
    String terms = '',
  }) async {
    final doc = pw.Document();
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final dateFormat = DateFormat('dd/MM/yyyy', 'pt_BR');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    storeName,
                    style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(storeDocument, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                ],
              ),
              pw.Text(
                dateFormat.format(date),
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
              ),
            ],
          ),
          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 18),
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 18),
          pw.Text('Cliente', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(customerName, style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 14),
          pw.Text('Descrição', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(description, style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 14),
          pw.Text('Valor', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(
            currency.format(amountCents / 100),
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          if (terms.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text('Termos e condições', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.Text(terms, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
          ],
          pw.SizedBox(height: 48),
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Container(height: 1, color: PdfColors.grey500),
                    pw.SizedBox(height: 6),
                    pw.Text(storeName, style: const pw.TextStyle(fontSize: 9)),
                    pw.Text('Vendedor', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                  ],
                ),
              ),
              pw.SizedBox(width: 40),
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Container(height: 1, color: PdfColors.grey500),
                    pw.SizedBox(height: 6),
                    pw.Text(customerName, style: const pw.TextStyle(fontSize: 9)),
                    pw.Text('Comprador', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 24),
          pw.Text(
            'Documento gerado pelo BriquePRO. Guarde este comprovante.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
