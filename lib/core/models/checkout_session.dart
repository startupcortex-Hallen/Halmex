class CheckoutSession {
  const CheckoutSession({
    required this.sessionId,
    required this.preferenceId,
    required this.externalReference,
    this.initPoint,
    this.sandboxInitPoint,
    this.environment = 'test',
  });

  final String sessionId;
  final String preferenceId;
  final String externalReference;
  final String? initPoint;
  final String? sandboxInitPoint;
  final String environment;

  bool get isTest => environment == 'test';

  String? get checkoutUrl {
    if (isTest && (sandboxInitPoint?.trim().isNotEmpty ?? false)) {
      return sandboxInitPoint!.trim();
    }
    if (initPoint?.trim().isNotEmpty ?? false) return initPoint!.trim();
    if (sandboxInitPoint?.trim().isNotEmpty ?? false) {
      return sandboxInitPoint!.trim();
    }
    return null;
  }

  factory CheckoutSession.fromMap(Map<String, dynamic> map) {
    final sessionId = map['session_id'] as String? ?? '';
    return CheckoutSession(
      sessionId: sessionId,
      preferenceId: map['preference_id'] as String? ?? '',
      externalReference: map['external_reference'] as String? ?? sessionId,
      initPoint: map['init_point'] as String?,
      sandboxInitPoint: map['sandbox_init_point'] as String?,
      environment: map['environment'] as String? ?? 'test',
    );
  }
}

String? _nonEmpty(dynamic value) {
  final text = value is String ? value.trim() : '';
  return text.isEmpty ? null : text;
}

class SignupCheckout {
  const SignupCheckout({
    required this.orderNsu,
    required this.provider,
    required this.checkoutUrl,
    this.environment = 'production',
    this.amountCents = 0,
    this.expiresAt,
    this.purchaseType = 'signup',
    this.reused = false,
    this.initPoint,
    this.sandboxInitPoint,
    this.preferenceId,
    this.passwordToken,
  });

  final String orderNsu;
  final String provider;
  final String checkoutUrl;
  final String environment;
  final int amountCents;
  final DateTime? expiresAt;
  final String purchaseType;
  final bool reused;
  final String? initPoint;
  final String? sandboxInitPoint;
  final String? preferenceId;
  final String? passwordToken;

  bool get isTest => environment == 'test';

  factory SignupCheckout.fromMap(Map<String, dynamic> map) {
    final environment = map['environment'] as String? ?? 'production';
    final initPoint = _nonEmpty(map['init_point']);
    final sandboxInitPoint = _nonEmpty(map['sandbox_init_point']);
    var checkoutUrl = _nonEmpty(map['checkout_url']);
    if (environment == 'test' && sandboxInitPoint != null) {
      checkoutUrl = sandboxInitPoint;
    } else {
      checkoutUrl ??= initPoint ?? sandboxInitPoint;
    }
    return SignupCheckout(
      orderNsu: map['order_nsu'] as String? ?? '',
      provider: map['provider'] as String? ?? 'infinitepay',
      checkoutUrl: checkoutUrl ?? '',
      environment: environment,
      amountCents: (map['amount_cents'] as num?)?.toInt() ?? 0,
      expiresAt: DateTime.tryParse(map['expires_at'] as String? ?? ''),
      purchaseType: map['purchase_type'] as String? ?? 'signup',
      reused: map['reused'] == true,
      initPoint: initPoint,
      sandboxInitPoint: sandboxInitPoint,
      preferenceId: _nonEmpty(map['preference_id']),
      passwordToken: _nonEmpty(map['password_token']),
    );
  }
}

class SignupCheckoutVerification {
  const SignupCheckoutVerification({
    required this.found,
    required this.approved,
    required this.completed,
    required this.status,
    this.orderNsu,
    this.provider,
    this.purchaseType,
    this.emailMasked,
    this.emailSent,
    this.passwordSet = false,
    this.ignored,
    this.providerStatus,
  });

  final bool found;
  final bool approved;
  final bool completed;
  final String status;
  final String? orderNsu;
  final String? provider;
  final String? purchaseType;
  final String? emailMasked;
  final bool? emailSent;
  final bool passwordSet;
  final String? ignored;
  final String? providerStatus;

  bool get pending =>
      !completed &&
      !failed &&
      (status == 'pending' || status == 'paid' || status == 'unknown');

  bool get failed =>
      status == 'failed' ||
      status == 'canceled' ||
      status == 'cancelled' ||
      status == 'refunded' ||
      status == 'expired' ||
      status == 'charged_back';

  factory SignupCheckoutVerification.fromMap(Map<String, dynamic> map) {
    return SignupCheckoutVerification(
      found: map['found'] == true,
      approved: map['approved'] == true,
      completed: map['completed'] == true,
      status: map['status'] as String? ?? 'pending',
      orderNsu: _nonEmpty(map['order_nsu']),
      provider: _nonEmpty(map['provider']),
      purchaseType: _nonEmpty(map['purchase_type']),
      emailMasked: _nonEmpty(map['email_masked']),
      emailSent: map['email_sent'] is bool ? map['email_sent'] as bool : null,
      passwordSet: map['password_set'] == true,
      ignored: _nonEmpty(map['ignored']),
      providerStatus: _nonEmpty(map['provider_status']),
    );
  }
}

class CheckoutVerification {
  const CheckoutVerification({
    required this.found,
    required this.approved,
    required this.status,
    this.ignored,
    this.sessionStatus,
    this.orderStatus,
    this.accessStatus,
  });

  final bool found;
  final bool approved;
  final String status;
  final String? ignored;
  final String? sessionStatus;
  final String? orderStatus;
  final String? accessStatus;

  bool get pending =>
      !approved &&
      (status == 'pending' ||
          status == 'in_process' ||
          status == 'authorized' ||
          status == 'unknown');

  factory CheckoutVerification.fromMap(Map<String, dynamic> map) {
    return CheckoutVerification(
      found: map['found'] == true,
      approved: map['approved'] == true,
      status: map['status'] as String? ?? 'pending',
      ignored: map['ignored'] as String?,
      sessionStatus: map['session_status'] as String?,
      orderStatus: map['order_status'] as String?,
      accessStatus: map['access_status'] as String?,
    );
  }
}
