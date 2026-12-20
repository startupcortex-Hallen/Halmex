import 'package:flutter_test/flutter_test.dart';

import 'package:halmex/core/models/checkout_session.dart';

void main() {
  test('parseia checkout pay-first da InfinitePay', () {
    final session = SignupCheckout.fromMap({
      'order_nsu': 'halmex-123',
      'provider': 'infinitepay',
      'purchase_type': 'signup',
      'checkout_url': 'https://checkout.infinitepay.io/loja/abc',
      'environment': 'production',
      'amount_cents': 2999,
      'expires_at': '2026-12-17T12:30:00.000Z',
      'reused': false,
    });

    expect(session.orderNsu, 'halmex-123');
    expect(session.provider, 'infinitepay');
    expect(session.checkoutUrl, 'https://checkout.infinitepay.io/loja/abc');
    expect(session.amountCents, 2999);
    expect(session.isTest, isFalse);
    expect(session.expiresAt, isNotNull);
  });

  test('parseia checkout Mercado Pago em sandbox usando sandbox_init_point', () {
    final session = SignupCheckout.fromMap({
      'order_nsu': 'halmex-456',
      'provider': 'mercadopago',
      'checkout_url': 'https://www.mercadopago.com.br/checkout/v1/redirect?pref_id=abc',
      'init_point': 'https://www.mercadopago.com.br/checkout/v1/redirect?pref_id=abc',
      'sandbox_init_point': 'https://sandbox.mercadopago.com.br/checkout/v1/redirect?pref_id=abc',
      'environment': 'test',
      'preference_id': 'pref-abc',
    });

    expect(session.provider, 'mercadopago');
    expect(session.isTest, isTrue);
    expect(session.preferenceId, 'pref-abc');
    expect(session.checkoutUrl, contains('sandbox.mercadopago'));
  });

  test('parseia token de seguranca da senha do checkout', () {
    final withToken = SignupCheckout.fromMap({
      'order_nsu': 'halmex-789',
      'provider': 'infinitepay',
      'checkout_url': 'https://checkout.infinitepay.io/loja/abc',
      'password_token': 'token-secreto-123',
    });
    expect(withToken.passwordToken, 'token-secreto-123');
    final legacy = SignupCheckout.fromMap({
      'order_nsu': 'halmex-000',
      'provider': 'infinitepay',
      'checkout_url': 'https://checkout.infinitepay.io/loja/abc',
    });
    expect(legacy.passwordToken, isNull);
  });

  test('verificacao concluida, pendente e falha', () {
    final completed = SignupCheckoutVerification.fromMap({
      'found': true,
      'approved': true,
      'completed': true,
      'status': 'completed',
      'email_masked': 'jo***@gmail.com',
      'email_sent': true,
      'password_set': true,
    });
    expect(completed.completed, isTrue);
    expect(completed.pending, isFalse);
    expect(completed.failed, isFalse);
    expect(completed.emailSent, isTrue);
    expect(completed.passwordSet, isTrue);

    final awaitingPassword = SignupCheckoutVerification.fromMap({
      'found': true,
      'approved': true,
      'completed': true,
      'status': 'completed',
      'password_set': false,
    });
    expect(awaitingPassword.passwordSet, isFalse);

    final paidProvisioning = SignupCheckoutVerification.fromMap({
      'found': true,
      'approved': true,
      'completed': false,
      'status': 'paid',
    });
    expect(paidProvisioning.pending, isTrue);
    expect(paidProvisioning.completed, isFalse);

    final refunded = SignupCheckoutVerification.fromMap({
      'found': true,
      'status': 'refunded',
    });
    expect(refunded.failed, isTrue);
    expect(refunded.pending, isFalse);
  });
}
