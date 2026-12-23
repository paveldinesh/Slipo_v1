/// Pure Dart on-device receipt parser (no Flutter imports).
/// Extracts TOTAL, STORE, DATE, and CATEGORY from ML Kit text blocks/lines.
class OcrBoxLine {
  final String text;
  final double left;
  final double top;
  final double bottom;

  const OcrBoxLine({
    required this.text,
    required this.left,
    required this.top,
    required this.bottom,
  });

  double get centerY => (top + bottom) / 2.0;
  double get height => (bottom - top).abs();
}

class ParsedLineItem {
  final String name;
  final double? quantity;
  final double? rate;
  final double amount;

  const ParsedLineItem({
    required this.name,
    this.quantity,
    this.rate,
    required this.amount,
  });
}

class ParsedBill {
  final double? total;
  final double? tax;
  final double? roundOff;
  final String? store;
  final DateTime? date;
  final String category;
  final bool checkTotal;
  final bool hasWarrantySignal;
  final int? warrantyMonths;
  final List<ParsedLineItem> items;

  const ParsedBill({
    this.total,
    this.tax,
    this.roundOff,
    this.store,
    this.date,
    this.category = 'Other',
    this.checkTotal = false,
    this.hasWarrantySignal = false,
    this.warrantyMonths,
    this.items = const [],
  });
}

class TotalParser {
  static const List<String> categories = [
    'Food',
    'Electronics',
    'Fashion',
    'Grocery',
    'Travel',
    'Health',
    'Other',
  ];

  static final _skipTotalLine = RegExp(
    r'\b(sub\s*total|subtotal|tax|vat|gst|cgst|sgst|igst|discount|change|cash|tendered|tip|round\s*off|savings|items|qty|total\s*tax|total\s*items|total\s*qty|eur)\b',
    caseSensitive: false,
  );

  static final _priority1Total = RegExp(
    r'\b(grand\s*total|net\s*amount|net\s*payable|amount\s*payable|total\s*payable|amount\s*due|balance\s*due|total\s*due|amount\s*to\s*pay|to\s*pay|payable|amount\s*paid|paid\s*amount|bill\s*amount|invoice\s*total|card\s*charged|balance\s*paid|total\s*a\s*pagar)\b',
    caseSensitive: false,
  );

  static final _priority2Total = RegExp(
    r'\b(total\s*amt|total|amt|amount)\b',
    caseSensitive: false,
  );

  static final _numberPattern = RegExp(r'(\d{1,3}(?:,\d{2,3})+(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)');

  static const Map<String, ({String name, String category})> _storeLookup = {
    'starbucks': (name: 'STARBUCKS', category: 'Food'),
    'starbuck': (name: 'STARBUCKS', category: 'Food'),
    'mcdonald': (name: 'MCDONALDS', category: 'Food'),
    'domino': (name: 'DOMINOS', category: 'Food'),
    'swiggy': (name: 'SWIGGY', category: 'Food'),
    'zomato': (name: 'ZOMATO', category: 'Food'),
    'dhe puttu': (name: 'DHE PUTTU', category: 'Food'),
    'shell': (name: 'SHELL', category: 'Travel'),
    'indian oil': (name: 'INDIAN OIL', category: 'Travel'),
    'indianoil': (name: 'INDIAN OIL', category: 'Travel'),
    'hpcl': (name: 'HPCL', category: 'Travel'),
    'bpcl': (name: 'BPCL', category: 'Travel'),
    'uber': (name: 'UBER', category: 'Travel'),
    'ola': (name: 'OLA', category: 'Travel'),
    'apollo': (name: 'APOLLO PHARMACY', category: 'Health'),
    'ap0llo': (name: 'APOLLO PHARMACY', category: 'Health'),
    'medplus': (name: 'MEDPLUS', category: 'Health'),
    'dmart': (name: 'DMART', category: 'Grocery'),
    'd-mart': (name: 'DMART', category: 'Grocery'),
    'reliance fresh': (name: 'RELIANCE FRESH', category: 'Grocery'),
    'bigbasket': (name: 'BIGBASKET', category: 'Grocery'),
    'croma': (name: 'CROMA', category: 'Electronics'),
  };

  /// Rebuilds rows from ML Kit bounding boxes: lines whose vertical centres
  /// are within half a line height are grouped and sorted left-to-right.
  static List<String> rebuildRowsFromBoxes(List<OcrBoxLine> lines) {
    if (lines.isEmpty) return const [];
    final sorted = List<OcrBoxLine>.from(lines)
      ..sort((a, b) => a.centerY.compareTo(b.centerY));

    final rows = <List<OcrBoxLine>>[];
    for (final line in sorted) {
      if (line.text.trim().isEmpty) continue;
      if (rows.isNotEmpty) {
        final anchor = rows.last.first;
        final halfH = (anchor.height > 0 ? anchor.height : 12.0) * 0.5;
        if ((line.centerY - anchor.centerY).abs() <= halfH) {
          rows.last.add(line);
          continue;
        }
      }
      rows.add([line]);
    }

    return rows
        .map((row) {
          row.sort((a, b) => a.left.compareTo(b.left));
          return row.map((l) => l.text.trim()).where((t) => t.isNotEmpty).join(' ');
        })
        .where((r) => r.isNotEmpty)
        .toList();
  }

  /// Repairs O->0 and leading S->5 only before digits and a decimal point.
  static String repairOcrDigits(String input) {
    return input
        .replaceAllMapped(RegExp(r'\b[Ss](?=\d*\.\d)'), (_) => '5')
        .replaceAllMapped(RegExp(r'(?<=\d)[Oo]+(?=(?:\d|\.\d))'), (m) => '0' * m[0]!.length)
        .replaceAllMapped(RegExp(r'[Oo]+(?=\d+\.\d)'), (m) => '0' * m[0]!.length);
  }

  static double? _parseLastNumber(String line) {
    final repaired = repairOcrDigits(line);
    final matches = _numberPattern.allMatches(repaired).toList();
    if (matches.isEmpty) return null;
    final val = double.tryParse(matches.last.group(1)!.replaceAll(',', ''));
    return (val != null && val > 0) ? val : null;
  }

  static double? _parseFirstNumber(String line) {
    final repaired = repairOcrDigits(line);
    final match = _numberPattern.firstMatch(repaired);
    if (match == null) return null;
    final val = double.tryParse(match.group(1)!.replaceAll(',', ''));
    return (val != null && val > 0) ? val : null;
  }

  /// Extracts bottom-most strong total match only (used for Pass B bottom-40% crop).
  static double? parseStrongTotal(List<String> rows) =>
      _findBottomMatch(rows, _priority1Total);

  static double? _findBottomMatch(List<String> rows, RegExp pattern) {
    for (int i = rows.length - 1; i >= 0; i--) {
      final line = rows[i];
      if (_skipTotalLine.hasMatch(line)) continue;
      if (pattern.hasMatch(line)) {
        final sameLine = _parseLastNumber(line);
        if (sameLine != null) return sameLine;
        if (i + 1 < rows.length && !_skipTotalLine.hasMatch(rows[i + 1])) {
          final nextLine = _parseFirstNumber(rows[i + 1]);
          if (nextLine != null) return nextLine;
        }
      }
    }
    return null;
  }

  /// Extracts printed TOTAL (bottom-most strong match, else bottom-most weak match).
  /// Never computes from items.
  static double? parseTotal(List<String> rows) {
    return _findBottomMatch(rows, _priority1Total) ??
        _findBottomMatch(rows, _priority2Total);
  }

  static double? parseTax(List<String> rows) {
    double sum = 0.0;
    bool found = false;
    for (final line in rows) {
      final lower = line.toLowerCase();
      if (RegExp(r'\b(cgst|sgst|igst|vat|gst)\b').hasMatch(lower) &&
          !lower.contains('gstin')) {
        final val = _parseLastNumber(line);
        if (val != null) {
          sum += val;
          found = true;
        }
      }
    }
    return found ? double.parse(sum.toStringAsFixed(2)) : null;
  }

  static double? parseRoundOff(List<String> rows) {
    final re = RegExp(r'(-?\d+(?:\.\d{1,2})?)');
    for (final line in rows) {
      if (RegExp(r'\bround\s*off\b', caseSensitive: false).hasMatch(line)) {
        final matches = re.allMatches(line).toList();
        if (matches.isNotEmpty) {
          return double.tryParse(matches.last.group(1)!);
        }
      }
    }
    return null;
  }

  static double? amountInWordsToNumber(String? words) {
    if (words == null || words.trim().isEmpty) return null;
    const ones = <String, int>{
      'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
      'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11,
      'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
      'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
    };
    const tens = <String, int>{
      'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50,
      'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
    };
    const scales = <String, int>{
      'hundred': 100, 'thousand': 1000, 'lakh': 100000, 'crore': 10000000,
    };
    final tokens = words
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty && t != 'and' && t != 'rupees' && t != 'inr' && t != 'only');

    int total = 0;
    int current = 0;
    bool matched = false;
    for (final t in tokens) {
      if (ones.containsKey(t)) {
        current += ones[t]!;
        matched = true;
      } else if (tens.containsKey(t)) {
        current += tens[t]!;
        matched = true;
      } else if (t == 'hundred') {
        current = (current == 0 ? 1 : current) * 100;
        matched = true;
      } else if (scales.containsKey(t)) {
        current = (current == 0 ? 1 : current) * scales[t]!;
        total += current;
        current = 0;
        matched = true;
      }
    }
    return matched ? (total + current).toDouble() : null;
  }

  static String? _extractAmountInWords(List<String> rows) {
    final re = RegExp(
      r'(?:inr|rupees|amount\s+in\s+words)[:\s\-]*([A-Za-z\s]+?\bonly\b)',
      caseSensitive: false,
    );
    for (final row in rows) {
      final m = re.firstMatch(row);
      if (m != null) return m.group(1)?.trim();
    }
    return null;
  }

  static ({String? store, String? category}) _lookupStore(List<String> rows) {
    final top = rows.take(6).toList();
    for (final row in top) {
      final lower = row.toLowerCase();
      for (final entry in _storeLookup.entries) {
        if (lower.contains(entry.key)) {
          return (store: entry.value.name, category: entry.value.category);
        }
      }
    }

    final nonNumeric = top.where((r) => RegExp(r'[A-Za-z]').hasMatch(r) && !RegExp(r'^\d+$').hasMatch(r)).toList();
    if (nonNumeric.isEmpty) return (store: null, category: null);

    final upper = nonNumeric.where((r) => r == r.toUpperCase()).toList();
    return (store: (upper.isNotEmpty ? upper.first : nonNumeric.first).trim(), category: null);
  }

  static DateTime? parseDate(List<String> rows, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final endOfToday = DateTime(ref.year, ref.month, ref.day, 23, 59, 59);
    final tenYearsAgo = DateTime(ref.year - 10, ref.month, ref.day);
    final dateRe = RegExp(r'\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})\b');
    final printedRe = RegExp(r'\bprinted(\s+(on|at))?\b', caseSensitive: false);
    final labelRe = RegExp(r'\b(bill\s+date|invoice\s+date|date|dt)\b', caseSensitive: false);

    DateTime? tryParseMatch(RegExpMatch m) {
      final day = int.tryParse(m.group(1)!);
      final month = int.tryParse(m.group(2)!);
      var year = int.tryParse(m.group(3)!);
      if (day == null || month == null || year == null) return null;
      if (year < 100) year += 2000;
      if (month < 1 || month > 12 || day < 1 || day > 31) return null;
      final candidate = DateTime(year, month, day);
      if (candidate.isAfter(endOfToday) || candidate.isBefore(tenYearsAgo)) {
        return null;
      }
      return candidate;
    }

    for (final row in rows) {
      if (printedRe.hasMatch(row)) continue;
      if (!labelRe.hasMatch(row)) continue;
      final m = dateRe.firstMatch(row);
      if (m == null) continue;
      final parsed = tryParseMatch(m);
      if (parsed != null) return parsed;
    }
    return null;
  }

  static String assignCategory(String? store, List<String> rows) {
    if (store != null) {
      final lowerStore = store.toLowerCase();
      for (final entry in _storeLookup.entries) {
        if (lowerStore.contains(entry.key)) return entry.value.category;
      }
    }
    final text = rows.join(' ').toLowerCase();
    if (RegExp(r'\b(restaurant|hotel|cafe|coffee|food|biryani|thali|kitchen)\b').hasMatch(text)) {
      return 'Food';
    }
    if (RegExp(r'\b(mart|grocery|groceries|supermarket|kirana)\b').hasMatch(text)) {
      return 'Grocery';
    }
    if (RegExp(r'\b(fuel|petrol|diesel|uber|ola|cab|flight|travel)\b').hasMatch(text)) {
      return 'Travel';
    }
    if (RegExp(r'\b(pharmacy|medical|clinic|hospital|chemist)\b').hasMatch(text)) {
      return 'Health';
    }
    if (RegExp(r'\b(electronics|mobile|laptop|appliance)\b').hasMatch(text)) {
      return 'Electronics';
    }
    if (RegExp(r'\b(fashion|apparel|clothing|garments)\b').hasMatch(text)) {
      return 'Fashion';
    }
    return 'Other';
  }

  static bool hasWarrantySignal(List<String> rows) {
    final text = rows.join(' ');
    return RegExp(
      r'\b(warranty|guarantee|serial|model|expires|valid\s+until|imei|months\s*warranty|year\s*warranty)\b',
      caseSensitive: false,
    ).hasMatch(text);
  }

  static int? extractWarrantyMonths(List<String> rows) {
    final text = rows.join(' ');
    final yr = RegExp(r'(\d+)\s*years?', caseSensitive: false).firstMatch(text);
    if (yr != null) {
      final n = int.tryParse(yr.group(1)!);
      if (n != null && n > 0) return n * 12;
    }
    final mo = RegExp(r'(\d+)\s*months?', caseSensitive: false).firstMatch(text);
    if (mo != null) {
      final n = int.tryParse(mo.group(1)!);
      if (n != null && n > 0) return n;
    }
    return null;
  }

  static ParsedBill parseTwoPass(
    List<String> passARows,
    List<String> passBRows, {
    DateTime? now,
  }) {
    final passBStrong = parseStrongTotal(passBRows);
    final total = passBStrong ?? parseTotal(passARows);
    final words = _extractAmountInWords(passBRows) ?? _extractAmountInWords(passARows);
    final wordsNum = amountInWordsToNumber(words);
    final checkTotal = total != null && wordsNum != null && (wordsNum - total).abs() > 1.00;

    final storeInfo = _lookupStore(passARows);
    final category = storeInfo.category ?? assignCategory(storeInfo.store, passARows);
    final date = parseDate(passARows, now: now);
    final tax = parseTax(passARows);
    final roundOff = parseRoundOff(passARows);
    final warrantySignal = total == null && hasWarrantySignal(passARows);
    final warrantyMonths = warrantySignal ? extractWarrantyMonths(passARows) : null;
    final items = parseLineItems(passARows);

    return ParsedBill(
      total: total,
      tax: tax,
      roundOff: roundOff,
      store: storeInfo.store,
      date: date,
      category: category,
      checkTotal: checkTotal,
      hasWarrantySignal: warrantySignal,
      warrantyMonths: warrantyMonths,
      items: items,
    );
  }

  /// Extracts printed line items (name, optional qty, optional rate, printed amount).
  /// Never computes values from items.
  static List<ParsedLineItem> parseLineItems(List<String> rows) {
    final skipRe = RegExp(
      r'\b(total|sub\s*total|subtotal|net\s*amount|grand\s*total|payable|balance|round\s*off|tax|cgst|sgst|igst|vat|gst|discount|cash|change|card|upi|invoice|bill\s*no|date|time|tel|phone|gstin|thank\s*you)\b',
      caseSensitive: false,
    );
    // Pattern: NAME  QTY  RATE  AMOUNT
    final qtyRateAmountRe = RegExp(
      r'^(.+?)\s+(\d+(?:\.\d+)?)\s+(\d+(?:\.\d{1,2})?)\s+(\d+(?:,\d{3})*\.\d{2})\s*$',
    );
    // Pattern: NAME  AMOUNT
    final nameAmountRe = RegExp(
      r'^(.+?)\s+(\d+(?:,\d{3})*\.\d{2})\s*$',
    );

    final out = <ParsedLineItem>[];
    for (final raw in rows) {
      final line = raw.trim();
      if (line.length < 4 || skipRe.hasMatch(line)) continue;

      final m3 = qtyRateAmountRe.firstMatch(line);
      if (m3 != null) {
        final name = m3.group(1)!.trim();
        if (name.length < 2 || RegExp(r'^\d+$').hasMatch(name)) continue;
        final qty = double.tryParse(m3.group(2)!);
        final rate = double.tryParse(m3.group(3)!);
        final amount = double.tryParse(m3.group(4)!.replaceAll(',', ''));
        if (amount != null && amount > 0) {
          out.add(ParsedLineItem(name: name, quantity: qty, rate: rate, amount: amount));
        }
        continue;
      }

      final m1 = nameAmountRe.firstMatch(line);
      if (m1 != null) {
        final name = m1.group(1)!.trim();
        if (name.length < 2 || RegExp(r'^\d+$').hasMatch(name)) continue;
        final amount = double.tryParse(m1.group(2)!.replaceAll(',', ''));
        if (amount != null && amount > 0) {
          out.add(ParsedLineItem(name: name, amount: amount));
        }
      }
    }
    return out;
  }

  static ParsedBill parseRows(List<String> rows, {DateTime? now}) =>
      parseTwoPass(rows, const [], now: now);
}
