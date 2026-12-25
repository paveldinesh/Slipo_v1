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
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _filters)
                ChoiceChip(
                  label: Text(f),
                  selected: _filter == f,
                  selectedColor: AppColors.ink,
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    color: _filter == f ? Colors.white : AppColors.ink,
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

  IconData _chipIcon(String f) {
    switch (f) {
      case 'Active':
        return Icons.bolt_rounded;
      case 'Expiring':
        return Icons.schedule_rounded;
      case 'Expired':
        return Icons.check_circle_outline_rounded;
      default:
        return Icons.grid_view_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(dashboardReceiptsProvider).value ?? const <ReceiptModel>[];
    final now = DateTime.now();
    final t = Theme.of(context).textTheme;
    const surface = Color(0xFFF4F5F7);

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

    bool matchesQuery(ReceiptModel w) =>
        _query.isEmpty || w.merchant.toLowerCase().contains(_query.toLowerCase());

    final showExpiring = (_filter == 'All' || _filter == 'Expiring') ? expiring.where(matchesQuery).toList() : const <ReceiptModel>[];
    final showActive = (_filter == 'All' || _filter == 'Active') ? active.where(matchesQuery).toList() : const <ReceiptModel>[];
    final showExpired = (_filter == 'All' || _filter == 'Expired') ? expired.where(matchesQuery).toList() : const <ReceiptModel>[];
    final anyShown = showExpiring.isNotEmpty || showActive.isNotEmpty || showExpired.isNotEmpty;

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
                // ── Top row: Slipo wordmark + Profile circle button ─────────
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
                      Tooltip(
                        message: 'Profile',
                        child: Material(
                          color: Colors.white,
                          shape: const CircleBorder(),
                          elevation: 2,
                          shadowColor: Colors.black.withValues(alpha: 0.08),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => context.go('/profile'),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: SvgPicture.asset(
                                  'assets/Icons Lucide/Profile.svg',
                                  width: 20,
                                  height: 20,
                                  colorFilter: const ColorFilter.mode(AppColors.ink, BlendMode.srcIn),
                                ),
                              ),
                            ),
                          ),
                        ),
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
                        'Warranty',
                        style: t.headlineLarge?.copyWith(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ink,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Keep track of your product warranties',
                        style: t.bodyMedium?.copyWith(fontSize: 15, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── Pill Search Bar with Divider + Filter Icon ──────────────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            focusNode: _searchFocus,
                            onChanged: (v) => setState(() => _query = v.trim()),
                            style: t.bodyMedium?.copyWith(color: AppColors.ink),
                            decoration: InputDecoration(
                              hintText: 'Search warranties...',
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
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                        Container(width: 1, height: 24, color: AppColors.outlineLight),
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: IconButton(
                            tooltip: 'Filter',
                            onPressed: _openFilterSheet,
                            icon: SvgPicture.asset(
                              'assets/Icons Lucide/Filter.svg',
                              width: 20,
                              height: 20,
                              colorFilter: const ColorFilter.mode(AppColors.ink, BlendMode.srcIn),
                            ),
                          ),
                        ),
                      ],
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
                      for (final f in _filters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => setState(() => _filter = f),
                            child: Container(
                              height: 40,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                color: _filter == f ? AppColors.ink : Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                border: _filter == f ? null : Border.all(color: AppColors.outlineLight),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _chipIcon(f),
                                    size: 16,
                                    color: _filter == f ? Colors.white : AppColors.ink,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    f,
                                    style: t.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: _filter == f ? Colors.white : AppColors.ink,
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

                // ── Grouped List / Empty State ──────────────────────────────
                Expanded(
                  child: !anyShown
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                              Container(
                                width: 96,
                                height: 96,
                                decoration: const BoxDecoration(color: surface, shape: BoxShape.circle),
                                child: Center(
                                  child: SvgPicture.asset(
                                    'assets/Icons Lucide/Warrenty.svg',
                                    width: 44,
                                    height: 44,
                                    colorFilter: const ColorFilter.mode(AppColors.ink, BlendMode.srcIn),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                _filter == 'All'
                                    ? 'No warranties yet'
                                    : 'No ${_filter.toLowerCase()} warranties',
                                style: t.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.ink),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Add a warranty to track when it expires and never miss it again.',
                                textAlign: TextAlign.center,
                                style: t.bodyMedium?.copyWith(fontSize: 15, color: AppColors.muted),
                              ),
                              const SizedBox(height: 24),
                              SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.accent,
                                    foregroundColor: Colors.white,
                                    shape: const StadiumBorder(),
                                  ),
                                  onPressed: () => context.push('/preview', extra: {'isManualEntry': true}),
                                  child: const Text('+ Add a warranty', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, AppDimensions.bottomNavClearance),
                          children: [
                            if (showExpiring.isNotEmpty) ...[
                              const _GroupHeader('Expiring soon'),
                              for (final w in showExpiring) ...[
                                _WarrantyCard(
                                  receipt: w,
                                  status: 'Expiring in ${warrantyExpiry(w).difference(now).inDays} days',
                                  iconColor: AppColors.warning,
                                  badgeBg: AppColors.warningLight,
                                  showTealDot: false,
                                  onTap: () => context.push('/receipt/${w.id}'),
                                  onMenu: () => _showRowMenu(w),
                                ),
                                const SizedBox(height: 12),
                              ],
                              const SizedBox(height: 12),
                            ],
                            if (showActive.isNotEmpty) ...[
                              const _GroupHeader('Active'),
                              for (final w in showActive) ...[
                                _WarrantyCard(
                                  receipt: w,
                                  status: 'Active',
                                  iconColor: AppColors.ink,
                                  badgeBg: surface,
                                  showTealDot: true,
                                  onTap: () => context.push('/receipt/${w.id}'),
                                  onMenu: () => _showRowMenu(w),
                                ),
                                const SizedBox(height: 12),
                              ],
                              const SizedBox(height: 12),
                            ],
                            if (showExpired.isNotEmpty) ...[
                              const _GroupHeader('Expired'),
                              for (final w in showExpired) ...[
                                _WarrantyCard(
                                  receipt: w,
                                  status: 'Expired',
                                  iconColor: AppColors.error,
                                  badgeBg: AppColors.errorLight,
                                  showTealDot: false,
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
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final String title;
  const _GroupHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.muted,
            ),
      ),
    );
  }
}

class _WarrantyCard extends StatelessWidget {
  final ReceiptModel receipt;
  final String status;
  final Color iconColor;
  final Color badgeBg;
  final bool showTealDot;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  const _WarrantyCard({
    required this.receipt,
    required this.status,
    required this.iconColor,
    required this.badgeBg,
    required this.showTealDot,
    required this.onTap,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final expiry = warrantyExpiry(receipt);
    final fmt = DateFormat('dd MMM');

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
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          'assets/Icons Lucide/Warrenty.svg',
                          width: 22,
                          height: 22,
                          colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                        ),
                      ),
                    ),
                    if (showTealDot)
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
                      receipt.merchant.split(' | ').last,
                      style: t.titleSmall?.copyWith(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.ink),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Purchased ${fmt.format(receipt.purchaseDate)} · Expires ${fmt.format(expiry)}',
                      style: t.bodySmall?.copyWith(fontSize: 13, color: AppColors.muted),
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
                  style: t.labelSmall?.copyWith(color: iconColor, fontWeight: FontWeight.w600),
                ),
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
