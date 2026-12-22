import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/dimensions.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/receipt_ui.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/domain/receipt_model.dart';
import 'expense_overview_screen.dart';

class BadgeInfo {
  final String name;
  final bool unlocked;
  final String? hint;
  const BadgeInfo({required this.name, required this.unlocked, this.hint});
}

class GamificationStats {
  final int xp;
  final int level;
  final double levelProgress;
  final int streakDays;
  final List<BadgeInfo> badges;
  final List<double> last7DaysSpend;

  const GamificationStats({
    required this.xp,
    required this.level,
    required this.levelProgress,
    required this.streakDays,
    required this.badges,
    required this.last7DaysSpend,
  });
}

String _resolveCategory(ReceiptModel r) {
  final existing = r.category.trim();
  if (existing.isNotEmpty && existing.toLowerCase() != 'other') return existing;
  final text = r.merchant.toLowerCase();
  if (RegExp(r'restaurant|cafe|coffee|tea|food|bakery|pizza|burger|bistro|diner|kitchen').hasMatch(text)) {
    return 'Food';
  }
  if (RegExp(r'grocery|mart|supermarket|fresh|bigbasket|blinkit|zepto|instamart|kirana').hasMatch(text)) {
    return 'Grocery';
  }
  if (RegExp(r'fuel|petrol|diesel|hpcl|bpcl|iocl|shell|indian oil|gas station').hasMatch(text)) {
    return 'Travel';
  }
  if (RegExp(r'pharmacy|medical|chemist|clinic|hospital|apollo|medplus|health').hasMatch(text)) {
    return 'Health';
  }
  if (RegExp(r'electronic|croma|reliance digital|apple|samsung|mobile|laptop|store').hasMatch(text)) {
    return 'Electronics';
  }
  return 'Other';
}

int computeStreakDays(List<ReceiptModel> receipts, {DateTime? now}) {
  if (receipts.isEmpty) return 0;
  final ref = now ?? DateTime.now();
  final days = receipts
      .map((r) => DateTime(r.purchaseDate.year, r.purchaseDate.month, r.purchaseDate.day))
      .toSet();
  var cursor = DateTime(ref.year, ref.month, ref.day);
  if (!days.contains(cursor)) {
    cursor = cursor.subtract(const Duration(days: 1));
  }
  int streak = 0;
  while (days.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}

GamificationStats computeGamificationStats(
  List<ReceiptModel> receipts, {
  DateTime? now,
  double? monthlyBudget,
  double monthSpent = 0.0,
}) {
  final ref = now ?? DateTime.now();
  final xp = receipts.length * 10;
  final level = (xp ~/ 100) + 1;
  final levelProgress = (xp % 100) / 100.0;
  final streak = computeStreakDays(receipts, now: ref);

  final today = DateTime(ref.year, ref.month, ref.day);
  final last7 = List<double>.filled(7, 0.0);
  for (final r in receipts) {
    final d = DateTime(r.purchaseDate.year, r.purchaseDate.month, r.purchaseDate.day);
    final diff = today.difference(d).inDays;
    if (diff >= 0 && diff < 7 && r.totalAmount > 0) {
      last7[6 - diff] += r.totalAmount;
    }
  }
  final hasNoSpendDay = last7.any((v) => v == 0.0);

  final count = receipts.length;
  final badges = <BadgeInfo>[
    BadgeInfo(name: 'First receipt', unlocked: count >= 1, hint: count >= 1 ? null : '$count/1 receipt'),
    BadgeInfo(name: '10 receipts', unlocked: count >= 10, hint: count >= 10 ? null : '$count/10 receipts'),
    BadgeInfo(name: '50 receipts', unlocked: count >= 50, hint: count >= 50 ? null : '$count/50 receipts'),
    if (monthlyBudget != null)
      BadgeInfo(name: 'Under budget this month', unlocked: monthSpent <= monthlyBudget),
    BadgeInfo(name: 'No-spend day', unlocked: hasNoSpendDay),
  ];

  return GamificationStats(
    xp: xp,
    level: level,
    levelProgress: levelProgress,
    streakDays: streak,
    badges: badges,
    last7DaysSpend: last7,
  );
}

final statsDataProvider = Provider.family<({MonthlyOverviewData overview, GamificationStats game}), DateTime>((ref, month) {
  final receipts = ref.watch(dashboardReceiptsProvider).value ?? const <ReceiptModel>[];
  final mapped = receipts.map((r) => r.copyWith(category: _resolveCategory(r))).toList();
  final overview = computeMonthlyOverview(mapped, month);
  final game = computeGamificationStats(mapped, monthSpent: overview.totalSpent);
  return (overview: overview, game: game);
});

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() => _selectedMonth = next);
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(statsDataProvider(_selectedMonth));
    final overview = stats.overview;
    final game = stats.game;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final border = isDark ? AppColors.outlineDark : AppColors.outlineLight;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    final rupeeFormat = NumberFormat.currency(locale: 'en_IN', symbol: AppConstants.currencyRupee, decimalDigits: 2);
    final now = DateTime.now();
    final receipts = ref.watch(dashboardReceiptsProvider).value ?? const <ReceiptModel>[];

    // Last 6 months spend totals (oldest -> newest)
    final sixMonths = List.generate(6, (i) => DateTime(now.year, now.month - (5 - i)));
    final sixMonthTotals = List<double>.filled(6, 0.0);
    for (final r in receipts) {
      if (r.totalAmount <= 0 || (r.warrantyMonths ?? 0) > 0) continue;
      for (int i = 0; i < 6; i++) {
        if (r.purchaseDate.year == sixMonths[i].year && r.purchaseDate.month == sixMonths[i].month) {
          sixMonthTotals[i] += r.totalAmount;
        }
      }
    }
    final maxMonth = sixMonthTotals.fold<double>(1.0, (a, b) => a > b ? a : b);

    // Month-over-month delta
    final prevMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    final prevMonthTotal = computeMonthlyOverview(receipts, prevMonth).totalSpent;
    final int? momDelta = prevMonthTotal > 0
        ? (((overview.totalSpent - prevMonthTotal) / prevMonthTotal) * 100).round()
        : null;

    // Top merchant this month
    final byMerchant = <String, double>{};
    for (final r in receipts) {
      if (r.purchaseDate.year == _selectedMonth.year &&
          r.purchaseDate.month == _selectedMonth.month &&
          r.totalAmount > 0 &&
          (r.warrantyMonths ?? 0) == 0) {
        final name = r.merchant.split(' | ').last.trim();
        if (name.isNotEmpty) {
          byMerchant[name] = (byMerchant[name] ?? 0.0) + r.totalAmount;
        }
      }
    }
    final sortedMerchants = byMerchant.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topMerchant = sortedMerchants.isNotEmpty ? sortedMerchants.first : null;

    // Warranties ending soon (next 30 days)
    final expiringCount = receipts.where((r) {
      if ((r.warrantyMonths ?? 0) <= 0) return false;
      final diff = warrantyExpiry(r).difference(now).inDays;
      return diff >= 0 && diff <= 30;
    }).length;

    // Biggest spend category logic (skip "Other" when another real category exists)
    final topCat = overview.categories.isNotEmpty ? overview.categories.first : null;
    final topIsOther = topCat != null && topCat.category.toLowerCase() == 'other';
    final nextRealCat = topIsOther && overview.categories.length > 1
        ? overview.categories[1]
        : topCat;

    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: false,
        title: Text('Statistics', style: t.titleLarge?.copyWith(color: textPrimary, fontWeight: FontWeight.bold)),
        actions: [
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              tooltip: 'Share summary',
              icon: Icon(Icons.share_outlined, color: textPrimary, size: 22),
              onPressed: () {
                final label = DateFormat('MMMM yyyy').format(_selectedMonth);
                Clipboard.setData(ClipboardData(text: 'Slipo Stats ($label): ${rupeeFormat.format(overview.totalSpent)}'));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Stats summary copied to clipboard')),
                );
              },
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppDimensions.screenPadding, spaceSm, AppDimensions.screenPadding, AppDimensions.bottomNavClearance),
        children: [
          // ── Month Switcher ───────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: spaceXs, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : const Color(0xFFF4F4F6),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  key: const Key('stats-prev-month'),
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: Icon(Icons.chevron_left_rounded, color: textPrimary),
                  onPressed: () => _shiftMonth(-1),
                ),
                Text(
                  DateFormat('MMMM yyyy').format(_selectedMonth),
                  style: t.titleMedium?.copyWith(color: textPrimary),
                ),
                IconButton(
                  key: const Key('stats-next-month'),
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: _isCurrentMonth ? textSec.withValues(alpha: 0.4) : textPrimary,
                  ),
                  onPressed: _isCurrentMonth ? null : () => _shiftMonth(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Total + 6-Month Indigo Bar Chart Card ────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Total spent', style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.7))),
                          const SizedBox(height: 2),
                          AmountText(
                            overview.totalSpent,
                            style: t.headlineMedium!.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          Text('This month', style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.7))),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Text('Spent', style: t.labelMedium?.copyWith(color: Colors.white)),
                          ],
                        ),
                        if (momDelta != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${momDelta >= 0 ? '+' : ''}$momDelta% vs last month',
                              style: t.labelSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 132,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (int i = 0; i < 6; i++)
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => setState(() => _selectedMonth = sixMonths[i]),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                      child: FractionallySizedBox(
                                        heightFactor: sixMonthTotals[i] > 0
                                            ? (sixMonthTotals[i] / maxMonth).clamp(0.14, 1.0)
                                            : 0.06,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: (sixMonths[i].year == _selectedMonth.year &&
                                                    sixMonths[i].month == _selectedMonth.month)
                                                ? Colors.white
                                                : Colors.white.withValues(alpha: 0.4),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  DateFormat('MMM').format(sixMonths[i]),
                                  style: t.labelSmall?.copyWith(
                                    fontWeight: (sixMonths[i].year == _selectedMonth.year &&
                                            sixMonths[i].month == _selectedMonth.month)
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: (sixMonths[i].year == _selectedMonth.year &&
                                            sixMonths[i].month == _selectedMonth.month)
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.75),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (overview.categories.isEmpty && overview.totalSpent <= 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'No receipts this month. Scan a bill to start.',
                    style: t.bodySmall?.copyWith(color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── 3 Insight Cards ──────────────────────────────────────────────
          if (nextRealCat != null) ...[
            _InsightCard(
              title: 'Biggest category',
              subtitle: topIsOther
                  ? '${nextRealCat.category} • Add categories for better insights'
                  : nextRealCat.category,
              value: '${rupeeFormat.format(nextRealCat.amount)} (${(nextRealCat.share * 100).toStringAsFixed(0)}%)',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ExpenseOverviewScreen()),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (topMerchant != null) ...[
            _InsightCard(
              title: 'Top merchant',
              subtitle: topMerchant.key,
              value: rupeeFormat.format(topMerchant.value),
              onTap: () => context.go('/receipts'),
            ),
            const SizedBox(height: 12),
          ],
          _InsightCard(
            title: 'Warranties ending soon',
            subtitle: expiringCount == 1 ? '1 expiring in 30 days' : '$expiringCount expiring in 30 days',
            value: '$expiringCount',
            onTap: () => context.go('/warranty'),
          ),
          const SizedBox(height: 24),

          // ── Level / XP & Streak (equal height) ───────────────────────────
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(spaceMd),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Level ${game.level} · ${game.xp} XP',
                            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: textPrimary)),
                        const SizedBox(height: spaceSm),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: game.levelProgress,
                            minHeight: 7,
                            color: AppColors.accent,
                            backgroundColor: border.withValues(alpha: 0.45),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: spaceSm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: spaceMd),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.local_fire_department_rounded, color: AppColors.accent, size: 20),
                      const SizedBox(width: 4),
                      Text('${game.streakDays}d', style: t.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: textPrimary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: spaceMd),

          const SizedBox(height: spaceLg),

          // ── Spend by Category ────────────────────────────────────────────
          if (overview.categories.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Spend by category', style: t.titleMedium?.copyWith(color: textPrimary, fontWeight: FontWeight.bold)),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ExpenseOverviewScreen()),
                  ),
                  child: const Text('View all'),
                ),
              ],
            ),
            const SizedBox(height: spaceXs),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: overview.categories.length,
              itemBuilder: (_, idx) {
                final cat = overview.categories[idx];
                final pct = (cat.share * 100).toStringAsFixed(0);
                return Container(
                  margin: const EdgeInsets.only(bottom: spaceSm),
                  padding: const EdgeInsets.all(spaceMd),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.surfaceVariantDark : AppColors.softLightFill,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(_categoryIcon(cat.category), size: 20, color: textPrimary),
                      ),
                      const SizedBox(width: spaceMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(cat.category, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: textPrimary)),
                                ),
                                Text(
                                  '${rupeeFormat.format(cat.amount)} ($pct%)',
                                  style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: textPrimary),
                                ),
                              ],
                            ),
                            const SizedBox(height: spaceSm),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: cat.share,
                                minHeight: 6,
                                color: AppColors.accent,
                                backgroundColor: border.withValues(alpha: 0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: spaceMd),
          ],

          // ── Badges ───────────────────────────────────────────────────────
          Text('Badges', style: t.titleMedium?.copyWith(color: textPrimary, fontWeight: FontWeight.bold)),
          const SizedBox(height: spaceSm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in game.badges)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: b.unlocked ? AppColors.accent : surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: b.unlocked ? AppColors.accent : border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            b.unlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                            size: 16,
                            color: b.unlocked ? AppColors.onAccent : textSec,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            b.name,
                            style: t.labelSmall?.copyWith(
                              fontWeight: b.unlocked ? FontWeight.w600 : FontWeight.w500,
                              color: b.unlocked ? AppColors.onAccent : textSec,
                            ),
                          ),
                        ],
                      ),
                      if (!b.unlocked && b.hint != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          b.hint!,
                          style: t.labelSmall?.copyWith(color: textSec.withValues(alpha: 0.75)),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _categoryIcon(String cat) {
    switch (cat) {
      case 'Food':
        return Icons.restaurant_outlined;
      case 'Electronics':
        return Icons.devices_outlined;
      case 'Fashion':
        return Icons.checkroom_outlined;
      case 'Grocery':
        return Icons.local_grocery_store_outlined;
      case 'Travel':
        return Icons.directions_car_outlined;
      case 'Health':
        return Icons.local_hospital_outlined;
      default:
        return Icons.category_outlined;
    }
  }
}

class _InsightCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String value;
  final VoidCallback onTap;

  const _InsightCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t = Theme.of(context).textTheme;
    return Material(
      color: isDark ? AppColors.surfaceVariantDark : const Color(0xFFF4F4F6),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.labelMedium?.copyWith(color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight)),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: t.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                value,
                style: t.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
