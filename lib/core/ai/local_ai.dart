class LocalAi {
  const LocalAi._();

  static String adCopy({
    required String product,
    required String condition,
    required String price,
    required String platform,
    String? details,
  }) {
    final extra = (details == null || details.trim().isEmpty) ? '' : '\n\n${details.trim()}';
    return '''$product — $condition

$price à vista, com procedência conferida e IMEI validado.

• Aparelho revisado e pronto para uso
• Aceito troca com volta em dinheiro
• Entrega combinada no WhatsApp
• Garantia de 30 dias$extra

Chame no direct para ver fotos e combinar a entrega. $platform''';
  }

  static String assistantReply(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('iphone 11')) {
      return 'Boa oportunidade. Se o aparelho estiver com bateria acima de 85% e Face ID funcionando, eu começaria oferecendo R\$ 480 e aceitaria até R\$ 560. Destaque que você paga à vista e resolve na hora.';
    }
    if (lower.contains('troca')) {
      return 'Deixe claro o valor do seu aparelho e o quanto falta em dinheiro. Peça fotos do estado real e confirme IMEI antes de fechar. Uma contraproposta objetiva funciona melhor que justificar demais.';
    }
    if (lower.contains('desconto') || lower.contains('contraproposta')) {
      return 'Use o preço médio da região como âncora: “Vi modelos parecidos entre R\$ 650 e R\$ 720. Consigo fechar hoje por R\$ 550, pagando à vista.”';
    }
    return 'Posso ajudar com três coisas: argumentos de negociação, contraproposta e resposta inicial. Me diga o modelo, o preço pedido e o estado do aparelho para eu montar a melhor abordagem.';
  }

  static ({String result, bool? regular}) imei(String imei) {
    final digits = imei.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 15 || !_validLuhn(digits)) {
      return (
        result: 'IMEI inválido: o dígito verificador não confere. Confira os 15 números antes de comprar.',
        regular: false,
      );
    }
    return (
      result: 'IMEI válido no dígito verificador. A consulta oficial de restrições não está configurada neste ambiente.',
      regular: null,
    );
  }

  static bool _validLuhn(String imei) {
    var sum = 0;
    for (var index = 0; index < 15; index++) {
      var digit = int.parse(imei[14 - index]);
      if (index.isOdd) {
        digit *= 2;
        if (digit > 9) digit -= 9;
      }
      sum += digit;
    }
    return sum % 10 == 0;
  }
}
