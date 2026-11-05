enum DocumentCategory { sale, fiado, serviceOrder, misc }

class DocumentTemplate {
  const DocumentTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.iconName,
  });

  final String id;
  final String title;
  final String description;
  final DocumentCategory category;
  final String iconName;

  static const catalog = <DocumentTemplate>[
    DocumentTemplate(
      id: 'purchase_receipt',
      title: 'Recibo de Compra e Venda',
      description: 'Comprovante formal de uma venda, com vendedor, comprador e produto.',
      category: DocumentCategory.sale,
      iconName: 'receipt',
    ),
    DocumentTemplate(
      id: 'warranty_term',
      title: 'Termo de Garantia',
      description: 'Prazo e condições da garantia de uma venda, por escrito.',
      category: DocumentCategory.sale,
      iconName: 'shield',
    ),
    DocumentTemplate(
      id: 'trade_term',
      title: 'Termo de Troca',
      description: 'Registra o item recebido como parte do pagamento numa venda.',
      category: DocumentCategory.sale,
      iconName: 'swap',
    ),
    DocumentTemplate(
      id: 'fiado_term',
      title: 'Termo de Fiado',
      description: 'Confissão de dívida com o plano de parcelas, para o cliente assinar.',
      category: DocumentCategory.fiado,
      iconName: 'handshake',
    ),
    DocumentTemplate(
      id: 'fiado_receipt',
      title: 'Recibo de Quitação',
      description: 'Comprovante de pagamento de parcela ou quitação total de um fiado.',
      category: DocumentCategory.fiado,
      iconName: 'checkCircle',
    ),
    DocumentTemplate(
      id: 'service_entry',
      title: 'Comprovante de Entrada',
      description: 'Via da OS: cliente, bem e serviço combinado, para assinar ao receber o aparelho.',
      category: DocumentCategory.serviceOrder,
      iconName: 'clipboard',
    ),
    DocumentTemplate(
      id: 'simple_receipt',
      title: 'Recibo Simples',
      description: 'Comprovante genérico de pagamento recebido.',
      category: DocumentCategory.misc,
      iconName: 'file',
    ),
    DocumentTemplate(
      id: 'signal_receipt',
      title: 'Recibo de Sinal',
      description: 'Comprovante de sinal (arras) dado numa negociação.',
      category: DocumentCategory.misc,
      iconName: 'handCoins',
    ),
    DocumentTemplate(
      id: 'provenance',
      title: 'Declaração de Procedência',
      description: 'Sua proteção ao comprar de particular: declare a origem do aparelho.',
      category: DocumentCategory.misc,
      iconName: 'shieldCheck',
    ),
  ];
}
