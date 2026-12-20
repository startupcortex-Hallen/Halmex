import 'package:flutter_test/flutter_test.dart';

import 'package:halmex/core/ai/local_ai.dart';
import 'package:halmex/core/models/checkout_session.dart';
import 'package:halmex/core/models/fiado.dart';
import 'package:halmex/core/models/plan.dart';
import 'package:halmex/core/models/product.dart';
import 'package:halmex/core/models/sale.dart';
import 'package:halmex/core/models/store.dart';
import 'package:halmex/core/models/warranty.dart';
import 'package:halmex/core/utils/formatters.dart';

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

    test('inclui gastos adicionais no custo total', () {
      const product = Product(
        id: 'p2',
        storeId: 's1',
        name: 'iPhone 13',
        costCents: 175000,
        extraCostCents: 5000,
        priceCents: 215000,
        expenses: [ProductExpense(description: 'Frete', amountCents: 5000)],
      );
      expect(product.totalCostCents, 180000);
      expect(product.profitCents, 35000);
      expect(product.expenses.first.description, 'Frete');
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

    test('envia UUIDs opcionais vazios como null para o banco', () {
      final fiado = Fiado(
        id: 'f2',
        storeId: 's1',
        customerId: '',
        customerName: 'Cliente',
        totalCents: 10000,
        paidCents: 0,
        status: FiadoStatus.open,
        createdAt: DateTime(2026, 11, 1),
        installments: const [],
        saleId: '',
      );
      final map = fiado.toMap();
      expect(map['customer_id'], isNull);
      expect(map['sale_id'], isNull);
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

  group('Loja e planos', () {
    test('preserva campos da vitrine e cotas separadas de IA', () {
      final store = Store.fromMap({
        'id': 's1',
        'name': 'Minha loja',
        'slug': 'minha-loja',
        'storefront_theme': 'light',
        'cta_color_preset': 'azul',
        'sync_products': true,
        'street': 'Rua A',
        'address_number': '10',
        'neighborhood': 'Centro',
        'city': 'Rio de Janeiro',
        'state': 'RJ',
      });
      expect(store.storefrontTheme, 'light');
      expect(store.ctaColorPreset, 'azul');
      expect(store.syncProducts, isTrue);
      expect(store.street, 'Rua A');

      final limits = PlanLimits.fromMap({
        'searches': 5,
        'frequency_minutes': 60,
        'imei_per_month': 10,
        'ai_per_month': 30,
        'ai_chat_per_month': 30,
        'ai_ads_per_month': 30,
        'listings': 5,
      });
      expect(limits.aiChatPerMonth, 30);
      expect(limits.aiAdsPerMonth, 30);
      expect(limits.toMap()['ai_chat_per_month'], 30);
    });

    test('interpreta o provedor de checkout do plano', () {
      final mercadoPago = Plan.fromMap({
        'id': 'p1',
        'slug': 'mensal',
        'name': 'Mensal',
        'price_cents': 2999,
        'cycle_months': 1,
        'limits': const {},
        'checkout_provider': 'mercadopago',
      });
      expect(mercadoPago.usesMercadoPago, isTrue);
      expect(mercadoPago.hasLegacyCheckout, isFalse);
      expect(mercadoPago.toMap()['checkout_provider'], 'mercadopago');

      final legacy = Plan.fromMap({
        'id': 'p2',
        'slug': 'anual',
        'name': 'Anual',
        'price_cents': 23990,
        'cycle_months': 12,
        'limits': const {},
        'checkout_url': 'https://pay.example.com/checkout',
      });
      expect(legacy.usesMercadoPago, isFalse);
      expect(legacy.hasLegacyCheckout, isTrue);
    });

    test('escolhe a URL de checkout conforme o ambiente', () {
      const sandbox = CheckoutSession(
        sessionId: 's1',
        preferenceId: 'pref',
        externalReference: 's1',
        initPoint: 'https://prod.example.com',
        sandboxInitPoint: 'https://sandbox.example.com',
        environment: 'test',
      );
      expect(sandbox.isTest, isTrue);
      expect(sandbox.checkoutUrl, 'https://sandbox.example.com');

      const production = CheckoutSession(
        sessionId: 's2',
        preferenceId: 'pref',
        externalReference: 's2',
        initPoint: 'https://prod.example.com',
        sandboxInitPoint: 'https://sandbox.example.com',
        environment: 'production',
      );
      expect(production.isTest, isFalse);
      expect(production.checkoutUrl, 'https://prod.example.com');

      const fallback = CheckoutSession(
        sessionId: 's3',
        preferenceId: 'pref',
        externalReference: 's3',
        sandboxInitPoint: 'https://sandbox.example.com',
        environment: 'test',
      );
      expect(fallback.checkoutUrl, 'https://sandbox.example.com');
    });

    test('calcula desconto quando existe preco riscado', () {
      final trimestral = Plan.fromMap({
        'id': 'p1',
        'slug': 'trimestral',
        'name': 'Trimestral',
        'price_cents': 5000,
        'compare_at_price_cents': 6000,
        'cycle_months': 3,
        'limits': const {},
      });
      expect(trimestral.hasDiscount, isTrue);
      expect(trimestral.savingsCents, 1000);
      expect(trimestral.discountPercent, 17);
      expect(trimestral.toMap()['compare_at_price_cents'], 6000);

      final anual = Plan.fromMap({
        'id': 'p2',
        'slug': 'anual',
        'name': 'Anual',
        'price_cents': 19200,
        'compare_at_price_cents': 24000,
        'cycle_months': 12,
        'limits': const {},
      });
      expect(anual.savingsCents, 4800);
      expect(anual.discountPercent, 20);

      const semDesconto = Plan(
        id: 'p3',
        slug: 'mensal',
        name: 'Mensal',
        priceCents: 2000,
        cycleMonths: 1,
        limits: PlanLimits(
          searches: 5,
          frequencyMinutes: 60,
          imeiPerMonth: 10,
          aiPerMonth: 30,
          listings: 5,
        ),
      );
      expect(semDesconto.hasDiscount, isFalse);
      expect(semDesconto.discountPercent, 0);
    });

    test('identifica teste gratis ativo e expirado', () {
      final future = DateTime.now().add(const Duration(days: 2));
      final past = DateTime.now().subtract(const Duration(hours: 1));

      final ativo = Subscription.fromMap({
        'id': 'sub-trial-1',
        'store_id': 'store-1',
        'plan_id': 'plan-trial',
        'status': 'trialing',
        'started_at': DateTime.now().toIso8601String(),
        'current_period_end': future.toIso8601String(),
        'trial_ends_at': future.toIso8601String(),
        'provider': 'trial',
      });
      expect(ativo.isActive, isTrue);
      expect(ativo.isTrial, isTrue);
      expect(ativo.isTrialActive, isTrue);
      expect(ativo.isTrialExpired, isFalse);

      final expirado = Subscription.fromMap({
        'id': 'sub-trial-2',
        'store_id': 'store-1',
        'plan_id': 'plan-trial',
        'status': 'expired',
        'started_at': DateTime.now()
            .subtract(const Duration(days: 3))
            .toIso8601String(),
        'current_period_end': past.toIso8601String(),
        'trial_ends_at': past.toIso8601String(),
        'provider': 'trial',
      });
      expect(expirado.isActive, isFalse);
      expect(expirado.isTrial, isTrue);
      expect(expirado.isTrialActive, isFalse);
      expect(expirado.isTrialExpired, isTrue);
    });

    test('assinatura vencida nao conta como ativa', () {
      final future = DateTime.now().add(const Duration(days: 10));
      final past = DateTime.now().subtract(const Duration(days: 1));

      final active = Subscription.fromMap({
        'id': 'sub-1',
        'store_id': 'store-1',
        'plan_id': 'plan-1',
        'status': 'active',
        'current_period_end': future.toIso8601String(),
      });
      expect(active.isActive, isTrue);

      final expired = Subscription.fromMap({
        'id': 'sub-2',
        'store_id': 'store-1',
        'plan_id': 'plan-1',
        'status': 'active',
        'current_period_end': past.toIso8601String(),
      });
      expect(expired.isActive, isFalse);

      final canceled = Subscription.fromMap({
        'id': 'sub-3',
        'store_id': 'store-1',
        'plan_id': 'plan-1',
        'status': 'canceled',
        'current_period_end': future.toIso8601String(),
      });
      expect(canceled.isActive, isFalse);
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
