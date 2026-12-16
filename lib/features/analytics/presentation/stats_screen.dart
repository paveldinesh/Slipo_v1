import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/domain/receipt_model.dart';
import 'expense_overview_screen.dart';

class GamificationStats {
  final int xp;
  final int level;
  final double levelProgress;
  final int streakDays;
  final List<({String name, bool unlocked})> badges;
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

  final badges = <({String name, bool unlocked})>[
    (name: 'First receipt', unlocked: receipts.isNotEmpty),
    (name: '10 receipts', unlocked: receipts.length >= 10),
    (name: '50 receipts', unlocked: receipts.length >= 50),
    if (monthlyBudget != null)
      (name: 'Under budget this month', unlocked: monthSpent <= monthlyBudget),
    (name: 'No-spend day', unlocked: hasNoSpendDay),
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
  final overview = computeMonthlyOverview(receipts, month);
  final game = computeGamificationStats(receipts, monthSpent: overview.totalSpent);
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

    final maxDay = game.last7DaysSpend.fold<double>(1.0, (a, b) => a > b ? a : b);
    final rupeeFormat = NumberFormat.currency(locale: 'en_IN', symbol: AppConstants.currencyRupee, decimalDigits: 2);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Compute previous 7 days total for delta badge
    final receipts = ref.watch(dashboardReceiptsProvider).value ?? const <ReceiptModel>[];
    final current7Total = game.last7DaysSpend.fold<double>(0.0, (a, b) => a + b);
    double prev7Total = 0.0;
    for (final r in receipts) {
      final d = DateTime(r.purchaseDate.year, r.purchaseDate.month, r.purchaseDate.day);
      final diff = today.difference(d).inDays;
      if (diff >= 7 && diff < 14 && r.totalAmount > 0) {
        prev7Total += r.totalAmount;
      }
    }
    final int? deltaPct = prev7Total > 0
        ? (((current7Total - prev7Total) / prev7Total) * 100).round()
        : (current7Total > 0 ? 100 : null);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: Text('Statistics', style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(spaceLg, spaceSm, spaceLg, 100),
        children: [
          // ── Month Switcher ───────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: spaceSm, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : AppColors.softLightFill,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  key: const Key('stats-prev-month'),
                  icon: Icon(Icons.chevron_left_rounded, color: textPrimary),
                  onPressed: () => _shiftMonth(-1),
                ),
                Text(
                  DateFormat('MMMM yyyy').format(_selectedMonth),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                ),
                IconButton(
                  key: const Key('stats-next-month'),
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: _isCurrentMonth ? textSec.withValues(alpha: 0.4) : textPrimary,
                  ),
                  onPressed: _isCurrentMonth ? null : () => _shiftMonth(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: spaceMd),

          // ── Total Spent (Hero Dark Card) ─────────────────────────────────
          Container(
            padding: const EdgeInsets.all(spaceLg),
            decoration: BoxDecoration(
              color: AppColors.heroDark,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total spent', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70)),
                      const SizedBox(height: 4),
                      Text(
                        rupeeFormat.format(overview.totalSpent),
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text('This month', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white60)),
                    ],
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (int i = 0; i < 4; i++)
                      Container(
                        width: 12,
                        height: 16.0 + i * 11.0,
                        margin: const EdgeInsets.only(left: 6),
                        decoration: BoxDecoration(
                          color: i == 3 ? AppColors.neonCyan : Colors.white24,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: spaceMd),

          // ── Level / XP & Streak ──────────────────────────────────────────
          Row(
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
                    children: [
                      Text('Level ${game.level} · ${game.xp} XP',
                          style: TextStyle(fontWeight: FontWeight.w600, color: textPrimary)),
                      const SizedBox(height: spaceSm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: game.levelProgress,
                          minHeight: 7,
                          color: AppColors.primary,
                          backgroundColor: border.withValues(alpha: 0.45),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: spaceSm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: spaceMd, vertical: 18),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department_rounded, color: AppColors.warning, size: 20),
                    const SizedBox(width: 4),
                    Text('${game.streakDays}d', style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: spaceMd),

          // ── Biggest Category Insight Banner ──────────────────────────────
          if (overview.categories.isNotEmpty) ...[
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ExpenseOverviewScreen()),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: spaceMd, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.neonCyan.withValues(alpha: isDark ? 0.14 : 0.10),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bar_chart_rounded, color: AppColors.neonCyan, size: 22),
                    const SizedBox(width: spaceSm),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textPrimary),
                          children: [
                            const TextSpan(text: 'Your biggest spend is '),
                            TextSpan(
                              text: overview.categories.first.category,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const TextSpan(text: ' at '),
                            TextSpan(
                              text: '${(overview.categories.first.share * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: textSec, size: 20),
                  ],
                ),
              ),
            ),
            const SizedBox(height: spaceMd),
          ],

          // ── Weekly Bar Chart (last 7 days) ───────────────────────────────
          Container(
            padding: const EdgeInsets.all(spaceMd),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Last 7 days',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (deltaPct != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.neonCyan.withValues(alpha: isDark ? 0.16 : 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${deltaPct >= 0 ? '↑ +' : '↓ '}$deltaPct%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.neonCyan : AppColors.primary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: spaceMd),
                SizedBox(
                  height: 92,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (int i = 0; i < game.last7DaysSpend.length; i++)
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: FractionallySizedBox(
                                      heightFactor: (game.last7DaysSpend[i] / maxDay).clamp(0.14, 1.0),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: i == 6 && game.last7DaysSpend[i] > 0
                                              ? AppColors.primary
                                              : (game.last7DaysSpend[i] > 0
                                                  ? AppColors.primary.withValues(alpha: 0.65)
                                                  : border.withValues(alpha: 0.55)),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                DateFormat('E').format(today.subtract(Duration(days: 6 - i))),
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: i == 6 ? textPrimary : textSec,
                                      fontWeight: i == 6 ? FontWeight.w600 : FontWeight.normal,
                                    ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: spaceLg),

          // ── Spend by Category ────────────────────────────────────────────
          if (overview.categories.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Spend by category',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ExpenseOverviewScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      children: [
                        Text(
                          'View all',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: textSec,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 16, color: textSec),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: spaceSm),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: overview.categories.length,
              itemBuilder: (_, idx) {
                final isTop = idx == 0;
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
                                  child: Text(
                                    cat.category,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${rupeeFormat.format(cat.amount)} ($pct%)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: spaceSm),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: cat.share,
                                minHeight: 6,
                                color: isTop ? AppColors.primary : textSec.withValues(alpha: 0.45),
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
          Text('Badges', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: textPrimary, fontWeight: FontWeight.bold)),
          const SizedBox(height: spaceSm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in game.badges)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        b.unlocked ? Icons.verified_rounded : Icons.lock_outline_rounded,
                        size: 16,
                        color: b.unlocked ? AppColors.primary : textSec,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        b.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: b.unlocked ? FontWeight.w600 : FontWeight.w500,
                          color: b.unlocked ? textPrimary : textSec,
                        ),
                      ),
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
