class AppException implements Exception {
  const AppException(this.message, {this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() => message;
}

String friendlyError(Object error) {
  final text = error.toString();
  if (text.contains('Invalid login credentials')) {
    return 'E-mail ou senha inválidos.';
  }
  if (text.contains('Email not confirmed')) {
    return 'Confirme seu e-mail antes de entrar.';
  }
  if (text.contains('User already registered')) {
    return 'Este e-mail já está cadastrado.';
  }
  if (text.contains('Unable to validate email address')) {
    return 'Informe um e-mail válido.';
  }
  if (text.contains('Signups not allowed')) {
    return 'O cadastro está temporariamente desativado. Fale com o suporte.';
  }
  if (text.contains('Password should be at least')) {
    return 'A senha precisa ter pelo menos 6 caracteres.';
  }
  if (text.contains('Email link is invalid or has expired')) {
    return 'O link expirou. Solicite um novo e-mail.';
  }
  if (text.contains('over_email_send_rate_limit') ||
      text.contains('email rate limit exceeded') ||
      text.contains('Email rate limit exceeded')) {
    return 'Limite de envio de e-mails atingido. Aguarde cerca de 1 hora e tente novamente.';
  }
  if (text.contains('429') || text.contains('rate limit')) {
    return 'Muitas tentativas em pouco tempo. Aguarde alguns minutos e tente novamente.';
  }
  if (text.contains('JWT expired')) {
    return 'Sua sessão expirou. Entre novamente.';
  }
  if (text.contains('SocketException') || text.contains('Failed host lookup')) {
    return 'Sem conexão com a internet.';
  }
  if (text.contains('duplicate key')) {
    return 'Este registro já existe.';
  }
  if (text.contains('row-level security')) {
    return 'Você não tem permissão para esta ação.';
  }
  return text.replaceFirst('Exception: ', '').trim();
}
