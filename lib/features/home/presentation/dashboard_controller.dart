import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/data/auth_repository.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../../widgets/receipt_ui.dart';
import '../../../core/constants/app_constants.dart';

final dashboardReceiptsProvider = StreamProvider<List<ReceiptModel>>((ref) {
  final userState = ref.watch(authStateChangesProvider).value;
  final userId = userState?.uid ?? AppConstants.mockUserId;
  final repository = ref.watch(receiptRepositoryProvider);
  
  return repository.streamReceipts(userId);
});

class HomeTotals {
  final double monthTotal;
  final double yearTotal;

  const HomeTotals({required this.monthTotal, required this.yearTotal});
}

/// Computes month and calendar-year totals from saved totals only,
/// excluding warranty records and receipts with no total.
HomeTotals computeHomeTotals(List<ReceiptModel> receipts, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  double month = 0.0;
  double year = 0.0;
  for (final r in receipts) {
    final isWarrantyOnly = (r.warrantyMonths ?? 0) > 0 && r.totalAmount <= 0;
    if (isWarrantyOnly || r.totalAmount <= 0) continue;
    if (r.purchaseDate.year == ref.year) {
      year += r.totalAmount;
      if (r.purchaseDate.month == ref.month) {
        month += r.totalAmount;
      }
    }
  }
  return HomeTotals(monthTotal: month, yearTotal: year);
}

class DashboardStats {
  final double totalSpendMonth;
  final double totalSpendYear;
  final double totalSpendAllTime;
  final int totalCount;
  final int activeWarranties;
  final List<ReceiptModel> recentReceipts;
  final List<ReceiptModel> expiringWarranties;
  final Map<String, double> categoryDistribution;

  DashboardStats({
    required this.totalSpendMonth,
    required this.totalSpendYear,
    required this.totalSpendAllTime,
    required this.totalCount,
    required this.activeWarranties,
    required this.recentReceipts,
    required this.expiringWarranties,
    required this.categoryDistribution,
  });
}

final homeTotalsProvider = Provider<HomeTotals>((ref) {
  final receipts = ref.watch(dashboardReceiptsProvider).value ?? const <ReceiptModel>[];
  return computeHomeTotals(receipts);
});

final dashboardStatsProvider = Provider<DashboardStats>((ref) {
  final receipts = ref.watch(dashboardReceiptsProvider).value ?? [];
  final now = DateTime.now();
  final currentMonth = now.month;
  final currentYear = now.year;

  double totalAllTime = 0.0;
  int activeWarranties = 0;
  List<ReceiptModel> expiringWarranties = [];
  Map<String, double> categoryMap = {};

  for (final r in receipts) {
    totalAllTime += r.totalAmount;
    if (r.purchaseDate.month == currentMonth && r.purchaseDate.year == currentYear) {
      categoryMap[r.category] = (categoryMap[r.category] ?? 0.0) + r.totalAmount;
    }

    if (r.warrantyMonths != null && r.warrantyMonths! > 0) {
      final expiryDate = warrantyExpiry(r);
      if (expiryDate.isAfter(now)) {
        activeWarranties++;
        final diffDays = expiryDate.difference(now).inDays;
        if (diffDays <= 30) {
          expiringWarranties.add(r);
        }
      }
    }
  }

  final recent = receipts.take(5).toList();

  final totals = computeHomeTotals(receipts, now: now);
  return DashboardStats(
    totalSpendMonth: totals.monthTotal,
    totalSpendYear: totals.yearTotal,
    totalSpendAllTime: totalAllTime,
    totalCount: receipts.length,
    activeWarranties: activeWarranties,
    recentReceipts: recent,
    expiringWarranties: expiringWarranties,
    categoryDistribution: categoryMap,
  );
});
