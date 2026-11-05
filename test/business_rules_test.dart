import 'package:flutter_test/flutter_test.dart';

import 'package:brique_pro/core/ai/local_ai.dart';
import 'package:brique_pro/core/models/fiado.dart';
import 'package:brique_pro/core/models/product.dart';
import 'package:brique_pro/core/models/sale.dart';
import 'package:brique_pro/core/models/warranty.dart';
import 'package:brique_pro/core/utils/formatters.dart';

void main() {
  group('Produto', () {
    test('calcula lucro e margem', () {
      const product = Product(
        id: 'p1',
        storeId: 's1',
        name: 'iPhone 13',
        costCents: 175000,
        priceCents: 215000,
      );
      expect(product.profitCents, 40000);
      expect(product.marginPercent, closeTo(18.60, 0.01));
    });
  });

  group('Venda', () {
    test('calcula lucro e margem', () {
      final sale = Sale(
        id: 'sale1',
        storeId: 's1',
        customerName: 'Cliente',
        items: const [],
        paymentType: SalePaymentType.cash,
        status: SaleStatus.completed,
        totalCents: 215000,
        costCents: 175000,
        soldAt: DateTime(2026, 11, 1),
      );
      expect(sale.profitCents, 40000);
      expect(sale.marginPercent, closeTo(18.60, 0.01));
    });
  });

  group('Fiado', () {
    test('calcula saldo e progresso', () {
      final fiado = Fiado(
        id: 'f1',
        storeId: 's1',
        customerId: 'c1',
        customerName: 'Cliente',
        totalCents: 110000,
        paidCents: 36667,
        status: FiadoStatus.partial,
        createdAt: DateTime(2026, 11, 1),
        installments: const [],
      );
      expect(fiado.remainingCents, 73333);
      expect(fiado.progress, closeTo(1 / 3, 0.001));
    });
  });

  group('Garantia', () {
    test('classifica garantia vencendo', () {
      final warranty = Warranty(
        id: 'w1',
        storeId: 's1',
        customerName: 'Cliente',
        productName: 'iPhone',
        startsAt: DateTime.now().subtract(const Duration(days: 25)),
        endsAt: DateTime.now().add(const Duration(days: 5)),
      );
      expect(warranty.computedStatus, WarrantyStatus.expiring);
    });
  });

  group('IMEI local', () {
    test('aceita IMEI com dígito verificador válido', () {
      final result = LocalAi.imei('490154203237518');
      expect(result.regular, isNull);
      expect(result.result, contains('válido'));
    });

    test('rejeita IMEI inválido', () {
      final result = LocalAi.imei('123');
      expect(result.regular, isFalse);
      expect(result.result, contains('inválido'));
    });
  });

  group('Formatação', () {
    test('converte moeda para centavos', () {
      expect(Formatters.parseCurrencyToCents('R\$ 1.234,56'), 123456);
      expect(Formatters.parseCurrencyToCents(''), 0);
    });

    test('formata iniciais', () {
      expect(Formatters.initials('MT Briques'), 'MB');
      expect(Formatters.initials('Ana'), 'A');
    });
  });
}
