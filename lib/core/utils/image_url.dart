import 'package:flutter/foundation.dart';

const _corsBlockedHosts = <String>[
  'enjoei.com.br',
  'fbcdn.net',
  'fbsbx.com',
  'facebook.com',
  'olx.com.br',
];

String resolveImageUrl(String? url) {
  final value = url?.trim() ?? '';
  if (value.isEmpty || value.startsWith('data:image/')) return value;

  final normalized = value.startsWith('//') ? 'https:$value' : value;
  final uri = Uri.tryParse(normalized);
  if (uri == null || uri.host.isEmpty) return normalized;

  final secure = uri.scheme == 'http' ? uri.replace(scheme: 'https') : uri;
  if (!kIsWeb) return secure.toString();

  final host = secure.host.toLowerCase();
  final blocked = _corsBlockedHosts.any(
    (domain) => host == domain || host.endsWith('.$domain'),
  );
  if (!blocked) return secure.toString();

  return 'https://wsrv.nl/?url=${Uri.encodeComponent(secure.toString())}';
}
