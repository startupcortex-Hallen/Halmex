import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

Uri? publicStoreUri(String slug, {Uri? base}) {
  final configured = AppConfig.publicAppUrl.trim();
  final raw = configured.isNotEmpty
      ? configured
      : (base ?? (kIsWeb ? Uri.base : null))?.toString();
  if (raw == null || raw.trim().isEmpty) return null;
  final parsed = Uri.tryParse(raw.trim());
  if (parsed == null || parsed.host.isEmpty) return null;
  final path = parsed.path.endsWith('/') ? parsed.path : '${parsed.path}/';
  return Uri(
    scheme: parsed.scheme.isEmpty ? 'https' : parsed.scheme,
    host: parsed.host,
    port: parsed.hasPort ? parsed.port : null,
    path: path,
    fragment: '/loja/${slug.trim()}',
  );
}

String? publicStoreUrl(String slug, {Uri? base}) =>
    publicStoreUri(slug, base: base)?.toString();

Uri? publicCertificateUri(String code, {Uri? base}) {
  final configured = AppConfig.publicAppUrl.trim();
  final raw = configured.isNotEmpty
      ? configured
      : (base ?? (kIsWeb ? Uri.base : null))?.toString();
  if (raw == null || raw.trim().isEmpty) return null;
  final parsed = Uri.tryParse(raw.trim());
  if (parsed == null || parsed.host.isEmpty) return null;
  final path = parsed.path.endsWith('/') ? parsed.path : '${parsed.path}/';
  return Uri(
    scheme: parsed.scheme.isEmpty ? 'https' : parsed.scheme,
    host: parsed.host,
    port: parsed.hasPort ? parsed.port : null,
    path: path,
    fragment: '/certificado/${code.trim()}',
  );
}

String? publicCertificateUrl(String code, {Uri? base}) =>
    publicCertificateUri(code, base: base)?.toString();
