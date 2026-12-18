import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nenhuma credencial de producao fica no app ou no site', () {
    final patterns = <RegExp>[
      RegExp(r'APP_USR-'),
      RegExp(r'\bTEST-\d'),
      RegExp(r'\bsbp_[a-zA-Z0-9]{20,}'),
      RegExp(r'\bsb_secret_[a-zA-Z0-9_-]{20,}'),
      RegExp(r'\binchk_[a-zA-Z0-9_-]{20,}'),
      RegExp(r'\bgho_[a-zA-Z0-9]{20,}'),
      RegExp(r'\bghp_[a-zA-Z0-9]{20,}'),
      RegExp(r'service_role'),
      RegExp(r'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9'),
    ];

    final roots = [Directory('lib'), Directory('web')];
    final violations = <String>[];

    for (final root in roots) {
      if (!root.existsSync()) continue;
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File) continue;
        final extension = entity.path.split('.').last.toLowerCase();
        if (!const {
          'dart',
          'html',
          'js',
          'json',
          'css',
          'txt',
        }.contains(extension)) {
          continue;
        }
        final content = entity.readAsStringSync();
        for (final pattern in patterns) {
          if (pattern.hasMatch(content)) {
            violations.add('${entity.path}: ${pattern.pattern}');
          }
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Chaves de producao devem viver apenas nos secrets do Supabase.',
    );
  });
}
