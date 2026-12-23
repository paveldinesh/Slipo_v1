import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'dashboard_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/receipt_ui.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  String? _selectedCategory;
  String _dateFilter = 'All';
  bool _showAllTime = false;
  bool _hideAmount = false;
  final Set<String> _removedIds = {};

  List<ReceiptModel> _applyFilters(List<ReceiptModel> list) {
    final now = DateTime.now();
    return list.where((r) {
      if (_removedIds.contains(r.id)) return false;
      if (_selectedCategory != null && r.category != _selectedCategory) return false;
      if (_dateFilter == '7d' && now.difference(r.purchaseDate).inDays > 7) return false;
      if (_dateFilter == '30d' && now.difference(r.purchaseDate).inDays > 30) return false;
      if (_dateFilter == 'Month' &&
          (r.purchaseDate.year != now.year || r.purchaseDate.month != now.month)) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _confirmRemove(ReceiptModel r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove receipt?'),
        content: Text('Remove "${receiptTitle(r)}" from your vault?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _removedIds.add(r.id));
    final repo = ref.read(receiptRepositoryProvider);
    await repo.deleteReceipt(r.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${receiptTitle(r)}"'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await repo.addReceipt(r);
            if (mounted) {
              setState(() => _removedIds.remove(r.id));
              ref.invalidate(dashboardReceiptsProvider);
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(dashboardReceiptsProvider);
    final s = ref.watch(dashboardStatsProvider);
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final sheet = theme.colorScheme.surface;
    final userName = ref.watch(authRepositoryProvider).currentUser?.displayName?.trim();
    final greetingName = (userName != null && userName.isNotEmpty) ? userName : 'Slipo User';
    final hasExpiring = s.expiringWarranties.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(dashboardReceiptsProvider),
            child: const Text('Could not load receipts. Tap to retry.'),
          ),
        ),
        data: (_) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(dashboardReceiptsProvider),
          child: CustomScrollView(slivers: [
            // ── Gradient Hero Block ────────────────────────────────────────
            SliverToBoxAdapter(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Image.asset(
                        'assets/images/hero_gradient.png',
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, __, ___) => const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [AppColors.brandIndigo, AppColors.brandIndigoLight],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Container(color: Colors.black.withValues(alpha: 0.20)),
                    ),
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top row: Avatar · Greeting · Bell
                            Row(
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(24),
                                  onTap: () => context.go('/profile'),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.22),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: SvgPicture.asset(
                                        'assets/Icons Lucide/Profile.svg',
                                        width: 20,
                                        height: 20,
                                        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    children: [
                                      Text(
                                        'Good day,',
                                        style: t.bodySmall?.copyWith(color: Colors.white70),
                                      ),
                                      Text(
                                        greetingName,
                                        style: t.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(24),
                                  onTap: () => context.go('/receipts'),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.22),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: SvgPicture.asset(
                                        'assets/Icons Lucide/Search.svg',
                                        width: 20,
                                        height: 20,
                                        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(24),
                                  onTap: () => context.go('/warranty'),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.22),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        SvgPicture.asset(
                                          'assets/Icons Lucide/notification.svg',
                                          width: 20,
                                          height: 20,
                                          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                                        ),
                                        if (hasExpiring)
                                          Positioned(
                                            top: 10,
                                            right: 11,
                                            child: Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                color: AppColors.error,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // Balance label row + Eye toggle + All time pill
                            Row(
                              children: [
                                Text(
                                  _showAllTime ? 'Spent all time' : 'Spent this month',
                                  style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                                ),
                                const SizedBox(width: 4),
                                SizedBox(
                                  width: 44,
                                  height: 36,
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    tooltip: _hideAmount ? 'Show amount' : 'Hide amount',
                                    onPressed: () => setState(() => _hideAmount = !_hideAmount),
                                    icon: Icon(
                                      _hideAmount ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => setState(() => _showAllTime = !_showAllTime),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: _showAllTime
                                          ? Colors.white
                                          : Colors.white.withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'All time',
                                      style: t.labelSmall?.copyWith(
                                        color: _showAllTime ? AppColors.obsidianBlack : Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Builder(builder: (_) {
                              if (_hideAmount) {
                                return Text('₹•••••', style: t.displayLarge?.copyWith(color: Colors.white));
                              }
                              final allTimeTotal = s.recentReceipts
                                  .where((r) => (r.warrantyMonths ?? 0) == 0 && r.totalAmount > 0)
                                  .fold<double>(0, (sum, r) => sum + r.totalAmount);
                              final displayAmount = _showAllTime ? allTimeTotal : s.totalSpendMonth;
                              return AmountText(displayAmount, style: t.displayLarge!.copyWith(color: Colors.white));
                            }),
                            const SizedBox(height: 4),
                            Text(
                              _hideAmount
                                  ? 'This year: ₹••••'
                                  : 'This year: ₹${s.totalSpendYear.toStringAsFixed(0)}',
                              style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.70)),
                            ),
                            const SizedBox(height: 20),

                            // Two 50/50 translucent white pill buttons
                            Row(
                              children: [
                                _HeroPill(
                                  'assets/Icons Lucide/Upload.svg',
                                  'Upload',
                                  () => context.push('/scan?source=gallery'),
                                ),
                                const SizedBox(width: 12),
                                _HeroPill(
                                  'assets/Icons Lucide/Manual.svg',
                                  'Manual',
                                  () => context.push('/preview', extra: {'isManualEntry': true}),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── 24px gap between Hero and Quick Actions ────────────────────
            const SliverToBoxAdapter(child: SizedBox(height: 24)),

            // ── Quick Actions (4 equal tiles) ──────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Quick Actions', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _QuickTile(
                          svgAsset: 'assets/icons/android/lucide/receipt-text.svg',
                          label: 'Receipts',
                          count: '${s.totalCount}',
                          onTap: () => context.go('/receipts'),
                        ),
                        const SizedBox(width: 12),
                        _QuickTile(
                          svgAsset: 'assets/icons/android/lucide/certificate.svg',
                          label: 'Warranties',
                          count: '${s.activeWarranties}',
                          onTap: () => context.go('/warranty'),
                        ),
                        const SizedBox(width: 12),
                        _QuickTile(
                          svgAsset: 'assets/icons/android/lucide/clock-exclamation-point.svg',
                          label: 'Expiring',
                          count: '${s.expiringWarranties.length}',
                          countColor: hasExpiring ? AppColors.warning : null,
                          onTap: () => context.go('/warranty'),
                        ),
                        const SizedBox(width: 12),
                        _QuickTile(
                          svgAsset: 'assets/icons/android/lucide/chart-column.svg',
                          label: 'Stats',
                          count: '${s.recentReceipts.where((r) => r.totalAmount > 0).map((r) => '${r.purchaseDate.year}-${r.purchaseDate.month}').toSet().length}',
                          onTap: () => context.go('/stats'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // ── 24px gap between Quick Actions and Recent Receipts ─────────
            const SliverToBoxAdapter(child: SizedBox(height: 24)),

            SliverFillRemaining(
              hasScrollBody: false,
              child: Container(
                decoration: BoxDecoration(
                  color: sheet,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    height: 44,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      Text('Recent receipts', style: t.titleLarge),
                      const Spacer(),
                    PopupMenuButton<String>(
                      icon: SvgPicture.asset(
                        'assets/Icons Lucide/Filter.svg',
                        width: 20,
                        height: 20,
                        colorFilter: ColorFilter.mode(theme.colorScheme.onSurface, BlendMode.srcIn),
                      ),
                      tooltip: 'Filter receipts',
                      onSelected: (v) {
                        setState(() {
                          if (v.startsWith('cat:')) {
                            _selectedCategory = v.substring(4);
                          } else if (v.startsWith('date:')) {
                            _dateFilter = v.substring(5);
                          }
                        });
                      },
                      itemBuilder: (_) {
                        final cats = s.recentReceipts.map((r) => r.category).toSet().toList()..sort();
                        return [
                          const PopupMenuItem(enabled: false, child: Text('Date range')),
                          const PopupMenuItem(value: 'date:All', child: Text('All dates')),
                          const PopupMenuItem(value: 'date:7d', child: Text('Last 7 days')),
                          const PopupMenuItem(value: 'date:30d', child: Text('Last 30 days')),
                          const PopupMenuItem(value: 'date:Month', child: Text('This month')),
                          if (cats.isNotEmpty) ...[
                            const PopupMenuDivider(),
                            const PopupMenuItem(enabled: false, child: Text('Category')),
                            ...cats.map((c) => PopupMenuItem(value: 'cat:$c', child: Text(c))),
                          ],
                        ];
                      },
                    ),
                    TextButton(
                      onPressed: () => context.go('/receipts'),
                      style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                      child: const Text('View all'),
                    ),
                    ]),
                  ),
                  if (_selectedCategory != null || _dateFilter != 'All')
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Wrap(spacing: 8, runSpacing: 4, children: [
                        if (_selectedCategory != null)
                          InputChip(
                            label: Text(_selectedCategory!),
                            onDeleted: () => setState(() => _selectedCategory = null),
                          ),
                        if (_dateFilter != 'All')
                          InputChip(
                            label: Text(_dateFilter == '7d'
                                ? 'Last 7 days'
                                : _dateFilter == '30d'
                                    ? 'Last 30 days'
                                    : 'This month'),
                            onDeleted: () => setState(() => _dateFilter = 'All'),
                          ),
                      ]),
                    ),
                  const SizedBox(height: 12),
                  Builder(builder: (context) {
                    final filtered = _applyFilters(s.recentReceipts);
                    if (filtered.isEmpty) {
                      return EmptyVaultState(
                        icon: Icons.receipt_long_outlined,
                        title: s.recentReceipts.isEmpty ? 'No receipts yet' : 'No matching receipts',
                        subtitle: s.recentReceipts.isEmpty
                            ? 'Scan your first bill to see it here'
                            : 'Try clearing a filter chip',
                        actionLabel: s.recentReceipts.isEmpty ? 'Scan a receipt' : null,
                        onAction: s.recentReceipts.isEmpty ? () => context.push('/scan') : null,
                      );
                    }
                    return ListView.separated(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, idx) => _Row(
                        filtered[idx],
                        onRemove: () => _confirmRemove(filtered[idx]),
                      ),
                    );
                  }),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final String svgAsset;
  final String label;
  final VoidCallback onTap;
  const _HeroPill(this.svgAsset, this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SizedBox(
        height: 48,
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  svgAsset,
                  width: 18,
                  height: 18,
                  colorFilter: const ColorFilter.mode(AppColors.accent, BlendMode.srcIn),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.accent),
                  maxLines: 1,
                  softWrap: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  final String svgAsset;
  final String label;
  final String? count;
  final Color? countColor;
  final VoidCallback onTap;

  const _QuickTile({
    required this.svgAsset,
    required this.label,
    this.count,
    this.countColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: SizedBox(
        height: 88,
        child: Material(
          color: const Color(0xFFF4F4F6),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SvgPicture.asset(
                    svgAsset,
                    width: 20,
                    height: 20,
                    colorFilter: const ColorFilter.mode(Color(0xFF6B6F7B), BlendMode.srcIn),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: t.labelSmall?.copyWith(color: AppColors.textSecondaryLight),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (count != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      count!,
                      style: t.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: countColor ?? AppColors.obsidianBlack,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final ReceiptModel r;
  final VoidCallback onRemove;
  const _Row(this.r, {required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final hasWarranty = (r.warrantyMonths ?? 0) > 0;
    final days = hasWarranty ? warrantyExpiry(r).difference(DateTime.now()).inDays : -1;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push('/receipt/${r.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          ReceiptThumb(r),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(receiptTitle(r), style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(DateFormat('d MMM yyyy').format(r.purchaseDate), style: t.bodySmall),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: hasWarranty ? AppColors.warrantyGreenBg : AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      hasWarranty ? 'Warranty' : 'Bill',
                      style: t.labelSmall?.copyWith(
                        color: hasWarranty ? AppColors.warrantyGreenFg : AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            AmountText(r.totalAmount, style: t.titleMedium!),
            if (days >= 0) ...[
              const SizedBox(height: 4),
              Text('${days}d left',
                  style: t.labelSmall?.copyWith(color: days <= 30 ? AppColors.warning : null)),
            ],
          ]),
          IconButton(
            icon: SvgPicture.asset(
              'assets/Icons Lucide/Delete.svg',
              width: 20,
              height: 20,
              colorFilter: ColorFilter.mode(Theme.of(context).colorScheme.onSurfaceVariant, BlendMode.srcIn),
            ),
            tooltip: 'Remove receipt',
            onPressed: onRemove,
          ),
        ]),
      ),
    );
  }
}
