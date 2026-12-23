import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'search_controller.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../../widgets/receipt_ui.dart';
import '../../../theme/app_colors.dart';
import '../../../core/constants/dimensions.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _textCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;

  static const _allFilters = [
    'All',
    'Warranty',
    'Food',
    'Electronics',
    'Fashion',
    'Grocery',
    'Fuel',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _textCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _textCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        ref.read(searchQueryProvider.notifier).state = value;
      }
    });
  }

  Future<void> _showRowMenu(ReceiptModel r) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
              title: const Text('Delete', style: TextStyle(color: AppColors.error)),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') {
      context.push('/preview', extra: {'receipt': r, 'imagePath': r.imageUrl});
    } else if (action == 'delete') {
      await _confirmDelete(r);
    }
  }

  Future<void> _confirmDelete(ReceiptModel r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this receipt?'),
        content: const Text("This can't be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final repo = ref.read(receiptRepositoryProvider);
    await repo.deleteReceipt(r.id);
    ref.invalidate(dashboardReceiptsProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: const Text('Receipt deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await repo.addReceipt(r);
            ref.invalidate(dashboardReceiptsProvider);
          },
        ),
      ),
    );
  }

  void _openFilterSheet(List<String> availableFilters, String currentFilter) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in availableFilters)
                ChoiceChip(
                  label: Text(f),
                  selected: currentFilter == f,
                  selectedColor: AppColors.ink,
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    color: currentFilter == f ? Colors.white : AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) {
                    ref.read(searchFilterProvider.notifier).state = f;
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final receiptsAsync = ref.watch(dashboardReceiptsProvider);
    final allReceipts = receiptsAsync.value ?? const <ReceiptModel>[];
    final results = ref.watch(searchResultsProvider);
    final filter = ref.watch(searchFilterProvider);
    final t = Theme.of(context).textTheme;

    const surface = Color(0xFFF4F5F7);
    final rupee = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final now = DateTime.now();
    final monthTotal = allReceipts
        .where((r) => r.purchaseDate.year == now.year && r.purchaseDate.month == now.month && (r.warrantyMonths ?? 0) == 0)
        .fold<double>(0.0, (sum, r) => sum + r.totalAmount);

    final availableFilters = _allFilters.where((f) {
      if (f == 'All') return true;
      if (f == 'Warranty') return allReceipts.any((r) => (r.warrantyMonths ?? 0) > 0);
      return allReceipts.any((r) => r.category.toLowerCase() == f.toLowerCase());
    }).toList();

    final grouped = <String, List<ReceiptModel>>{};
    final monthHeadingFmt = DateFormat('MMMM yyyy');
    for (final r in results) {
      grouped.putIfAbsent(monthHeadingFmt.format(r.purchaseDate), () => []).add(r);
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Decorative soft teal blob behind top-right header (<10% opacity)
          Positioned(
            top: -60,
            right: -60,
            child: IgnorePointer(
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  color: AppColors.teal.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Top row: Slipo wordmark + search/filter circle buttons ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
                    children: [
                      Text(
                        'Slipo',
                        style: t.titleLarge?.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ink,
                        ),
                      ),
                      const Spacer(),
                      _CircleHeaderBtn(
                        tooltip: 'Search',
                        svgAsset: 'assets/Icons Lucide/Search.svg',
                        onTap: () => _searchFocus.requestFocus(),
                      ),
                      const SizedBox(width: 8),
                      _CircleHeaderBtn(
                        tooltip: 'Filter',
                        svgAsset: 'assets/Icons Lucide/Filter.svg',
                        onTap: () => _openFilterSheet(availableFilters, filter),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // ── Title & Subtitle ────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Receipts',
                        style: t.headlineLarge?.copyWith(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ink,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        allReceipts.isEmpty
                            ? '0 receipts'
                            : '${allReceipts.length} ${allReceipts.length == 1 ? 'receipt' : 'receipts'} · ${rupee.format(monthTotal)} this month',
                        style: t.bodyMedium?.copyWith(fontSize: 15, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── Pill Search Bar (56px high) ─────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: TextField(
                      controller: _textCtrl,
                      focusNode: _searchFocus,
                      textInputAction: TextInputAction.search,
                      onChanged: _onSearchChanged,
                      onSubmitted: (v) {
                        _debounce?.cancel();
                        ref.read(searchQueryProvider.notifier).state = v;
                        _searchFocus.unfocus();
                      },
                      style: t.bodyMedium?.copyWith(color: AppColors.ink),
                      decoration: InputDecoration(
                        hintText: 'Search merchant, category, amount or date',
                        hintStyle: t.bodyMedium?.copyWith(color: AppColors.muted),
                        prefixIcon: Padding(
                          padding: const EdgeInsets.all(16),
                          child: SvgPicture.asset(
                            'assets/Icons Lucide/Search.svg',
                            width: 20,
                            height: 20,
                            colorFilter: const ColorFilter.mode(AppColors.muted, BlendMode.srcIn),
                          ),
                        ),
                        suffixIcon: _textCtrl.text.isNotEmpty
                            ? SizedBox(
                                width: 44,
                                height: 44,
                                child: IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                                  onPressed: () {
                                    _debounce?.cancel();
                                    _textCtrl.clear();
                                    ref.read(searchQueryProvider.notifier).state = '';
                                  },
                                ),
                              )
                            : null,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ── Filter Chips (40px high, ink selected) ──────────────────
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final f in availableFilters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => ref.read(searchFilterProvider.notifier).state = f,
                            child: Container(
                              height: 40,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                color: filter == f ? AppColors.ink : Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                border: filter == f ? null : Border.all(color: AppColors.outlineLight),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (f != 'All') ...[
                                    SvgPicture.asset(
                                      f == 'Warranty' ? 'assets/Icons Lucide/Warrenty.svg' : categorySvgAsset(f),
                                      width: 16,
                                      height: 16,
                                      colorFilter: ColorFilter.mode(
                                        filter == f ? Colors.white : AppColors.ink,
                                        BlendMode.srcIn,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    f,
                                    style: t.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: filter == f ? Colors.white : AppColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ── Body ────────────────────────────────────────────────────
                Expanded(
                  child: receiptsAsync.when(
                    loading: () => ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: 3,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, __) => Container(
                        height: 80,
                        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
                      ),
                    ),
                    error: (_, __) => Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text("Couldn't load receipts", style: t.bodyMedium?.copyWith(color: AppColors.ink)),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => ref.invalidate(dashboardReceiptsProvider),
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                    data: (_) {
                      if (allReceipts.isEmpty) {
                        return _LimeEmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'No receipts yet',
                          subtitle: 'Scan your first bill to see it here',
                          buttonLabel: '+ Scan a receipt',
                          onPressed: () => context.push('/scan'),
                        );
                      }
                      if (results.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "No matches for '${_textCtrl.text.trim()}'",
                                style: t.titleSmall?.copyWith(color: AppColors.ink),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () {
                                  _debounce?.cancel();
                                  _textCtrl.clear();
                                  ref.read(searchQueryProvider.notifier).state = '';
                                  ref.read(searchFilterProvider.notifier).state = 'All';
                                },
                                child: const Text('Clear search'),
                              ),
                            ],
                          ),
                        );
                      }
                      final entries = grouped.entries.toList();
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, AppDimensions.bottomNavClearance),
                        itemCount: entries.length,
                        itemBuilder: (_, groupIdx) {
                          final entry = entries[groupIdx];
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (groupIdx > 0) const SizedBox(height: 24),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  entry.key,
                                  style: t.bodyMedium?.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                              for (int i = 0; i < entry.value.length; i++) ...[
                                if (i > 0) const SizedBox(height: 12),
                                _ReceiptCard(
                                  receipt: entry.value[i],
                                  rupee: rupee,
                                  onTap: () => context.push('/receipt/${entry.value[i].id}'),
                                  onMenu: () => _showRowMenu(entry.value[i]),
                                ),
                              ],
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleHeaderBtn extends StatelessWidget {
  final String tooltip;
  final String svgAsset;
  final VoidCallback onTap;

  const _CircleHeaderBtn({required this.tooltip, required this.svgAsset, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: SvgPicture.asset(
                svgAsset,
                width: 20,
                height: 20,
                colorFilter: const ColorFilter.mode(AppColors.ink, BlendMode.srcIn),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LimeEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onPressed;

  const _LimeEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(color: Color(0xFFF4F5F7), shape: BoxShape.circle),
            child: Icon(icon, size: 42, color: AppColors.ink),
          ),
          const SizedBox(height: 20),
          Text(title, style: t.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.ink)),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: t.bodyMedium?.copyWith(fontSize: 15, color: AppColors.muted),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.limeAccent,
                foregroundColor: AppColors.ink,
                shape: const StadiumBorder(),
              ),
              onPressed: onPressed,
              child: Text(buttonLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  final ReceiptModel receipt;
  final NumberFormat rupee;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  const _ReceiptCard({
    required this.receipt,
    required this.rupee,
    required this.onTap,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final storeName = receipt.merchant.split(' | ').last;
    final isWarranty = (receipt.warrantyMonths ?? 0) > 0;
    final iconAsset = isWarranty ? 'assets/Icons Lucide/Warrenty.svg' : categorySvgAsset(receipt.category);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        onLongPress: onMenu,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.outlineLight),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Stack(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F5F7),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          iconAsset,
                          width: 22,
                          height: 22,
                          colorFilter: const ColorFilter.mode(AppColors.ink, BlendMode.srcIn),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.teal,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      storeName,
                      style: t.titleSmall?.copyWith(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.ink),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        SvgPicture.asset(
                          iconAsset,
                          width: 14,
                          height: 14,
                          colorFilter: const ColorFilter.mode(AppColors.muted, BlendMode.srcIn),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${isWarranty ? 'Warranty' : receipt.category} · ${DateFormat('dd MMM').format(receipt.purchaseDate)}',
                            style: t.bodySmall?.copyWith(fontSize: 13, color: AppColors.muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                rupee.format(receipt.totalAmount),
                style: t.titleSmall?.copyWith(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.ink),
              ),
              SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  tooltip: 'More',
                  onPressed: onMenu,
                  icon: const Icon(Icons.more_vert_rounded, color: AppColors.muted, size: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
