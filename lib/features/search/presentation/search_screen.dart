import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'search_controller.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../../widgets/receipt_ui.dart';
import '../../../theme/app_colors.dart';
import '../../../core/constants/dimensions.dart';
import '../../../core/constants/spacing.dart';


class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _textCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(searchQueryProvider.notifier).state = '';
        ref.read(searchFilterProvider.notifier).state = 'All';
      }
    });
    _textCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(searchResultsProvider);
    final filter = ref.watch(searchFilterProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final inputBg = isDark ? AppColors.surfaceVariantDark : Colors.white;

    final rupee = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(spaceLg, spaceMd, spaceLg, spaceSm),
              child: Row(
                children: [
                  Text(
                    'Receipts',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: 'Filter',
                      onPressed: () {},
                      icon: Icon(Icons.filter_list_rounded, color: textPrimary, size: 22),
                    ),
                  ),
                ],
              ),
            ),

            // ── Search bar ─────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: spaceLg),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    if (isDark)
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.03),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      )
                    else
                      BoxShadow(
                        color: AppColors.obsidianBlack.withValues(alpha: 0.07),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                  ],
                ),
                child: TextField(
                  controller: _textCtrl,
                  onChanged: (v) => ref.read(searchQueryProvider.notifier).state = v,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search merchant, category, amount…',
                    hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textSec),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: isDark ? Colors.white : AppColors.obsidianBlack,
                      size: 22,
                    ),
                    suffixIcon: _textCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear_rounded, color: textSec, size: 20),
                            onPressed: () {
                              _textCtrl.clear();
                              ref.read(searchQueryProvider.notifier).state = '';
                            })
                        : null,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14))))),
            const SizedBox(height: spaceSm),

            // ── Filter chips ───────────────────────────────────────────────
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: spaceLg),
                children: ['All', 'Warranty', 'Electronics', 'Food', 'Fashion', 'Grocery', 'Travel', 'Health', 'Other'].map((f) {
                  final sel = filter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: spaceSm),
                    child: GestureDetector(
                      onTap: () => ref.read(searchFilterProvider.notifier).state = f,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: sel
                              ? AppColors.accent
                              : (isDark ? AppColors.surfaceVariantDark : const Color(0xFFF4F4F6)),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          f,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: sel ? Colors.white : textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList())),
            const SizedBox(height: spaceMd),

            // ── Result count ───────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: spaceLg),
              child: Text(
                results.length == 1 ? '1 result' : '${results.length} results',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textSec, fontWeight: FontWeight.w500))),
            const SizedBox(height: spaceSm),

            // ── Result list ────────────────────────────────────────────────
            Expanded(
              child: results.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(spaceLg),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 48, color: textSec.withValues(alpha: 0.45)),
                            const SizedBox(height: spaceMd),
                            if (_textCtrl.text.trim().isNotEmpty) ...[
                              Text(
                                "No matches for '${_textCtrl.text.trim()}'",
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: textPrimary),
                              ),
                              const SizedBox(height: spaceSm),
                              TextButton(
                                onPressed: () {
                                  _textCtrl.clear();
                                  ref.read(searchQueryProvider.notifier).state = '';
                                },
                                child: const Text('Clear search'),
                              ),
                            ] else ...[
                              Text(
                                'No receipts yet',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: textPrimary),
                              ),
                              const SizedBox(height: spaceMd),
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
                                onPressed: () => context.push('/scan'),
                                child: const Text('Scan a bill'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(spaceLg, 0, spaceLg, AppDimensions.bottomNavClearance),
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final r = results[index];
                        final parts = r.merchant.split(' | ');
                        final storeName = parts.last;
                        final (catBg, catFg, _) = categoryStyle(r.category);

                        String? warrantyLabel;
                        Color? wBg, wFg;
                        bool isExpiredWarranty = false;
                        if (r.warrantyMonths != null && r.warrantyMonths! > 0) {
                          final exp = warrantyExpiry(r);
                          final diff = exp.difference(DateTime.now()).inDays;
                          if (diff > 0) {
                            warrantyLabel = '${diff}D LEFT';
                            wBg = diff <= 30 ? AppColors.warningLight : AppColors.warrantyGreenBg;
                            wFg = diff <= 30 ? AppColors.warning : AppColors.warrantyGreenFg;
                          } else {
                            isExpiredWarranty = true;
                          }
                        }

                        return GestureDetector(
                          onTap: () => context.push('/receipt/${r.id}'),
                          onLongPress: () => _showRowMenu(r),
                          child: Container(
                            padding: const EdgeInsets.all(spaceMd),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                if (isDark)
                                  BoxShadow(
                                    color: Colors.white.withValues(alpha: 0.03),
                                    blurRadius: 20,
                                    offset: const Offset(0, 4),
                                  )
                                else
                                  BoxShadow(
                                    color: AppColors.obsidianBlack.withValues(alpha: 0.07),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: AppColors.outlineLight),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    storeName.isNotEmpty ? storeName.substring(0, 1).toUpperCase() : '?',
                                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                      color: AppColors.obsidianBlack,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: spaceMd),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        storeName.length > 14 ? '${storeName.substring(0, 14)}...' : storeName,
                                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500, color: textPrimary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: spaceXs),
                                      Row(
                                        children: [
                                          Text(
                                            DateFormat('d MMM yyyy').format(r.purchaseDate),
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textSec)),
                                          const SizedBox(width: spaceSm),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(color: catBg, borderRadius: BorderRadius.circular(5)),
                                            child: Text(
                                              r.category.toUpperCase(),
                                              style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w500, color: catFg))),
                                        ]),
                                    ])),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      rupee.format(r.totalAmount),
                                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: isExpiredWarranty ? AppColors.error : textPrimary,
                                          ),
                                    ),
                                    if (warrantyLabel != null) ...[
                                      const SizedBox(height: spaceXs),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(color: wBg, borderRadius: BorderRadius.circular(5)),
                                        child: Text(warrantyLabel, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: wFg))),
                                    ],
                                  ]),
                                SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    tooltip: 'More',
                                    icon: Icon(Icons.more_horiz_rounded, color: textSec, size: 20),
                                    onPressed: () => _showRowMenu(r),
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded, color: textSec, size: 18),
                              ])));
                      })),
          ])));
  }
}
