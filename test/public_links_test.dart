import 'package:flutter_test/flutter_test.dart';

import 'package:brique_pro/core/models/imei_validation.dart';
import 'package:brique_pro/core/utils/public_links.dart';

void main() {
  group('Link público da vitrine', () {
    test('usa base com subdiretório e rota em hash', () {
      expect(
        publicStoreUrl('minha-loja', base: Uri.parse('https://example.com/Brique-web/')),
        'https://example.com/Brique-web/#/loja/minha-loja',
      );
    });

    test('normaliza base sem barra final', () {
      expect(
        publicStoreUrl('loja-do-cliente', base: Uri.parse('https://example.com/Brique-web')),
        'https://example.com/Brique-web/#/loja/loja-do-cliente',
      );
    });

    test('retorna nulo sem base válida', () {
      expect(publicStoreUrl('minha-loja', base: Uri.parse('file:///')), isNull);
    });
  });

  group('Resultado de IMEI', () {
    test('distingue confirmado, irregular e inconclusivo', () {
      const regular = ImeiValidation(result: 'ok', regular: true, provider: 'infosimples');
      const irregular = ImeiValidation(result: 'não', regular: false, provider: 'infosimples');
      const local = ImeiValidation(result: 'parcial', regular: null, provider: 'local', isFallback: true);

      expect(regular.isConfirmedRegular, isTrue);
      expect(irregular.isConfirmedIrregular, isTrue);
      expect(local.isInconclusive, isTrue);
      expect(local.providerLabel, contains('local'));
      expect(local.isFallback, isTrue);
    });
  });
}
