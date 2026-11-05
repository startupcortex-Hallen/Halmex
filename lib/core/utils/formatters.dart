import 'package:intl/intl.dart';

class Formatters {
  const Formatters._();

  static final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  static final _compact = NumberFormat.compactCurrency(locale: 'pt_BR', symbol: 'R\$');
  static final _date = DateFormat('dd/MM/yyyy', 'pt_BR');
  static final _dateTime = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
  static final _monthYear = DateFormat('MMMM/yyyy', 'pt_BR');
  static final _shortMonth = DateFormat('MMM', 'pt_BR');
  static final _weekday = DateFormat('EEEE', 'pt_BR');

  static String currency(int cents) => _currency.format(cents / 100);
  static String compactCurrency(int cents) => _compact.format(cents / 100);
  static String signedCurrency(int cents) =>
      '${cents >= 0 ? '+' : '-'}${_currency.format(cents.abs() / 100)}';
  static String date(DateTime value) => _date.format(value);
  static String dateTime(DateTime value) => _dateTime.format(value);
  static String monthYear(DateTime value) => _monthYear.format(value);
  static String shortMonth(DateTime value) => _shortMonth.format(value);
  static String weekday(DateTime value) => _weekday.format(value);
  static String time(DateTime value) => DateFormat('HH:mm', 'pt_BR').format(value);

  static String percent(double value, {int decimals = 0}) =>
      '${value.toStringAsFixed(decimals).replaceAll('.', ',')}%';

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static String phone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11) {
      return '(${digits.substring(0, 2)}) ${digits.substring(2, 7)}-${digits.substring(7)}';
    }
    if (digits.length == 10) {
      return '(${digits.substring(0, 2)}) ${digits.substring(2, 6)}-${digits.substring(6)}';
    }
    return raw;
  }

  static String cpf(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 11) return raw;
    return '${digits.substring(0, 3)}.${digits.substring(3, 6)}.${digits.substring(6, 9)}-${digits.substring(9)}';
  }

  static String imei(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 15) return raw;
    return '${digits.substring(0, 2)}-${digits.substring(2, 8)}-${digits.substring(8, 14)}-${digits.substring(14)}';
  }

  static int parseCurrencyToCents(String value) {
    final cleaned = value
        .replaceAll('R\$', '')
        .replaceAll('.', '')
        .replaceAll(',', '.')
        .replaceAll(RegExp(r'[^0-9.]'), '')
        .trim();
    if (cleaned.isEmpty) return 0;
    final parsed = double.tryParse(cleaned);
    if (parsed == null) return 0;
    return (parsed * 100).round();
  }

  static String centsToInput(int cents) =>
      (cents / 100).toStringAsFixed(2).replaceAll('.', ',');

  static String monthRange(DateTime from, DateTime to) {
    final sameMonth = from.year == to.year && from.month == to.month;
    if (sameMonth) {
      return '${DateFormat('dd').format(from)} - ${DateFormat('dd').format(to)} de ${DateFormat('MMM, yyyy', 'pt_BR').format(to)}';
    }
    return '${_date.format(from)} - ${_date.format(to)}';
  }
}
