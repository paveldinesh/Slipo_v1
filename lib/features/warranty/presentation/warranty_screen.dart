import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../../widgets/receipt_ui.dart';
import '../../../theme/app_colors.dart';
import '../../../core/constants/dimensions.dart';

class WarrantyScreen extends ConsumerStatefulWidget {
  const WarrantyScreen({super.key});

  @override
  ConsumerState<WarrantyScreen> createState() => _WarrantyScreenState();
}

class _WarrantyScreenState extends ConsumerState<WarrantyScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  String _filter = 'All';
  String _query = '';

  static const _filters = ['All', 'Active', 'Expiring', 'Expired'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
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
        title: const Text('Delete this warranty?'),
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
        content: const Text('Warranty deleted'),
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

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _filters)
                ChoiceChip(
                  label: Text(f),
                  selected: _filter == f,
                  selectedColor: AppColors.accent,
                  labelStyle: TextStyle(
                    color: _filter == f ? Colors.white : AppColors.textPrimaryLight,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) {
                    setState(() => _filter = f);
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
    final async = ref.watch(dashboardReceiptsProvider);
    final all = async.value ?? const <ReceiptModel>[];
    final now = DateTime.now();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t = Theme.of(context).textTheme;

    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final outline = isDark ? AppColors.outlineDark : AppColors.outlineLight;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    final warranties = all.where((r) => (r.warrantyMonths ?? 0) > 0).toList();
    final expiring = <ReceiptModel>[];
    final active = <ReceiptModel>[];
    final expired = <ReceiptModel>[];

    for (final w in warranties) {
      final days = warrantyExpiry(w).difference(now).inDays;
      if (days < 0) {
        expired.add(w);
      } else if (days <= 30) {
        expiring.add(w);
      } else {
        active.add(w);
      }
    }

    bool matchesQuery(ReceiptModel w) {
      if (_query.isEmpty) return true;
      return w.merchant.toLowerCase().contains(_query.toLowerCase());
    }

    final showExpiring = (_filter == 'All' || _filter == 'Expiring') ? expiring.where(matchesQuery).toList() : const <ReceiptModel>[];
    final showActive = (_filter == 'All' || _filter == 'Active') ? active.where(matchesQuery).toList() : const <ReceiptModel>[];
    final showExpired = (_filter == 'All' || _filter == 'Expired') ? expired.where(matchesQuery).toList() : const <ReceiptModel>[];
    final anyShown = showExpiring.isNotEmpty || showActive.isNotEmpty || showExpired.isNotEmpty;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ─────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Warranty', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: textPrimary)),
                        const SizedBox(height: 2),
                        Text(
                          '${active.length} active · ${expiring.length} expiring · ${expired.length} expired',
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
                      onPressed: _openFilterSheet,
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

            // ── Search field (radius 999, 1px border) ──────────────────────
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
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  style: t.bodyMedium?.copyWith(color: textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search warranties',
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
                    suffixIcon: _query.isNotEmpty
                        ? SizedBox(
                            width: 44,
                            height: 44,
                            child: IconButton(
                              tooltip: 'Clear',
                              icon: Icon(Icons.close_rounded, color: textSec, size: 20),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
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

            // ── Filter chips ───────────────────────────────────────────────
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final f in _filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _filter = f),
                        child: Container(
                          height: 36,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: _filter == f
                                ? AppColors.accent
                                : (isDark ? AppColors.surfaceVariantDark : const Color(0xFFF4F4F6)),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            f,
                            style: t.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: _filter == f ? Colors.white : textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Grouped List / Empty State ─────────────────────────────────
            Expanded(
              child: !anyShown
                  ? EmptyVaultState(
                      icon: Icons.verified_user_outlined,
                      title: _filter == 'All'
                          ? 'No warranties yet'
                          : 'No ${_filter.toLowerCase()} warranties',
                      subtitle: 'Add a warranty to track when it expires',
                      actionLabel: 'Add a warranty',
                      onAction: () => context.push('/preview', extra: {'isManualEntry': true}),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, AppDimensions.bottomNavClearance),
                      children: [
                        if (showExpiring.isNotEmpty) ...[
                          _GroupHeader('Expiring soon', textSec),
                          for (final w in showExpiring) ...[
                            _WarrantyCard(
                              receipt: w,
                              status: 'Expiring',
                              cardBg: cardBg,
                              outline: outline,
                              textPrimary: textPrimary,
                              textSec: textSec,
                              accentColor: AppColors.warning,
                              badgeBg: AppColors.warningLight,
                              onTap: () => context.push('/receipt/${w.id}'),
                              onMenu: () => _showRowMenu(w),
                            ),
                            const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 12),
                        ],
                        if (showActive.isNotEmpty) ...[
                          _GroupHeader('Active', textSec),
                          for (final w in showActive) ...[
                            _WarrantyCard(
                              receipt: w,
                              status: 'Active',
                              cardBg: cardBg,
                              outline: outline,
                              textPrimary: textPrimary,
                              textSec: textSec,
                              accentColor: const Color(0xFF6B6F7B),
                              badgeBg: const Color(0xFFF4F4F6),
                              onTap: () => context.push('/receipt/${w.id}'),
                              onMenu: () => _showRowMenu(w),
                            ),
                            const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 12),
                        ],
                        if (showExpired.isNotEmpty) ...[
                          _GroupHeader('Expired', textSec),
                          for (final w in showExpired) ...[
                            _WarrantyCard(
                              receipt: w,
                              status: 'Expired',
                              cardBg: cardBg,
                              outline: outline,
                              textPrimary: textPrimary,
                              textSec: textSec,
                              accentColor: AppColors.error,
                              badgeBg: AppColors.errorLight,
                              onTap: () => context.push('/receipt/${w.id}'),
                              onMenu: () => _showRowMenu(w),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final String title;
  final Color color;
  const _GroupHeader(this.title, this.color);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _WarrantyCard extends StatelessWidget {
  final ReceiptModel receipt;
  final String status;
  final Color cardBg;
  final Color outline;
  final Color textPrimary;
  final Color textSec;
  final Color accentColor;
  final Color badgeBg;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  const _WarrantyCard({
    required this.receipt,
    required this.status,
    required this.cardBg,
    required this.outline,
    required this.textPrimary,
    required this.textSec,
    required this.accentColor,
    required this.badgeBg,
    required this.onTap,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final expiry = warrantyExpiry(receipt);
    final fmt = DateFormat('d MMM yyyy');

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
                decoration: BoxDecoration(
                  color: badgeBg,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: SvgPicture.asset(
                    'assets/Icons Lucide/Warrenty.svg',
                    width: 20,
                    height: 20,
                    colorFilter: ColorFilter.mode(accentColor, BlendMode.srcIn),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      receipt.merchant.split(' | ').last,
                      style: t.titleSmall?.copyWith(color: textPrimary, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${fmt.format(receipt.purchaseDate)} → ${fmt.format(expiry)}',
                      style: t.bodySmall?.copyWith(color: textSec),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status,
                  style: t.labelSmall?.copyWith(color: accentColor, fontWeight: FontWeight.w600),
                ),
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
