import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'app_snackbar.dart';

Future<void> exportCsv(
  BuildContext context,
  String filename,
  List<List<Object?>> rows,
) async {
  final buffer = StringBuffer('\uFEFF');
  for (final row in rows) {
    buffer.writeln(row.map(_escape).join(','));
  }
  final bytes = Uint8List.fromList(utf8.encode(buffer.toString()));
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, name: filename, mimeType: 'text/csv'),
        ],
        subject: filename,
        text: 'Exportação CSV do painel administrativo',
        downloadFallbackEnabled: true,
      ),
    );
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro ao exportar CSV: $error');
  }
}

String _escape(Object? value) {
  final text = value?.toString() ?? '';
  if (text.contains(',') || text.contains('"') || text.contains('\n') || text.contains('\r')) {
    return '"${text.replaceAll('"', '""')}"';
  }
  return text;
}
