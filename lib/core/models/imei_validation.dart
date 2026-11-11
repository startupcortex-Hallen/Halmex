class ImeiValidation {
  const ImeiValidation({
    required this.result,
    required this.regular,
    required this.provider,
    this.isFallback = false,
  });

  final String result;
  final bool? regular;
  final String provider;
  final bool isFallback;

  String get providerLabel {
    return switch (provider) {
      'infosimples' => 'Consulta oficial Infosimples',
      'local' => 'Verificação local do dígito verificador',
      'demo' => 'Ambiente de demonstração',
      _ => provider,
    };
  }

  bool get isConfirmedRegular => regular == true;
  bool get isConfirmedIrregular => regular == false;
  bool get isInconclusive => regular == null;
}
