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
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in availableFilters)
                ChoiceChip(
                  label: Text(f),
                  selected: currentFilter == f,
                  selectedColor: AppColors.accent,
                  labelStyle: TextStyle(
                    color: currentFilter == f ? Colors.white : AppColors.textPrimaryLight,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t = Theme.of(context).textTheme;

    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final outline = isDark ? AppColors.outlineDark : AppColors.outlineLight;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final inputBg = isDark ? AppColors.surfaceVariantDark : const Color(0xFFF4F4F6);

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

    // Group results by Month Year
    final grouped = <String, List<ReceiptModel>>{};
    final monthHeadingFmt = DateFormat('MMMM yyyy');
    for (final r in results) {
      final key = monthHeadingFmt.format(r.purchaseDate);
      grouped.putIfAbsent(key, () => []).add(r);
    }

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header (no back button — bottom tab) ───────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Receipts',
                          style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          allReceipts.isEmpty
                              ? '0 receipts'
                              : '${allReceipts.length} ${allReceipts.length == 1 ? 'receipt' : 'receipts'} · ${rupee.format(monthTotal)} this month',
                          style: t.bodySmall?.copyWith(color: textSec),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: 'Search',
                      onPressed: () => _searchFocus.requestFocus(),
                      icon: SvgPicture.asset(
                        'assets/Icons Lucide/Search.svg',
                        width: 20,
                        height: 20,
                        colorFilter: ColorFilter.mode(textPrimary, BlendMode.srcIn),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: 'Filter',
                      onPressed: () => _openFilterSheet(availableFilters, filter),
                      icon: SvgPicture.asset(
                        'assets/Icons Lucide/Filter.svg',
                        width: 20,
                        height: 20,
                        colorFilter: ColorFilter.mode(textPrimary, BlendMode.srcIn),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ── Search field (250ms debounce, radius 999) ──────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceVariantDark : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: outline),
                ),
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
                  style: t.bodyMedium?.copyWith(color: textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search merchant, category, amount or date',
                    hintStyle: t.bodyMedium?.copyWith(color: textSec),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SvgPicture.asset(
                        'assets/Icons Lucide/Search.svg',
                        width: 20,
                        height: 20,
                        colorFilter: ColorFilter.mode(textSec, BlendMode.srcIn),
                      ),
                    ),
                    suffixIcon: _textCtrl.text.isNotEmpty
                        ? SizedBox(
                            width: 44,
                            height: 44,
                            child: IconButton(
                              tooltip: 'Clear search',
                              icon: Icon(Icons.close_rounded, color: textSec, size: 20),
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
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // ── Filter chips (height 36, radius 999) ───────────────────────
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final f in availableFilters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => ref.read(searchFilterProvider.notifier).state = f,
                        child: Container(
                          height: 36,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: filter == f
                                ? AppColors.accent
                                : (isDark ? AppColors.surfaceVariantDark : const Color(0xFFF4F4F6)),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            f,
                            style: t.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: filter == f ? Colors.white : textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Body (loading / error / empty / month-grouped list) ────────
            Expanded(
              child: receiptsAsync.when(
                loading: () => ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: 3,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, __) => Container(
                    height: 76,
                    decoration: BoxDecoration(
                      color: inputBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                error: (_, __) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text("Couldn't load receipts", style: t.bodyMedium?.copyWith(color: textPrimary)),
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
                    return EmptyVaultState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No receipts yet',
                      subtitle: 'Scan your first bill to see it here',
                      actionLabel: 'Scan a receipt',
                      onAction: () => context.push('/scan'),
                    );
                  }
                  if (results.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "No matches for '${_textCtrl.text.trim()}'",
                            style: t.titleSmall?.copyWith(color: textPrimary),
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
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, AppDimensions.bottomNavClearance),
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
                              style: t.labelMedium?.copyWith(color: textSec, fontWeight: FontWeight.w600),
                            ),
                          ),
                          for (int i = 0; i < entry.value.length; i++) ...[
                            if (i > 0) const SizedBox(height: 12),
                            _ReceiptCard(
                              receipt: entry.value[i],
                              cardBg: cardBg,
                              outline: outline,
                              textPrimary: textPrimary,
                              textSec: textSec,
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
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  final ReceiptModel receipt;
  final Color cardBg;
  final Color outline;
  final Color textPrimary;
  final Color textSec;
  final NumberFormat rupee;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  const _ReceiptCard({
    required this.receipt,
    required this.cardBg,
    required this.outline,
    required this.textPrimary,
    required this.textSec,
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
      color: cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        onLongPress: onMenu,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: outline),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Color(0xFFF4F4F6),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: SvgPicture.asset(
                    iconAsset,
                    width: 20,
                    height: 20,
                    colorFilter: const ColorFilter.mode(Color(0xFF6B6F7B), BlendMode.srcIn),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      storeName,
                      style: t.titleSmall?.copyWith(color: textPrimary, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${isWarranty ? 'Warranty' : receipt.category} · ${DateFormat('dd MMM').format(receipt.purchaseDate)}',
                      style: t.bodySmall?.copyWith(color: textSec),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                rupee.format(receipt.totalAmount),
                style: t.titleSmall?.copyWith(color: textPrimary, fontWeight: FontWeight.w700),
              ),
              SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  tooltip: 'More',
                  onPressed: onMenu,
                  icon: Icon(Icons.more_horiz_rounded, color: textSec, size: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
