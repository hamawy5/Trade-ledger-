import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final NumberFormat _whole = NumberFormat('#,##0', 'en_US');
  static final NumberFormat _decimal = NumberFormat('#,##0.00', 'en_US');
  static final DateFormat _shortDate = DateFormat('MMM d, y');
  static final DateFormat _dayMonth = DateFormat('MMM d');
  static final DateFormat _dateTime = DateFormat('MMM d, y · HH:mm');

  /// Formats an ETB amount cleanly, omitting `.00` for whole Birr values.
  static String etb(double amount, {bool showSign = false}) {
    final abs = amount.abs();
    final hasDecimals = (abs - abs.roundToDouble()).abs() > 0.005;
    final formatted = hasDecimals ? _decimal.format(abs) : _whole.format(abs);
    if (amount < -0.005) return '-$formatted ETB';
    if (showSign && amount > 0.005) return '+$formatted ETB';
    return '$formatted ETB';
  }

  static String numberOnly(double amount) {
    final abs = amount.abs();
    final hasDecimals = (abs - abs.roundToDouble()).abs() > 0.005;
    return hasDecimals ? _decimal.format(abs) : _whole.format(abs);
  }

  /// Compact ETB format for tight KPI pills (e.g. `185K ETB`).
  static String etbCompact(double amount) {
    final abs = amount.abs();
    final sign = amount < -0.005 ? '-' : '';
    if (abs >= 1000000) {
      return '$sign${(abs / 1000000).toStringAsFixed(2)}M ETB';
    }
    if (abs >= 10000) {
      return '$sign${(abs / 1000).toStringAsFixed(1)}K ETB';
    }
    return etb(amount);
  }

  static String shortDate(DateTime date) => _shortDate.format(date);

  static String dayMonth(DateTime date) => _dayMonth.format(date);

  static String dateTime(DateTime date) => _dateTime.format(date);

  static String initials(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[^A-Za-z0-9\u1200-\u137F\s]'), ' ')
        .trim();
    final parts = cleaned
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.characters.take(2).join().toUpperCase();
    }
    return '${parts.first.characters.first}${parts[1].characters.first}'
        .toUpperCase();
  }
}

extension _StringChars on String {
  Iterable<String> get characters sync* {
    for (final rune in runes) {
      yield String.fromCharCode(rune);
    }
  }
}
