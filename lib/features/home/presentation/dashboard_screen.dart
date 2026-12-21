import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'dashboard_controller.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../../core/theme/colors.dart';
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

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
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
            SliverToBoxAdapter(
              child: Container(
                color: sheet,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SafeArea(
                  bottom: false,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const _SlipoLogo(),
                      const Spacer(),
                      IconButton.filledTonal(
                        tooltip: 'Profile',
                        onPressed: () => context.go('/profile'),
                        icon: const Icon(Icons.person_outline_rounded),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    InkWell(
                      onTap: () => context.go('/stats'),
                      borderRadius: BorderRadius.circular(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Text(
                              _showAllTime ? 'All time' : 'This month',
                              style: t.bodyMedium,
                            ),
                            const Spacer(),
                            ChoiceChip(
                              label: const Text('All time'),
                              selected: _showAllTime,
                              onSelected: (v) => setState(() => _showAllTime = v),
                              visualDensity: VisualDensity.compact,
                            ),
                          ]),
                          const SizedBox(height: 6),
                          Builder(builder: (_) {
                            final allTimeTotal = s.recentReceipts
                                .where((r) => (r.warrantyMonths ?? 0) == 0 && r.totalAmount > 0)
                                .fold<double>(0, (sum, r) => sum + r.totalAmount);
                            final displayAmount = _showAllTime ? allTimeTotal : s.totalSpendMonth;
                            return AmountText(displayAmount, style: t.displayLarge!);
                          }),
                          const SizedBox(height: 4),
                          Text(
                            'This year: ₹${s.totalSpendYear.toStringAsFixed(0)}',
                            style: t.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(children: [
                      _Stat('Bills', '${s.totalCount}', () => context.go('/search')),
                      const SizedBox(width: 8),
                      _Stat('Warranties', '${s.activeWarranties}', () => context.go('/warranty')),
                      const SizedBox(width: 8),
                      _Stat(
                        'This month',
                        '${s.recentReceipts.where((r) => r.purchaseDate.year == DateTime.now().year && r.purchaseDate.month == DateTime.now().month).length}',
                        () => context.go('/stats'),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(children: [
                  _Pill(Icons.upload_rounded, 'Upload', () => context.push('/scan?source=gallery')),
                  const SizedBox(width: 8),
                  _Pill(Icons.edit_outlined, 'Manual', () => context.push('/preview', extra: {'isManualEntry': true})),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => context.go('/stats'),
                    child: const Text('Stats'),
                  ),
                ]),
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Container(
                decoration: BoxDecoration(
                  color: sheet,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Recent receipts', style: t.titleLarge),
                      if (s.totalSpendMonth == 0 && s.recentReceipts.isNotEmpty)
                        Text('Showing all time', style: t.bodySmall),
                    ]),
                    const Spacer(),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.filter_list_rounded, size: 20),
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
                      onPressed: () => context.go('/search'),
                      style: TextButton.styleFrom(foregroundColor: AppColors.obsidianBlack),
                      child: const Text('View all'),
                    ),
                  ]),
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
                  const SizedBox(height: 8),
                  Builder(builder: (context) {
                    final filtered = _applyFilters(s.recentReceipts);
                    if (filtered.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Column(children: [
                            const Icon(Icons.receipt_long_rounded, size: 40),
                            const SizedBox(height: 12),
                            Text(
                              s.recentReceipts.isEmpty ? 'Your vault is empty' : 'No matching receipts',
                              style: t.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.recentReceipts.isEmpty
                                  ? 'Scan a receipt to get started'
                                  : 'Try clearing a filter chip',
                              style: t.bodyMedium,
                            ),
                            const SizedBox(height: 16),
                            if (s.recentReceipts.isEmpty)
                              FilledButton(
                                onPressed: () => context.push('/scan'),
                                child: const Text('Scan a receipt'),
                              ),
                          ]),
                        ),
                      );
                    }
                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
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

class _Stat extends StatelessWidget {
  final String label, value;
  final VoidCallback onTap;
  const _Stat(this.label, this.value, this.onTap);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 16),
              Text(value, style: theme.textTheme.titleLarge),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SlipoLogo extends StatefulWidget {
  const _SlipoLogo();

  @override
  State<_SlipoLogo> createState() => _SlipoLogoState();
}

class _SlipoLogoState extends State<_SlipoLogo> {
  static const _assetPath = 'assets/images/slipo_logo.svg';
  bool _hasAsset = false;

  @override
  void initState() {
    super.initState();
    _checkAsset();
  }

  Future<void> _checkAsset() async {
    try {
      await rootBundle.load(_assetPath);
      if (mounted) setState(() => _hasAsset = true);
    } catch (_) {
      // Asset missing — fall back to "Slipo" text without crashing.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasAsset) {
      return SvgPicture.asset(_assetPath, height: 28, fit: BoxFit.contain);
    }
    return Text('Slipo', style: Theme.of(context).textTheme.titleLarge);
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Pill(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: SizedBox(
        height: 44,
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 18, color: theme.colorScheme.onSurface),
          label: FittedBox(
            child: Text(label, style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.w600)),
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: Size.zero,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            side: BorderSide(color: theme.colorScheme.outline),
            shape: const StadiumBorder(),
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
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            tooltip: 'Remove receipt',
            onPressed: onRemove,
          ),
        ]),
      ),
    );
  }
}
