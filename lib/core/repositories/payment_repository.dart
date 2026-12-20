import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../errors/app_exception.dart';
import '../models/checkout_session.dart';

class PaymentRepository {
  PaymentRepository(this._client);

  final SupabaseClient _client;

  Future<SignupCheckout> createSignupCheckout({
    required String planSlug,
    required String storeName,
    required String email,
    required String password,
    String? customerName,
    String? phone,
  }) {
    return _createSignupCheckout({
      'action': 'create',
      'provider': 'infinitepay',
      'plan_slug': planSlug,
      'store_name': storeName,
      'email': email,
      'password': password,
      'password_token_supported': true,
      if (customerName != null && customerName.trim().isNotEmpty)
        'customer_name': customerName.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
    });
  }

  Future<SignupCheckout> createInfinitepayPlanCheckout({
    required String planSlug,
  }) {
    return _createSignupCheckout({
      'action': 'create',
      'provider': 'infinitepay',
      'plan_slug': planSlug,
    });
  }

  Future<SignupCheckout> createInfinitepayCourseCheckout({
    required String courseId,
  }) {
    return _createSignupCheckout({
      'action': 'create',
      'provider': 'infinitepay',
      'course_id': courseId,
    });
  }

  Future<void> startFreeTrial({
    required String storeName,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'signup-checkout',
        body: {
          'action': 'start_trial',
          'store_name': storeName.trim(),
          'email': email.trim(),
          'password': password,
        },
      );
      final data = response.data;
      if (data is! Map) {
        throw const AppException(
          'Resposta invalida ao iniciar o teste gratis.',
        );
      }
      final map = Map<String, dynamic>.from(data);
      if (map['error'] != null) {
        throw AppException(map['error'].toString());
      }
      if (map['ok'] != true) {
        throw const AppException('Nao foi possivel iniciar o teste gratis.');
      }
    } on FunctionException catch (error) {
      throw _signupFunctionError(error);
    } on AppException {
      rethrow;
    } catch (error) {
      throw AppException(friendlyError(error));
    }
  }

  Future<String> setSignupPassword({
    required String orderNsu,
    required String password,
    String? passwordToken,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'signup-checkout',
        body: {
          'action': 'set_password',
          'order_nsu': orderNsu.trim(),
          'password': password,
          if (passwordToken != null && passwordToken.trim().isNotEmpty)
            'password_token': passwordToken.trim(),
        },
      );
      final data = response.data;
      if (data is! Map) {
        throw const AppException('Resposta invalida ao salvar a senha.');
      }
      final map = Map<String, dynamic>.from(data);
      if (map['error'] != null) {
        throw AppException(map['error'].toString());
      }
      final email = map['email'] as String? ?? '';
      if (email.trim().isEmpty) {
        throw const AppException('Nao foi possivel identificar seu e-mail.');
      }
      return email.trim();
    } on FunctionException catch (error) {
      throw _signupFunctionError(error);
    } on AppException {
      rethrow;
    } catch (error) {
      throw AppException(friendlyError(error));
    }
  }

  Future<SignupCheckoutVerification> verifySignupCheckout({
    required String orderNsu,
    String? transactionNsu,
    String? slug,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'signup-checkout',
        body: {
          'action': 'verify',
          'order_nsu': orderNsu.trim(),
          if (transactionNsu != null && transactionNsu.trim().isNotEmpty)
            'transaction_nsu': transactionNsu.trim(),
          if (slug != null && slug.trim().isNotEmpty) 'slug': slug.trim(),
        },
      );
      final data = response.data;
      if (data is! Map) {
        throw const AppException('Resposta invalida da verificacao.');
      }
      return SignupCheckoutVerification.fromMap(
        Map<String, dynamic>.from(data),
      );
    } on FunctionException catch (error) {
      throw _signupFunctionError(error);
    } on AppException {
      rethrow;
    } catch (error) {
      throw AppException(friendlyError(error));
    }
  }

  Future<SignupCheckout> _createSignupCheckout(
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _client.functions.invoke(
        'signup-checkout',
        body: body,
      );
      final data = response.data;
      if (data is! Map) {
        throw const AppException('Resposta invalida do checkout.');
      }
      final map = Map<String, dynamic>.from(data);
      if (map['error'] != null) {
        throw AppException(map['error'].toString());
      }
      final session = SignupCheckout.fromMap(map);
      final url = session.checkoutUrl;
      if (url.isEmpty) {
        throw const AppException(
          'O checkout nao retornou um link de pagamento.',
        );
      }
      final uri = Uri.tryParse(url);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw const AppException('Link de checkout invalido.');
      }
      return session;
    } on FunctionException catch (error) {
      throw _signupFunctionError(error);
    } on AppException {
      rethrow;
    } catch (error) {
      throw AppException(friendlyError(error));
    }
  }

  AppException _signupFunctionError(FunctionException error) {
    final details = error.details;
    if (details is Map && details['error'] != null) {
      return AppException(details['error'].toString());
    }
    if (details is String && details.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(details);
        if (decoded is Map && decoded['error'] != null) {
          return AppException(decoded['error'].toString());
        }
      } catch (_) {
        // Fall back to the generic mapping below.
      }
    }
    if (error.status == 401) {
      return const AppException('Entre novamente para pagar.');
    }
    if (error.status == 429) {
      return const AppException(
        'Muitas tentativas de pagamento. Aguarde alguns minutos.',
      );
    }
    if (error.status == 409 || error.status == 403) {
      return const AppException(
        'Nao foi possivel iniciar o pagamento. Verifique os dados e tente novamente.',
      );
    }
    return AppException(details?.toString() ?? 'Falha ao iniciar o pagamento.');
  }
}
