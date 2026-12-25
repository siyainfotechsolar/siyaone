import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _inrCompactFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _qtyFormat = NumberFormat('#,##0.##', 'en_IN');

  static final DateFormat _displayDate = DateFormat('dd MMM yyyy');
  static final DateFormat _isoDate = DateFormat('yyyy-MM-dd');

  static String currency(double value) {
    final safe = value.isNaN || value.isInfinite ? 0.0 : value;
    return _inrFormat.format(safe);
  }

  static String currencyCompact(double value) {
    final safe = value.isNaN || value.isInfinite ? 0.0 : value;
    if ((safe - safe.roundToDouble()).abs() < 0.005) {
      return _inrCompactFormat.format(safe);
    }
    return _inrFormat.format(safe);
  }

  static String quantity(double value) {
    final safe = value.isNaN || value.isInfinite ? 0.0 : value;
    return _qtyFormat.format(safe);
  }

  static String dateDisplay(DateTime date) => _displayDate.format(date);

  static String dateDisplayFromIso(String? iso) {
    if (iso == null || iso.trim().isEmpty) return '-';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return _displayDate.format(parsed);
  }

  static String dateIso(DateTime date) => _isoDate.format(date);

  static double round2(double value) {
    if (value.isNaN || value.isInfinite) return 0.0;
    return (value * 100).roundToDouble() / 100.0;
  }

  static String amountInWords(double amount) {
    if (amount <= 0) return 'Zero Rupees Only';
    final int rupees = amount.floor();
    final int paise = ((amount - rupees) * 100).round();

    final rupeeWords = _convertNumberToIndianWords(rupees);
    if (paise > 0) {
      final paiseWords = _convertNumberToIndianWords(paise);
      return '$rupeeWords Rupees and $paiseWords Paise Only';
    }
    return '$rupeeWords Rupees Only';
  }

  static String _convertNumberToIndianWords(int number) {
    if (number == 0) return 'Zero';

    const units = [
      '',
      'One',
      'Two',
      'Three',
      'Four',
      'Five',
      'Six',
      'Seven',
      'Eight',
      'Nine',
      'Ten',
      'Eleven',
      'Twelve',
      'Thirteen',
      'Fourteen',
      'Fifteen',
      'Sixteen',
      'Seventeen',
      'Eighteen',
      'Nineteen',
    ];
    const tens = [
      '',
      '',
      'Twenty',
      'Thirty',
      'Forty',
      'Fifty',
      'Sixty',
      'Seventy',
      'Eighty',
      'Ninety',
    ];

    String twoDigits(int n) {
      if (n < 20) return units[n];
      final t = tens[n ~/ 10];
      final u = units[n % 10];
      return u.isEmpty ? t : '$t $u';
    }

    String threeDigits(int n) {
      final h = n ~/ 100;
      final rem = n % 100;
      if (h == 0) return twoDigits(rem);
      if (rem == 0) return '${units[h]} Hundred';
      return '${units[h]} Hundred ${twoDigits(rem)}';
    }

    final parts = <String>[];
    final crore = number ~/ 10000000;
    var rem = number % 10000000;
    final lakh = rem ~/ 100000;
    rem %= 100000;
    final thousand = rem ~/ 1000;
    rem %= 1000;

    if (crore > 0) parts.add('${_convertNumberToIndianWords(crore)} Crore');
    if (lakh > 0) parts.add('${twoDigits(lakh)} Lakh');
    if (thousand > 0) parts.add('${twoDigits(thousand)} Thousand');
    if (rem > 0) parts.add(threeDigits(rem));

    return parts.join(' ').trim();
  }
}
