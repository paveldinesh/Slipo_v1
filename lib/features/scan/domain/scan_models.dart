/// Quality metrics for a captured receipt photo.
class ImageQualityResult {
  final double luminance;
  final double variance;
  final double glareRatio;

  const ImageQualityResult({
    required this.luminance,
    required this.variance,
    this.glareRatio = 0.0,
  });

  static const double minLuminance = 35.0;
  static const double minVariance = 15.0;
  static const double maxGlareRatio = 0.25;

  bool get isTooDark => luminance < minLuminance;
  bool get isTooBlurry => variance < minVariance;
  bool get hasGlare => glareRatio > maxGlareRatio;
  bool get isReadable => !isTooDark && !isTooBlurry && !hasGlare;

  String? get failureHint {
    if (isTooDark) return 'Too dark — move to better light';
    if (hasGlare) return 'Too much glare — reduce glare and tilt slightly';
    if (isTooBlurry) return 'Too blurry — move closer and hold steady';
    return null;
  }
}

class ScanItem {
  final String name;
  final int quantity;
  final double? rate;
  final double? amount;

  const ScanItem({
    required this.name,
    this.quantity = 1,
    this.rate,
    this.amount,
  });

  bool get needsCheck => amount == null || amount! <= 0;

  ScanItem copyWith({
    String? name,
    int? quantity,
    double? rate,
    double? amount,
    bool clearAmount = false,
  }) {
    return ScanItem(
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      rate: rate ?? this.rate,
      amount: clearAmount ? null : (amount ?? this.amount),
    );
  }

  static const int maxNameLength = 120;

  static String? _trimText(dynamic value, int maxLen) {
    if (value is! String) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.length > maxLen ? trimmed.substring(0, maxLen) : trimmed;
  }

  static double? _toNum(dynamic value) {
    if (value is num && value.isFinite) return value.toDouble();
    if (value is String) {
      return double.tryParse(value.replaceAll(',', '').trim());
    }
    return null;
  }

  static Map<String, dynamic> _remapTypos(Map<String, dynamic> raw) {
    const typos = {'amout': 'amount', 'marchant': 'merchant', 'catagory': 'category'};
    final out = <String, dynamic>{};
    for (final entry in raw.entries) {
      final key = typos[entry.key] ?? entry.key;
      out.putIfAbsent(key, () => entry.value);
    }
    return out;
  }

  factory ScanItem.fromJson(Map<String, dynamic> raw) {
    final json = _remapTypos(raw);
    final qty = _toNum(json['quantity'])?.toInt() ?? 1;
    final rate = _toNum(json['rate']);
    final amount = _toNum(json['amount']);
    return ScanItem(
      name: _trimText(json['name'], maxNameLength) ?? '',
      quantity: qty > 0 ? qty : 1,
      rate: rate,
      amount: amount,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'quantity': quantity,
        'rate': rate,
        'amount': amount,
      };
}

class ScanResult {
  final String billType;
  final String? merchant;
  final String? billNo;
  final String? date;
  final List<ScanItem> items;
  final double? tax;
  final double? roundOff;
  final double? totalAmount;
  final String? amountInWords;
  final int? itemsPrintedCount;
  final int? warrantyMonths;
  final bool isOfflineDraft;
  final bool isManualEntry;
  final List<String> imagePaths;

  const ScanResult({
    this.billType = 'other',
    this.merchant,
    this.billNo,
    this.date,
    this.items = const [],
    this.tax,
    this.roundOff,
    this.totalAmount,
    this.amountInWords,
    this.itemsPrintedCount,
    this.warrantyMonths,
    this.isOfflineDraft = false,
    this.isManualEntry = false,
    this.imagePaths = const [],
  });

  bool get isWarranty => billType == 'warranty';

  ScanResult copyWith({
    String? billType,
    String? merchant,
    String? billNo,
    String? date,
    List<ScanItem>? items,
    double? tax,
    double? roundOff,
    double? totalAmount,
    String? amountInWords,
    int? itemsPrintedCount,
    int? warrantyMonths,
    bool? isOfflineDraft,
    bool? isManualEntry,
    List<String>? imagePaths,
  }) {
    return ScanResult(
      billType: billType ?? this.billType,
      merchant: merchant ?? this.merchant,
      billNo: billNo ?? this.billNo,
      date: date ?? this.date,
      items: items ?? this.items,
      tax: tax ?? this.tax,
      roundOff: roundOff ?? this.roundOff,
      totalAmount: totalAmount ?? this.totalAmount,
      amountInWords: amountInWords ?? this.amountInWords,
      itemsPrintedCount: itemsPrintedCount ?? this.itemsPrintedCount,
      warrantyMonths: warrantyMonths ?? this.warrantyMonths,
      isOfflineDraft: isOfflineDraft ?? this.isOfflineDraft,
      isManualEntry: isManualEntry ?? this.isManualEntry,
      imagePaths: imagePaths ?? this.imagePaths,
    );
  }

  static const Set<String> allowedBillTypes = {
    'restaurant',
    'shop',
    'gst_invoice',
    'fuel',
    'online_order',
    'upi',
    'warranty',
    'other',
  };

  static String? _normalizeDate(dynamic value) {
    final s = ScanItem._trimText(value, 32);
    if (s == null) return null;
    return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) ? s : null;
  }

  factory ScanResult.fromJson(Map<String, dynamic> raw, {List<String> imagePaths = const []}) {
    final json = ScanItem._remapTypos(raw);
    final rawBillType = ScanItem._trimText(json['bill_type'], 32) ?? 'other';
    final billType = allowedBillTypes.contains(rawBillType) ? rawBillType : 'other';
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return ScanResult(
      billType: billType,
      merchant: ScanItem._trimText(json['merchant'], ScanItem.maxNameLength),
      billNo: ScanItem._trimText(json['bill_no'], 64),
      date: _normalizeDate(json['date']),
      items: rawItems
          .whereType<Map>()
          .map((m) => ScanItem.fromJson(Map<String, dynamic>.from(m)))
          .where((i) => i.name.isNotEmpty)
          .toList(),
      tax: ScanItem._toNum(json['tax']),
      roundOff: ScanItem._toNum(json['round_off']),
      totalAmount: ScanItem._toNum(json['total_amount']),
      amountInWords: ScanItem._trimText(json['amount_in_words'], 200),
      itemsPrintedCount: ScanItem._toNum(json['items_printed_count'])?.toInt(),
      warrantyMonths: ScanItem._toNum(json['warranty_months'])?.toInt(),
      isOfflineDraft: json['is_offline_draft'] == true,
      isManualEntry: json['is_manual_entry'] == true,
      imagePaths: imagePaths,
    );
  }

  Map<String, dynamic> toJson() => {
        'bill_type': billType,
        'merchant': merchant,
        'bill_no': billNo,
        'date': date,
        'items': items.map((e) => e.toJson()).toList(),
        'tax': tax,
        'round_off': roundOff,
        'total_amount': totalAmount,
        'amount_in_words': amountInWords,
        'items_printed_count': itemsPrintedCount,
        'warranty_months': warrantyMonths,
        'is_offline_draft': isOfflineDraft,
        'is_manual_entry': isManualEntry,
      };
}

/// Plain Dart checks on structured ScanResult (no OCR text parsing, never computes total from items).
class ScanChecks {
  static const String totalMissingMessage = 'Total not in photo, scan the bottom of the bill';
  static const String itemsMissingMessage = 'Some items may be missing';
  static const String checkTotalMessage = 'Check total';

  static bool isTotalMissing(ScanResult result) =>
      result.totalAmount == null || result.totalAmount! <= 0;

  static bool hasItemsCountMismatch(ScanResult result) =>
      result.itemsPrintedCount != null &&
      result.itemsPrintedCount! > 0 &&
      result.itemsPrintedCount != result.items.length;

  static bool hasAmountInWordsMismatch(ScanResult result) {
    if (result.totalAmount == null || result.amountInWords == null) return false;
    final wordsNum = amountInWordsToNumber(result.amountInWords);
    if (wordsNum == null) return false;
    return (wordsNum - result.totalAmount!).abs() > 1.00;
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
        .where((t) => t.isNotEmpty && t != 'and' && t != 'rupees' && t != 'only');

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

  /// Merges multi-page scan results: combines items, takes total from the page with the printed total.
  static ScanResult mergePages(List<ScanResult> pages) {
    if (pages.isEmpty) return const ScanResult();
    if (pages.length == 1) return pages.first;

    final mergedItems = <ScanItem>[for (final p in pages) ...p.items];
    final mergedPaths = <String>[for (final p in pages) ...p.imagePaths];

    final totalPage = pages.lastWhere(
      (p) => p.totalAmount != null && p.totalAmount! > 0,
      orElse: () => pages.last,
    );

    String? firstNonEmpty(String? Function(ScanResult p) pick) {
      for (final p in pages) {
        final v = pick(p);
        if (v != null && v.trim().isNotEmpty) return v.trim();
      }
      return null;
    }

    return ScanResult(
      billType: pages.firstWhere((p) => p.billType != 'other', orElse: () => pages.first).billType,
      merchant: firstNonEmpty((p) => p.merchant),
      billNo: firstNonEmpty((p) => p.billNo),
      date: firstNonEmpty((p) => p.date),
      items: mergedItems,
      tax: totalPage.tax ?? pages.map((p) => p.tax).whereType<double>().fold<double?>(null, (a, b) => (a ?? 0) + b),
      roundOff: totalPage.roundOff,
      totalAmount: totalPage.totalAmount,
      amountInWords: totalPage.amountInWords,
      itemsPrintedCount: totalPage.itemsPrintedCount,
      warrantyMonths: pages.map((p) => p.warrantyMonths).whereType<int>().firstOrNull,
      isOfflineDraft: pages.any((p) => p.isOfflineDraft),
      imagePaths: mergedPaths,
    );
  }
}

