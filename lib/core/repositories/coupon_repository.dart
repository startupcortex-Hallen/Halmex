import 'package:supabase_flutter/supabase_flutter.dart';

import '../errors/app_exception.dart';
import '../models/coupon.dart';

class CouponRepository {
  CouponRepository(this._client);

  final SupabaseClient _client;

  Future<dynamic> _rpc(String fn, [Map<String, dynamic>? params]) async {
    try {
      return await _client.rpc<dynamic>(fn, params: params);
    } on PostgrestException catch (error) {
      throw AppException(_mapError(error.message));
    } catch (error) {
      throw AppException(friendlyError(error));
    }
  }

  String _mapError(String raw) {
    final message = raw.trim();
    for (final entry in _errorMessages.entries) {
      if (message.toLowerCase().contains(entry.key)) return entry.value;
    }
    return friendlyError(message);
  }

  static const _errorMessages = <String, String>{
    'forbidden': 'Você não tem permissão para gerenciar cupons.',
    'not_authenticated': 'Entre novamente para continuar.',
    'email_not_confirmed': 'Confirme seu e-mail antes de ativar o cupom.',
    'coupon_not_found': 'Cupom não encontrado.',
    'coupon_expired': 'Este cupom expirou.',
    'coupon_paused': 'Este cupom está pausado no momento.',
    'coupon_canceled': 'Este cupom foi cancelado.',
    'coupon_inactive': 'Este cupom não está ativo.',
    'coupon_not_started': 'Este cupom ainda não está válido.',
    'coupon_limit_reached': 'Este cupom já atingiu o limite de resgates.',
    'coupon_already_used_by_user': 'Você já utilizou este cupom.',
    'coupon_already_used_by_email':
        'Este cupom já foi utilizado por este e-mail.',
    'active_access_exists':
        'Sua conta já possui acesso ativo. Guarde este cupom para depois.',
    'coupon_code_required': 'Informe o código do cupom.',
    'coupon_code_exists': 'Já existe um cupom com este código.',
    'coupon_code_locked':
        'O código não pode ser alterado depois do primeiro resgate.',
    'max_redemptions_below_used':
        'O limite não pode ser menor que a quantidade já resgatada.',
    'invalid_valid_window':
        'A data de encerramento deve ser posterior à data de início.',
    'invalid_valid_until': 'Informe a data de encerramento da validade.',
    'invalid_duration_days': 'Informe uma duração entre 1 e 3650 dias.',
    'invalid_max_redemptions':
        'Informe uma quantidade máxima entre 1 e 1.000.000.',
    'invalid_campaign_name': 'Informe um nome de campanha válido.',
    'invalid_code':
        'Código inválido. Use de 4 a 32 letras, números, hífen ou underscore.',
    'invalid_status': 'Status inválido.',
    'coupon_canceled_final': 'Cupom cancelado não pode ser reativado.',
    'coupon_plan_not_found': 'Plano interno de cupom não configurado.',
    'user_not_found': 'Usuário não encontrado.',
    'invalid_email': 'Sua conta não possui um e-mail válido.',
  };

  Future<bool> isAdmin() async {
    try {
      final result = await _client.rpc<dynamic>('coupon_is_admin');
      return result == true;
    } catch (_) {
      return false;
    }
  }

  Future<CouponPrecheck> precheck({required String code, String? email}) async {
    final result = await _rpc('coupon_precheck', {
      'p_code': code,
      'p_email': email,
    });
    return CouponPrecheck.fromMap(
      Map<String, dynamic>.from(result as Map? ?? const {}),
    );
  }

  Future<CouponRedeemResult> redeemCoupon({String? code}) async {
    final result = await _rpc('redeem_coupon', {'p_code': code});
    return CouponRedeemResult.fromMap(
      Map<String, dynamic>.from(result as Map? ?? const {}),
    );
  }

  Future<void> cleanupFailedSignup() async {
    try {
      await _client.functions.invoke(
        'coupon-signup',
        body: {'action': 'cleanup'},
      );
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['error'] != null) {
        throw AppException(details['error'].toString());
      }
      throw AppException(
        details?.toString() ?? 'Não foi possível limpar a conta.',
      );
    }
  }

  Future<String> generateCode({String prefix = 'HALMEX'}) async {
    final result = await _rpc('coupon_admin_generate_code', {
      'p_prefix': prefix,
    });
    return (result ?? '').toString();
  }

  Future<List<Coupon>> listCoupons({
    String search = '',
    String status = 'all',
    String? couponId,
  }) async {
    final result = await _rpc('coupon_admin_list', {
      'p_search': search.trim(),
      'p_status': status,
      'p_coupon_id': couponId,
    });
    return (result as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((item) => Coupon.fromMap(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<CouponStats> getStats() async {
    final result = await _rpc('coupon_admin_stats');
    return CouponStats.fromMap(
      Map<String, dynamic>.from(result as Map? ?? const {}),
    );
  }

  Future<List<CouponRedemption>> listRedemptions({
    String search = '',
    String status = 'all',
    String? couponId,
  }) async {
    final result = await _rpc('coupon_admin_redemptions', {
      'p_search': search.trim(),
      'p_status': status,
      'p_coupon_id': couponId,
    });
    return (result as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
          (item) => CouponRedemption.fromMap(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<Coupon> createCoupon({
    required String campaignName,
    String? code,
    required int durationDays,
    required DateTime validFrom,
    required DateTime validUntil,
    required int maxRedemptions,
    String description = '',
  }) async {
    final result = await _rpc('coupon_admin_create', {
      'p_campaign_name': campaignName.trim(),
      'p_duration_days': durationDays,
      'p_valid_from': validFrom.toUtc().toIso8601String(),
      'p_valid_until': validUntil.toUtc().toIso8601String(),
      'p_max_redemptions': maxRedemptions,
      'p_code': (code ?? '').trim().isEmpty ? null : code!.trim(),
      'p_description': description.trim(),
    });
    return Coupon.fromMap(Map<String, dynamic>.from(result as Map));
  }

  Future<Coupon> updateCoupon({
    required String couponId,
    String? campaignName,
    String? code,
    int? durationDays,
    DateTime? validFrom,
    DateTime? validUntil,
    int? maxRedemptions,
    String? description,
    String? status,
  }) async {
    final result = await _rpc('coupon_admin_update', {
      'p_coupon_id': couponId,
      'p_campaign_name': campaignName,
      'p_code': code,
      'p_duration_days': durationDays,
      'p_valid_from': validFrom?.toUtc().toIso8601String(),
      'p_valid_until': validUntil?.toUtc().toIso8601String(),
      'p_max_redemptions': maxRedemptions,
      'p_description': description,
      'p_status': status,
    });
    return Coupon.fromMap(Map<String, dynamic>.from(result as Map));
  }

  Future<Coupon> setStatus({
    required String couponId,
    required String status,
  }) async {
    final result = await _rpc('coupon_admin_set_status', {
      'p_coupon_id': couponId,
      'p_status': status,
    });
    return Coupon.fromMap(Map<String, dynamic>.from(result as Map));
  }
}
