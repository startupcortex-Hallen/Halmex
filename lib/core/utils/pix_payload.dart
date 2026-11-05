class PixPayload {
  const PixPayload._();

  static String build({
    required String key,
    required String merchantName,
    required String merchantCity,
    int? amountCents,
    String? txid,
  }) {
    final normalizedName = _sanitize(merchantName, 25);
    final normalizedCity = _sanitize(merchantCity, 15);
    final normalizedTxid = _sanitize(txid ?? '***', 25);
    final amount = amountCents == null ? '' : (amountCents / 100).toStringAsFixed(2);

    final merchantAccount = _field('00', 'br.gov.bcb.pix') + _field('01', key);
    final additionalData = _field('05', normalizedTxid);

    final payload = StringBuffer()
      ..write(_field('00', '01'))
      ..write(_field('26', merchantAccount))
      ..write(_field('52', '0000'))
      ..write(_field('53', '986'));
    if (amount.isNotEmpty) {
      payload.write(_field('54', amount));
    }
    payload
      ..write(_field('58', 'BR'))
      ..write(_field('59', normalizedName))
      ..write(_field('60', normalizedCity))
      ..write(_field('62', additionalData))
      ..write('6304');

    final crc = _crc16(payload.toString());
    return '${payload.toString()}${crc.toRadixString(16).toUpperCase().padLeft(4, '0')}';
  }

  static String _field(String id, String value) =>
      '$id${value.length.toString().padLeft(2, '0')}$value';

  static String _sanitize(String value, int maxLength) {
    final normalized = value
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9 ]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return normalized.length > maxLength ? normalized.substring(0, maxLength) : normalized;
  }

  static int _crc16(String value) {
    var crc = 0xFFFF;
    for (final codeUnit in value.codeUnits) {
      crc ^= codeUnit << 8;
      for (var bit = 0; bit < 8; bit++) {
        crc = (crc & 0x8000) != 0 ? ((crc << 1) ^ 0x1021) : (crc << 1);
        crc &= 0xFFFF;
      }
    }
    return crc;
  }
}
