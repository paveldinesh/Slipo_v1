import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app.dart';
import '../../auth/data/auth_repository.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/product_model.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../../core/constants/app_constants.dart';
import '../../../theme/app_colors.dart';
import '../../../core/constants/spacing.dart';

final darkModeProvider = StateProvider<bool>((ref) => false);
final notificationsProvider = StateProvider<bool>((ref) => true);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final darkMode = themeMode == ThemeMode.dark;
    final notifications = ref.watch(notificationsProvider);
    final isDark = themeMode == ThemeMode.dark;

    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textPrimary, size: 20),
          onPressed: () => context.pop()),
        title: Text('Settings', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: textPrimary))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(spaceLg, spaceSm, spaceLg, spaceXxl),
        children: [
          // ── Appearance ────────────────────────────────────────────────────
          _SettingsSection(title: 'Appearance', textSec: textSec, children: [
            _ToggleTile(
              icon: Icons.dark_mode_outlined,
              label: 'Dark Mode',
              sub: 'Switch to dark theme',
              value: darkMode,
              onChanged: (v) => ref.read(themeModeProvider.notifier).toggle(v),
              isDark: isDark,
              cardBg: cardBg,
              textPrimary: textPrimary,
              textSec: textSec),
          ]),
          const SizedBox(height: spaceMd),

          // ── Notifications ─────────────────────────────────────────────────
          _SettingsSection(title: 'Notifications', textSec: textSec, children: [
            _ToggleTile(
              icon: Icons.notifications_outlined,
              label: 'Push Notifications',
              sub: 'Warranty expiry alerts',
              value: notifications,
              onChanged: (v) => ref.read(notificationsProvider.notifier).state = v,
              isDark: isDark,
              cardBg: cardBg,
              textPrimary: textPrimary,
              textSec: textSec),
          ]),
          const SizedBox(height: spaceMd),

          // ── Storage ───────────────────────────────────────────────────────
          _SettingsSection(title: 'Storage & Sync', textSec: textSec, children: [
            _NavTile(
              icon: Icons.folder_outlined,
              label: 'Storage Provider',
              sub: 'Manage where receipts are stored',
              isDark: isDark,
              cardBg: cardBg,
              textPrimary: textPrimary,
              textSec: textSec,
              onTap: () {}),
            _NavTile(
              icon: Icons.cloud_sync_outlined,
              label: 'Sync Settings',
              sub: 'Auto-sync to Google Drive',
              isDark: isDark,
              cardBg: cardBg,
              textPrimary: textPrimary,
              textSec: textSec,
              onTap: () {}),
          ]),
          const SizedBox(height: spaceMd),

          // ── About ─────────────────────────────────────────────────────────
          _SettingsSection(title: 'About', textSec: textSec, children: [
            _NavTile(
              icon: Icons.info_outline_rounded,
              label: 'App Version',
              sub: 'v1.0.0',
              isDark: isDark,
              cardBg: cardBg,
              textPrimary: textPrimary,
              textSec: textSec,
              onTap: () {}),
            _NavTile(
              icon: Icons.privacy_tip_outlined,
              label: 'Privacy Policy',
              sub: 'How we handle your data',
              isDark: isDark,
              cardBg: cardBg,
              textPrimary: textPrimary,
              textSec: textSec,
              onTap: () {}),
          ]),
          if (kDebugMode) ...[
            const SizedBox(height: spaceMd),
            _SettingsSection(title: 'Developer', textSec: textSec, children: [
              _NavTile(
                icon: Icons.dataset_outlined,
                label: 'Load sample data',
                sub: 'Add 8 receipts and 2 warranties (debug only)',
                isDark: isDark,
                cardBg: cardBg,
                textPrimary: textPrimary,
                textSec: textSec,
                onTap: () => _loadSampleData(context, ref),
              ),
              _NavTile(
                icon: Icons.delete_sweep_outlined,
                label: 'Clear sample data',
                sub: 'Remove only sample records',
                isDark: isDark,
                cardBg: cardBg,
                textPrimary: textPrimary,
                textSec: textSec,
                onTap: () => _clearSampleData(context, ref),
              ),
            ]),
          ],
        ]));
  }

  Future<void> _loadSampleData(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(receiptRepositoryProvider);
    final userId = ref.read(authRepositoryProvider).currentUser?.uid ?? AppConstants.mockUserId;
    final now = DateTime.now();

    final samples = <ReceiptModel>[
      _sampleReceipt('SAMPLE-01', 'Tea Leaf Food Court', 'Food', DateTime(now.year, now.month, 4), 180, userId, [
        const ProductModel(name: 'Masala Chai', quantity: 2, price: 40),
        const ProductModel(name: 'Paneer Roll', quantity: 1, price: 100),
      ]),
      _sampleReceipt('SAMPLE-02', 'Fresh Mart Grocery', 'Grocery', DateTime(now.year, now.month, 9), 1240, userId, [
        const ProductModel(name: 'Organic Milk', quantity: 2, price: 90),
        const ProductModel(name: 'Basmati Rice 5kg', quantity: 1, price: 620),
        const ProductModel(name: 'Fresh Produce', quantity: 1, price: 440),
      ]),
      _sampleReceipt('SAMPLE-03', 'City Fuel Station', 'Fuel', DateTime(now.year, now.month - 1, 18), 2100, userId, [
        const ProductModel(name: 'Petrol', quantity: 20, price: 105),
      ]),
      _sampleReceipt('SAMPLE-04', 'Apollo Pharmacy', 'Health', DateTime(now.year, now.month - 1, 22), 460, userId, [
        const ProductModel(name: 'Vitamin D3', quantity: 1, price: 320),
        const ProductModel(name: 'Pain Relief Gel', quantity: 1, price: 140),
      ]),
      _sampleReceipt('SAMPLE-05', 'Urban Coffee House', 'Food', DateTime(now.year, now.month - 2, 11), 540, userId, [
        const ProductModel(name: 'Cappuccino', quantity: 2, price: 220),
        const ProductModel(name: 'Croissant', quantity: 1, price: 100),
      ]),
      _sampleReceipt('SAMPLE-06', 'Westside Fashion', 'Fashion', DateTime(now.year, now.month - 3, 15), 2890, userId, [
        const ProductModel(name: 'Cotton Shirt', quantity: 1, price: 1490),
        const ProductModel(name: 'Chino Trousers', quantity: 1, price: 1400),
      ]),
      _sampleReceipt('SAMPLE-07', 'Dhe Puttu Restaurant', 'Food', DateTime(now.year, now.month - 4, 8), 890, userId, [
        const ProductModel(name: 'Special Puttu', quantity: 2, price: 320),
        const ProductModel(name: 'Fish Curry', quantity: 1, price: 250),
      ]),
      _sampleReceipt('SAMPLE-08', 'Reliance Digital', 'Electronics', DateTime(now.year, now.month - 5, 20), 4500, userId, [
        const ProductModel(name: 'Bluetooth Headphones', quantity: 1, price: 4500),
      ]),
      // 1 active warranty (~10 months left)
      _sampleReceipt('SAMPLE-W1', 'Sony WH-1000XM5', 'Electronics', DateTime(now.year, now.month - 2, 1), 0, userId, const [], warrantyMonths: 12),
      // 1 expiring warranty (expires within 30 days)
      _sampleReceipt('SAMPLE-W2', 'LG Microwave Oven', 'Electronics', DateTime(now.year - 1, now.month, now.day + 15), 0, userId, const [], warrantyMonths: 12),
    ];

    for (final s in samples) {
      await repo.addReceipt(s);
    }
    ref.invalidate(dashboardReceiptsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Loaded ${samples.length} sample records')),
      );
    }
  }

  Future<void> _clearSampleData(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(receiptRepositoryProvider);
    final all = ref.read(dashboardReceiptsProvider).value ?? const <ReceiptModel>[];
    final sampleItems = all.where((r) => r.id.startsWith('SAMPLE-')).toList();
    for (final s in sampleItems) {
      await repo.deleteReceipt(s.id);
    }
    ref.invalidate(dashboardReceiptsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cleared ${sampleItems.length} sample records')),
      );
    }
  }

  ReceiptModel _sampleReceipt(
    String id,
    String merchant,
    String category,
    DateTime date,
    double total,
    String userId,
    List<ProductModel> products, {
    int? warrantyMonths,
  }) {
    return ReceiptModel(
      id: id,
      merchant: merchant,
      category: category,
      purchaseDate: date,
      currency: AppConstants.currencyRupee,
      subtotal: total,
      tax: 0,
      totalAmount: total,
      paymentMethod: 'UPI',
      invoiceNumber: 'SAMPLE',
      products: products,
      warrantyMonths: warrantyMonths,
      createdAt: date,
      updatedAt: date,
      userId: userId,
    );
  }
}

// ── Widgets ───────────────────────────────────────────────────────────────────

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Color textSec;

  const _SettingsSection({required this.title, required this.children, required this.textSec});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: spaceXs, bottom: spaceSm),
          child: Text(title,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700, color: textSec, letterSpacing: 0.3))),
        ...children,
      ]);
  }
}

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool isDark;
  final Color cardBg;
  final Color textPrimary;
  final Color textSec;

  const _ToggleTile({
    required this.icon,
    required this.label,
    required this.sub,
    required this.value,
    required this.onChanged,
    required this.isDark,
    required this.cardBg,
    required this.textPrimary,
    required this.textSec,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: spaceSm),
      padding: const EdgeInsets.symmetric(horizontal: spaceMd, vertical: spaceMd),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.outlineDark : AppColors.outlineLight)),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: AppColors.primary, size: 18)),
          const SizedBox(width: spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: textPrimary)),
                Text(sub, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textSec)),
              ])),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.primary),
        ]));
  }
}

class _NavTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sub;
  final bool isDark;
  final Color cardBg;
  final Color textPrimary;
  final Color textSec;
  final VoidCallback onTap;

  const _NavTile({
    required this.icon,
    required this.label,
    required this.sub,
    required this.isDark,
    required this.cardBg,
    required this.textPrimary,
    required this.textSec,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: spaceSm),
        padding: const EdgeInsets.symmetric(horizontal: spaceMd, vertical: spaceMd),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? AppColors.outlineDark : AppColors.outlineLight)),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: AppColors.primary, size: 18)),
            const SizedBox(width: spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: textPrimary)),
                  Text(sub, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textSec)),
                ])),
            Icon(Icons.chevron_right_rounded, color: textSec, size: 20),
          ])));
  }
}
