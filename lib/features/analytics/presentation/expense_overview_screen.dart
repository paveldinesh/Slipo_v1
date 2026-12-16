import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/domain/receipt_model.dart';

class CategorySpend {
  final String category;
  final double amount;
  final double share;

  const CategorySpend({
    required this.category,
    required this.amount,
    required this.share,
  });
}

class MonthlyOverviewData {
  final double totalSpent;
  final List<CategorySpend> categories;

  const MonthlyOverviewData({
    required this.totalSpent,
    required this.categories,
  });
}

/// Computes monthly category totals from saved receipt totals only (no item data).
MonthlyOverviewData computeMonthlyOverview(List<ReceiptModel> receipts, DateTime month) {
  final byCategory = <String, double>{};
  double total = 0.0;

  for (final r in receipts) {
    if (r.purchaseDate.year == month.year &&
        r.purchaseDate.month == month.month &&
        r.totalAmount > 0) {
      total += r.totalAmount;
      byCategory[r.category] = (byCategory[r.category] ?? 0.0) + r.totalAmount;
    }
  }

  final sorted = byCategory.entries
      .where((e) => e.value > 0)
      .toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  final categories = sorted
      .map((e) => CategorySpend(
            category: e.key,
            amount: e.value,
            share: total > 0 ? e.value / total : 0.0,
          ))
      .toList();

  return MonthlyOverviewData(totalSpent: total, categories: categories);
}

class ExpenseOverviewScreen extends ConsumerStatefulWidget {
  const ExpenseOverviewScreen({super.key});

  @override
  ConsumerState<ExpenseOverviewScreen> createState() => _ExpenseOverviewScreenState();
}

class _ExpenseOverviewScreenState extends ConsumerState<ExpenseOverviewScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  void _shiftMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final receipts = ref.watch(dashboardReceiptsProvider).value ?? const <ReceiptModel>[];
    final overview = computeMonthlyOverview(receipts, _selectedMonth);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final border = isDark ? AppColors.outlineDark : AppColors.outlineLight;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: Text('Overview', style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(spaceLg),
        children: [
          // ── Month Picker ────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: spaceMd, vertical: spaceSm),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  key: const Key('overview-prev-month'),
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => _shiftMonth(-1),
                ),
                Text(
                  DateFormat('MMMM yyyy').format(_selectedMonth),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                ),
                IconButton(
                  key: const Key('overview-next-month'),
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => _shiftMonth(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: spaceMd),

          // ── Total Spent for the Month ──────────────────────────────────
          Container(
            padding: const EdgeInsets.all(spaceLg),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total spent',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textSec),
                ),
                const SizedBox(height: 4),
                Text(
                  '${AppConstants.currencyRupee}${overview.totalSpent.toStringAsFixed(2)}',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: spaceLg),

          // ── Category Breakdown ─────────────────────────────────────────
          if (overview.categories.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: spaceXl),
                child: Text(
                  'No spending recorded for this month',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textSec),
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: overview.categories.length,
              itemBuilder: (_, index) {
                final isTop = index == 0;
                final cat = overview.categories[index];
                final pct = (cat.share * 100).toStringAsFixed(0);
                return Container(
                  margin: const EdgeInsets.only(bottom: spaceSm),
                  padding: const EdgeInsets.all(spaceMd),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isTop ? AppColors.primary : border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              cat.category,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: isTop ? AppColors.primary : textPrimary,
                                  ),
                            ),
                          ),
                          Text(
                            '${AppConstants.currencyRupee}${cat.amount.toStringAsFixed(2)} ($pct%)',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: spaceSm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: cat.share,
                          minHeight: 6,
                          color: isTop ? AppColors.primary : textSec.withValues(alpha: 0.4),
                          backgroundColor: border.withValues(alpha: 0.4),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
