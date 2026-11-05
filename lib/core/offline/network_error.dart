bool isNetworkError(Object error) {
  final text = error.toString().toLowerCase();
  return text.contains('socketexception') ||
      text.contains('failed host lookup') ||
      text.contains('clientexception') ||
      text.contains('connection refused') ||
      text.contains('network is unreachable') ||
      text.contains('timeoutexception') ||
      text.contains('xmlhttprequest error') ||
      text.contains('connection closed') ||
      text.contains('sem conexão');
}
