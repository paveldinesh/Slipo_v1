import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/app_constants.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/product_model.dart';
import '../../receipt/domain/receipt_model.dart';
import '../domain/scan_models.dart';
import 'scan_image_service.dart';

class DailyScanLimit {
  static const String limitReachedMessage = 'daily limit reached, use manual entry';
  final Map<String, int> _counts = {};

  String _key(String userId, DateTime now) {
    final d = now.toUtc();
    final day =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return '$userId:$day';
  }

  /// Returns `null` when allowed, or [limitReachedMessage] at 101st+ scan.
  String? tryConsume(String userId, {DateTime? now}) {
    final k = _key(userId, now ?? DateTime.now());
    final current = _counts[k] ?? 0;
    if (current >= kDailyScanLimit) {
      return limitReachedMessage;
    }
    _counts[k] = current + 1;
    return null;
  }

  void reset() => _counts.clear();
}

class PendingDraftStore {
  static const _key = 'receiptvault_pending_scan_drafts_v1';

  static Future<List<Map<String, dynamic>>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<void> saveDraft({
    required String receiptId,
    required List<String> imagePaths,
    required String userId,
  }) async {
    final all = await loadAll();
    all.add({
      'receiptId': receiptId,
      'imagePaths': imagePaths,
      'userId': userId,
      'status': 'pending',
      'createdAt': DateTime.now().toIso8601String(),
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(all));
  }

  static Future<void> removeByReceiptId(String receiptId) async {
    final all = await loadAll();
    all.removeWhere((d) => d['receiptId'] == receiptId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(all));
  }
}

class ScanService {
  static const Duration callTimeout = Duration(seconds: 20);

  final Future<Map<String, dynamic>> Function(String imageBase64)? _callableOverride;

  ScanService({
    Future<Map<String, dynamic>> Function(String imageBase64)? callableOverride,
  }) : _callableOverride = callableOverride;

  static Future<bool> isOnline() async {
    try {
      final results = await Connectivity().checkConnectivity();
      return !results.contains(ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  Future<ScanResult> scanImage(File imageFile) async {
    final prepared = await ScanImageService.prepareForUpload(imageFile);
    final bytes = await prepared.readAsBytes();
    final base64Img = base64Encode(bytes);

    final raw = await (_callableOverride != null
            ? _callableOverride(base64Img)
            : _callFirebaseScanReceipt(base64Img))
        .timeout(callTimeout);

    return ScanResult.fromJson(raw, imagePaths: [imageFile.path]);
  }

  Future<Map<String, dynamic>> _callFirebaseScanReceipt(String imageBase64) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable('scanReceipt')
        .call({'imageBase64': imageBase64})
        .timeout(callTimeout);

    final data = result.data;
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    if (data is String) {
      return Map<String, dynamic>.from(jsonDecode(data) as Map);
    }
    throw Exception('Invalid response from scanReceipt');
  }

  /// Sends pending offline drafts automatically when online and updates records.
  static Future<void> syncPendingDrafts({
    required ReceiptRepository repository,
    required ScanService scanService,
  }) async {
    if (!await isOnline()) return;
    final drafts = await PendingDraftStore.loadAll();
    for (final draft in drafts) {
      final receiptId = draft['receiptId'] as String?;
      final paths = (draft['imagePaths'] as List<dynamic>?)?.cast<String>() ?? const [];
      final userId = (draft['userId'] as String?) ?? AppConstants.mockUserId;
      if (receiptId == null || paths.isEmpty) continue;

      try {
        final pages = <ScanResult>[];
        for (final path in paths) {
          final file = File(path);
          if (await file.exists()) {
            pages.add(await scanService.scanImage(file));
          }
        }
        if (pages.isEmpty) continue;
        final merged = ScanChecks.mergePages(pages);
        final now = DateTime.now();
        final parsedDate = merged.date != null ? DateTime.tryParse(merged.date!) : null;
        final total = merged.totalAmount ?? 0.0;
        final tax = merged.tax ?? 0.0;

        final updated = ReceiptModel(
          id: receiptId,
          merchant: merged.merchant?.isNotEmpty == true ? merged.merchant! : 'Scanned Receipt',
          category: merged.isWarranty ? 'Electronics' : 'Other',
          purchaseDate: parsedDate ?? now,
          currency: AppConstants.currencyRupee,
          subtotal: total > tax ? total - tax : 0.0,
          tax: tax,
          totalAmount: total,
          paymentMethod: 'UPI',
          invoiceNumber: merged.billNo ?? '',
          products: merged.items
              .map((i) => ProductModel(name: i.name, quantity: i.quantity, price: i.amount ?? 0.0))
              .toList(),
          ocrText: null,
          warrantyMonths: merged.warrantyMonths,
          createdAt: now,
          updatedAt: now,
          userId: userId,
        );
        await repository.updateReceipt(updated);
        await PendingDraftStore.removeByReceiptId(receiptId);
      } catch (_) {
        // Keep draft for next online retry.
      }
    }
  }
}
