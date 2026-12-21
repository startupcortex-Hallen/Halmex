import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://tbckigurtfwpgnuhrapr.supabase.co',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');

  static const brandName = String.fromEnvironment(
    'BRAND_NAME',
    defaultValue: 'HALMEX',
  );

  static const brandPrimaryHex = String.fromEnvironment(
    'BRAND_PRIMARY_COLOR',
    defaultValue: '#2bcc7c',
  );

  static const supportWhatsApp = String.fromEnvironment(
    'SUPPORT_WHATSAPP',
    defaultValue: '',
  );

  static const supportTelegram = String.fromEnvironment(
    'SUPPORT_TELEGRAM',
    defaultValue: '',
  );

  static const supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: '',
  );

  static const groupWhatsApp = String.fromEnvironment(
    'GROUP_WHATSAPP',
    defaultValue: '',
  );

  static const referralWhatsApp = String.fromEnvironment(
    'REFERRAL_WHATSAPP',
    defaultValue: '',
  );

  static const publicAppUrl = String.fromEnvironment(
    'PUBLIC_APP_URL',
    defaultValue: '',
  );

  static const courseCommunityUrl = String.fromEnvironment(
    'COURSE_COMMUNITY_URL',
    defaultValue: '',
  );

  static const suppliersProductUrl = String.fromEnvironment(
    'SUPPLIERS_PRODUCT_URL',
    defaultValue: 'https://kiwify.app/78760v7?afid=LvWcc5XS',
  );

  static const authRedirectUrl = String.fromEnvironment(
    'AUTH_REDIRECT_URL',
    defaultValue: '',
  );

  static bool get isConfigured => supabaseAnonKey.trim().isNotEmpty;

  static bool get isDemo => !isConfigured || appEnv == 'demo';

  static bool get isProduction => appEnv == 'prod';

  static bool get hasSupportWhatsApp => supportWhatsApp.trim().isNotEmpty;

  static String? get emailConfirmationRedirect {
    if (authRedirectUrl.trim().isNotEmpty) return authRedirectUrl.trim();
    if (kIsWeb) return passwordResetRedirect;
    return null;
  }

  static String get passwordResetRedirect {
    if (authRedirectUrl.trim().isNotEmpty) return authRedirectUrl.trim();
    if (kIsWeb) {
      final base = Uri.base;
      var path = base.path;
      final lastSegment = path.split('/').last;
      if (lastSegment.contains('.')) {
        path = path.substring(0, path.lastIndexOf('/') + 1);
      }
      if (!path.endsWith('/')) path = '$path/';
      return '${base.origin}$path';
    }
    return 'briquepro://reset-password';
  }
}
