import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/domain/receipt_model.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');
final searchFilterProvider = StateProvider<String>((ref) => 'All');

final searchResultsProvider = Provider<List<ReceiptModel>>((ref) {
  final receipts = ref.watch(dashboardReceiptsProvider).value ?? [];
  final rawQuery = ref.watch(searchQueryProvider).trim().toLowerCase();
  final normalizedAmountQuery = rawQuery.replaceAll(',', '').replaceAll('₹', '').trim();
  final filter = ref.watch(searchFilterProvider);

  final ddmmyyyy = DateFormat('dd/MM/yyyy');
  final monthFull = DateFormat('MMMM');
  final monthShort = DateFormat('MMM');

  return receipts.where((r) {
    final matchesFilter = switch (filter) {
      'All' => true,
      'Warranty' => (r.warrantyMonths ?? 0) > 0,
      _ => r.category.toLowerCase() == filter.toLowerCase(),
    };
    if (!matchesFilter) return false;

    if (rawQuery.isEmpty) return true;

    final matchesMerchant = r.merchant.toLowerCase().contains(rawQuery);
    final matchesCategory = r.category.toLowerCase().contains(rawQuery);
    final matchesInvoice = r.invoiceNumber.toLowerCase().contains(rawQuery);
    final matchesProducts = r.products.any((p) => p.name.toLowerCase().contains(rawQuery));

    final amountStr = r.totalAmount.toStringAsFixed(2);
    final amountIntStr = r.totalAmount.toStringAsFixed(0);
    final matchesAmount = normalizedAmountQuery.isNotEmpty &&
        (amountStr.contains(normalizedAmountQuery) || amountIntStr.contains(normalizedAmountQuery));

    final matchesDate = ddmmyyyy.format(r.purchaseDate).contains(rawQuery) ||
        monthFull.format(r.purchaseDate).toLowerCase().contains(rawQuery) ||
        monthShort.format(r.purchaseDate).toLowerCase().contains(rawQuery);

    return matchesMerchant || matchesCategory || matchesInvoice || matchesProducts || matchesAmount || matchesDate;
  }).toList();
});
