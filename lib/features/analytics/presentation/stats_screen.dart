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
            padding: const EdgeInsets.symmetric(horizontal: spaceMd, vertical: spaceXs),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  key: const Key('stats-prev-month'),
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
                  key: const Key('stats-next-month'),
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: _isCurrentMonth ? null : () => _shiftMonth(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: spaceMd),

          // ── Total Spent (Hero Dark Card matching reference) ────────────────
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
                        '${AppConstants.currencyRupee}${overview.totalSpent.toStringAsFixed(2)}',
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
                          color: i == 3 ? AppColors.accent : Colors.white24,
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
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Level ${game.level} · ${game.xp} XP',
                          style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary)),
                      const SizedBox(height: spaceSm),
                      LinearProgressIndicator(
                        value: game.levelProgress,
                        minHeight: 6,
                        color: AppColors.primary,
                        backgroundColor: border.withValues(alpha: 0.4),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: spaceSm),
              Container(
                padding: const EdgeInsets.all(spaceMd),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department_rounded, color: AppColors.warning, size: 22),
                    const SizedBox(width: 4),
                    Text('${game.streakDays}d', style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: spaceMd),

          // ── Biggest Category Card ────────────────────────────────────────
          if (overview.categories.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(spaceMd),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary),
              ),
              child: Text(
                'Your biggest spend is ${overview.categories.first.category} at ${(overview.categories.first.share * 100).toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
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
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Last 7 days', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: textSec)),
                const SizedBox(height: spaceSm),
                SizedBox(
                  height: 70,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final v in game.last7DaysSpend)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FractionallySizedBox(
                              heightFactor: (v / maxDay).clamp(0.08, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: v > 0 ? AppColors.primary : border.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: spaceMd),

          // ── Category Progress Bars ───────────────────────────────────────
          if (overview.categories.isNotEmpty) ...[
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
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isTop ? AppColors.primary : border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(cat.category,
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: isTop ? AppColors.primary : textPrimary)),
                          ),
                          Text('${AppConstants.currencyRupee}${cat.amount.toStringAsFixed(2)} ($pct%)',
                              style: TextStyle(fontWeight: FontWeight.w600, color: textPrimary)),
                        ],
                      ),
                      const SizedBox(height: spaceSm),
                      LinearProgressIndicator(
                        value: cat.share,
                        minHeight: 6,
                        color: isTop ? AppColors.primary : textSec.withValues(alpha: 0.4),
                        backgroundColor: border.withValues(alpha: 0.4),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: spaceMd),
          ],

          // ── Badges ───────────────────────────────────────────────────────
          Text('Badges', style: Theme.of(context).textTheme.titleSmall?.copyWith(color: textPrimary, fontWeight: FontWeight.bold)),
          const SizedBox(height: spaceSm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in game.badges)
                Chip(
                  avatar: Icon(
                    b.unlocked ? Icons.verified_rounded : Icons.lock_outline_rounded,
                    size: 16,
                    color: b.unlocked ? AppColors.primary : textSec,
                  ),
                  label: Text(b.name),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
