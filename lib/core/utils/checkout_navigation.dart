import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

const pendingSignupOrderKey = 'pending_signup_order_nsu';
const pendingSignupEmailKey = 'pending_signup_email';
const pendingSignupProviderKey = 'pending_signup_provider';
const pendingSignupAtKey = 'pending_signup_at';
const pendingSignupCheckoutUrlKey = 'pending_signup_checkout_url';
const pendingSignupPasswordTokenKey = 'pending_signup_password_token';

Future<bool> openCheckoutUri(Uri uri) {
  if (kIsWeb) {
    return launchUrl(uri, webOnlyWindowName: '_self');
  }
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
