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
    defaultValue: 'BriquePRO',
  );

  static const brandPrimaryHex = String.fromEnvironment(
    'BRAND_PRIMARY_COLOR',
    defaultValue: '#2bcc7c',
  );

  static const supportWhatsApp = String.fromEnvironment(
    'SUPPORT_WHATSAPP',
    defaultValue: '5511999999999',
  );

  static const supportTelegram = String.fromEnvironment(
    'SUPPORT_TELEGRAM',
    defaultValue: 'https://t.me/briquepro',
  );

  static const supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: 'suporte@briquepro.com.br',
  );

  static const groupWhatsApp = String.fromEnvironment(
    'GROUP_WHATSAPP',
    defaultValue: '',
  );

  static const referralWhatsApp = String.fromEnvironment(
    'REFERRAL_WHATSAPP',
    defaultValue: '',
  );

  static bool get isConfigured => supabaseAnonKey.trim().isNotEmpty;

  static bool get isDemo => !isConfigured || appEnv == 'demo';

  static bool get isProduction => appEnv == 'prod';
}
