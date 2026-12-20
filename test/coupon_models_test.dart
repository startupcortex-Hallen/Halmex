import 'package:flutter_test/flutter_test.dart';

import 'package:halmex/core/models/app_user.dart';
import 'package:halmex/core/models/coupon.dart';
import 'package:halmex/core/models/plan.dart';

void main() {
  test('parseia cupom com status efetivo, limites e contadores', () {
    final coupon = Coupon.fromMap({
      'id': 'c1',
      'campaign_name': 'Campanha 3 dias',
      'code': 'HALMEX3DIAS',
      'duration_days': 3,
      'valid_from': '2026-12-01T00:00:00.000Z',
      'valid_until': '2026-12-31T23:59:59.000Z',
      'max_redemptions': 100,
      'redemptions_count': 4,
      'description': 'Presente',
      'status': 'active',
      'effective_status': 'active',
      'active_grants': 3,
      'expired_grants': 1,
      'converted_count': 2,
    });

    expect(coupon.campaignName, 'Campanha 3 dias');
    expect(coupon.code, 'HALMEX3DIAS');
    expect(coupon.durationDays, 3);
    expect(coupon.remainingRedemptions, 96);
    expect(coupon.isEffectivelyActive, isTrue);
    expect(coupon.statusLabel, 'Ativo');
    expect(coupon.canEditCode, isFalse);
    expect(coupon.activeGrants, 3);
    expect(coupon.expiredGrants, 1);
    expect(coupon.convertedCount, 2);
  });

  test('parseia pré-validação e resultado de resgate', () {
    final precheck = CouponPrecheck.fromMap({
      'valid': true,
      'reason': null,
      'message': 'Cupom válido!',
      'code': 'HALMEX3DIAS',
      'campaign_name': 'Campanha 3 dias',
      'duration_days': 3,
      'remaining_redemptions': 95,
      'email_available': true,
    });
    expect(precheck.valid, isTrue);
    expect(precheck.code, 'HALMEX3DIAS');
    expect(precheck.durationDays, 3);
    expect(precheck.emailAvailable, isTrue);

    final invalid = CouponPrecheck.fromMap({
      'valid': false,
      'reason': 'expired',
      'message': 'Este cupom expirou.',
      'email_available': false,
    });
    expect(invalid.valid, isFalse);
    expect(invalid.reason, 'expired');
    expect(invalid.emailAvailable, isFalse);

    final redeem = CouponRedeemResult.fromMap({
      'ok': true,
      'redemption_id': 'r1',
      'store_id': 's1',
      'subscription_id': 'sub1',
      'plan_slug': 'coupon',
      'plan_name': 'Acesso por Cupom',
      'coupon_code': 'HALMEX3DIAS',
      'campaign_name': 'Campanha 3 dias',
      'duration_days': 3,
      'access_started_at': '2026-12-20T12:00:00.000Z',
      'access_expires_at': '2026-12-23T12:00:00.000Z',
      'redemptions_count': 5,
      'remaining_redemptions': 95,
    });
    expect(redeem.ok, isTrue);
    expect(redeem.durationDays, 3);
    expect(redeem.accessExpiresAt, isNotNull);
    expect(redeem.remainingRedemptions, 95);
  });

  test('parseia resgates, campanhas e estatísticas', () {
    final redemption = CouponRedemption.fromMap({
      'id': 'r1',
      'coupon_id': 'c1',
      'coupon_code': 'HALMEX3DIAS',
      'campaign_name': 'Campanha 3 dias',
      'user_id': 'u1',
      'email': 'u1@teste.com',
      'store_id': 's1',
      'store_name': 'Loja Um',
      'redeemed_at': '2026-12-20T12:00:00.000Z',
      'access_started_at': '2026-12-20T12:00:00.000Z',
      'access_expires_at': '2026-12-23T12:00:00.000Z',
      'duration_days': 3,
      'status': 'active',
      'converted_to_paid': true,
      'has_active_paid': true,
    });
    expect(redemption.isActive, isTrue);
    expect(redemption.statusLabel, 'Ativo');
    expect(redemption.convertedToPaid, isTrue);
    expect(redemption.storeName, 'Loja Um');

    final stats = CouponStats.fromMap({
      'total_coupons': 2,
      'active_coupons': 1,
      'total_redemptions': 10,
      'total_people': 9,
      'active_accesses': 6,
      'expired_accesses': 4,
      'paid_conversions': 2,
      'still_using': 7,
      'campaigns': [
        {
          'coupon_id': 'c1',
          'campaign_name': 'Campanha 3 dias',
          'code': 'HALMEX3DIAS',
          'effective_status': 'active',
          'redemptions': 10,
          'max_redemptions': 100,
          'active_accesses': 6,
          'expired_accesses': 4,
          'paid_conversions': 2,
          'still_using': 7,
        },
      ],
    });
    expect(stats.totalCoupons, 2);
    expect(stats.totalRedemptions, 10);
    expect(stats.paidConversions, 2);
    expect(stats.campaigns, hasLength(1));
    expect(stats.campaigns.first.stillUsing, 7);
  });

  test('identifica assinatura de cupom ativa e expirada sem confundir com paga', () {
    final future = DateTime.now().add(const Duration(days: 2));
    final past = DateTime.now().subtract(const Duration(days: 1));

    final active = Subscription(
      id: 's1',
      storeId: 'store',
      planId: 'plan',
      status: 'active',
      startedAt: DateTime.now().subtract(const Duration(days: 1)),
      currentPeriodEnd: future,
      provider: 'coupon',
      providerSubscriptionId: 'coupon:r1',
    );
    expect(active.isCoupon, isTrue);
    expect(active.isCouponActive, isTrue);
    expect(active.isCouponExpired, isFalse);
    expect(active.isTrial, isFalse);

    final expired = Subscription(
      id: 's2',
      storeId: 'store',
      planId: 'plan',
      status: 'expired',
      startedAt: DateTime.now().subtract(const Duration(days: 4)),
      currentPeriodEnd: past,
      provider: 'coupon',
      providerSubscriptionId: 'coupon:r1',
    );
    expect(expired.isCoupon, isTrue);
    expect(expired.isActive, isFalse);
    expect(expired.isCouponExpired, isTrue);

    final paid = Subscription(
      id: 's3',
      storeId: 'store',
      planId: 'plan',
      status: 'active',
      startedAt: DateTime.now().subtract(const Duration(days: 1)),
      currentPeriodEnd: future,
      provider: 'infinitepay',
      providerSubscriptionId: 'pay-1',
    );
    expect(paid.isCoupon, isFalse);
    expect(paid.isActive, isTrue);
  });

  test('AppUser preserva código de cupom pendente', () {
    final user = AppUser.fromMap({
      'user_id': 'u1',
      'email': 'u1@teste.com',
      'name': 'User 1',
      'pending_coupon_code': 'HALMEX3DIAS',
    });
    expect(user.pendingCouponCode, 'HALMEX3DIAS');
    expect(user.toMap()['pending_coupon_code'], 'HALMEX3DIAS');
    expect(user.copyWith(role: 'manager').pendingCouponCode, 'HALMEX3DIAS');
  });
}
