import 'package:flutter_test/flutter_test.dart';

import 'package:brique_pro/core/utils/formatters.dart';
import 'package:brique_pro/core/utils/pix_payload.dart';

void main() {
  test('formata valores em reais', () {
    expect(Formatters.currency(2999), contains('29,99'));
    expect(Formatters.parseCurrencyToCents('R\$ 1.234,56'), 123456);
  });

  test('gera payload Pix com CRC', () {
    final payload = PixPayload.build(
      key: '123.456.789-00',
      merchantName: 'MT Briques',
      merchantCity: 'RIO DE JANEIRO',
      amountCents: 5000,
    );
    expect(payload, contains('br.gov.bcb.pix'));
    expect(payload, contains('50.00'));
    expect(payload.length, greaterThan(40));
    expect(payload.substring(payload.length - 4), matches(RegExp(r'^[0-9A-F]{4}$')));
  });
}
