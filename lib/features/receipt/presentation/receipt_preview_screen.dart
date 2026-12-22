import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';
import '../../auth/data/auth_repository.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../scan/parsing/total_parser.dart';

class ReceiptPreviewScreen extends ConsumerStatefulWidget {
  final String? imagePath;
  final ParsedBill? parsedBill;
  final bool isManualEntry;
  final ReceiptModel? existingReceipt;

  const ReceiptPreviewScreen({
    super.key,
    this.imagePath,
    this.parsedBill,
    this.isManualEntry = false,
    this.existingReceipt,
  });

  @override
  ConsumerState<ReceiptPreviewScreen> createState() => _ReceiptPreviewScreenState();
}

class _ReceiptPreviewScreenState extends ConsumerState<ReceiptPreviewScreen> {
  late TextEditingController _totalCtrl;
  late TextEditingController _storeCtrl;
  late TextEditingController _dateCtrl;
  late TextEditingController _warrantyMonthsCtrl;
  late TextEditingController _expiryDateCtrl;
  DateTime _selectedDate = DateTime.now();
  DateTime _expiryDate = DateTime.now();
  bool _hasConfirmedDate = false;
  late String _category;
  bool _saveAsWarranty = false;
  bool _isSaving = false;
  int _quarterTurns = 0;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingReceipt;
    final bill = widget.parsedBill;

    if (existing != null) {
      _totalCtrl = TextEditingController(
        text: existing.totalAmount > 0 ? existing.totalAmount.toStringAsFixed(2) : '',
      );
      _storeCtrl = TextEditingController(text: existing.merchant);
      _category = TotalParser.categories.contains(existing.category) ? existing.category : 'Other';
      _selectedDate = existing.purchaseDate;
      _hasConfirmedDate = true;
      _dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(_selectedDate));
      _saveAsWarranty = (existing.warrantyMonths ?? 0) > 0 && existing.totalAmount <= 0;
    } else {
      _totalCtrl = TextEditingController(
        text: (bill?.total != null && bill!.total! > 0) ? bill.total!.toStringAsFixed(2) : '',
      );
      _storeCtrl = TextEditingController(text: bill?.store ?? '');
      _category = TotalParser.categories.contains(bill?.category) ? bill!.category : 'Other';

      if (bill?.date != null) {
        _selectedDate = bill!.date!;
        _hasConfirmedDate = true;
        _dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(_selectedDate));
      } else if (widget.isManualEntry) {
        _selectedDate = DateTime.now();
        _hasConfirmedDate = true;
        _dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(_selectedDate));
      } else {
        _selectedDate = DateTime.now();
        _hasConfirmedDate = false;
        _dateCtrl = TextEditingController();
      }
    }

    final initialMonths = existing?.warrantyMonths ?? bill?.warrantyMonths ?? 12;
    _warrantyMonthsCtrl = TextEditingController(text: initialMonths.toString());
    _expiryDate = DateTime(_selectedDate.year, _selectedDate.month + initialMonths, _selectedDate.day);
    _expiryDateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(_expiryDate));

    _totalCtrl.addListener(_onFieldChanged);
    _storeCtrl.addListener(_onFieldChanged);
  }

  void _syncExpiryFromMonths() {
    final months = int.tryParse(_warrantyMonthsCtrl.text.trim()) ?? 0;
    if (months > 0) {
      _expiryDate = DateTime(_selectedDate.year, _selectedDate.month + months, _selectedDate.day);
      _expiryDateCtrl.text = DateFormat('dd/MM/yyyy').format(_expiryDate);
    }
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2050),
    );
    if (picked != null && mounted) {
      setState(() {
        _expiryDate = picked;
        _expiryDateCtrl.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  bool get _canSave {
    if (_isSaving) return false;
    final hasStore = _storeCtrl.text.trim().isNotEmpty;
    final hasTotal = _saveAsWarranty || (double.tryParse(_totalCtrl.text.trim()) ?? 0) > 0;
    return hasStore && hasTotal && _hasConfirmedDate;
  }

  String? get _saveDisabledHint {
    if (_storeCtrl.text.trim().isEmpty) return 'Enter a store name to save';
    if (!_saveAsWarranty && (double.tryParse(_totalCtrl.text.trim()) ?? 0) <= 0) {
      return 'Add total amount to save';
    }
    if (!_hasConfirmedDate) return 'Add date to save';
    return null;
  }

  @override
  void dispose() {
    _totalCtrl.removeListener(_onFieldChanged);
    _storeCtrl.removeListener(_onFieldChanged);
    _totalCtrl.dispose();
    _storeCtrl.dispose();
    _dateCtrl.dispose();
    _warrantyMonthsCtrl.dispose();
    _expiryDateCtrl.dispose();
    super.dispose();
  }

  void _openFullImageViewer() {
    final path = widget.imagePath;
    if (path == null || path.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            leading: IconButton(
              key: const Key('close-bill-viewer'),
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            title: const Text('Full Bill'),
          ),
          body: InteractiveViewer(
            minScale: 0.5,
            maxScale: 5.0,
            child: Center(
              child: Image.file(
                File(path),
                fit: BoxFit.contain,
                cacheWidth: 1200,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(DateTime.now().year - 10),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _hasConfirmedDate = true;
        _dateCtrl.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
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

  Future<void> _pickCategory() async {
    String temp = _category;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(spaceLg, spaceSm, spaceLg, spaceMd),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: spaceMd),
                    decoration: BoxDecoration(
                      color: AppColors.outlineLight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Choose category',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: spaceMd),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.8,
                  ),
                  itemCount: TotalParser.categories.length,
                  itemBuilder: (_, idx) {
                    final cat = TotalParser.categories[idx];
                    final selected = cat == temp;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setSheetState(() => temp = cat),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? AppColors.primary : AppColors.outlineLight,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(_categoryIcon(cat), size: 18, color: selected ? AppColors.primary : null),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cat,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (selected) const Icon(Icons.check, size: 16, color: AppColors.primary),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: spaceMd),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    key: const Key('category-sheet-done'),
                    onPressed: () => Navigator.of(ctx).pop(temp),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _category = chosen);
    }
  }

  Future<void> _saveReceipt() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final repo = ref.read(receiptRepositoryProvider);
      final userId = ref.read(authRepositoryProvider).currentUser?.uid ?? AppConstants.mockUserId;
      final now = DateTime.now();
      final rawTotal = double.tryParse(_totalCtrl.text.trim());
      final total = rawTotal ?? 0.0;
      final store = _storeCtrl.text.trim().isNotEmpty ? _storeCtrl.text.trim() : 'Unknown Store';
      final parsedMonths = int.tryParse(_warrantyMonthsCtrl.text.trim());
      final warrantyMonths = _saveAsWarranty ? (parsedMonths != null && parsedMonths > 0 ? parsedMonths : 12) : null;

      final tax = widget.parsedBill?.tax ?? 0.0;
      final shortId = 'SLP-${now.millisecondsSinceEpoch.toRadixString(36).toUpperCase().padLeft(6, '0').substring(0, 6)}';

      final receipt = ReceiptModel(
        id: shortId,
        merchant: store,
        category: _saveAsWarranty ? 'Electronics' : _category,
        purchaseDate: _hasConfirmedDate ? _selectedDate : now,
        currency: AppConstants.currencyRupee,
        subtotal: total > tax ? total - tax : total,
        tax: tax,
        totalAmount: total,
        paymentMethod: 'UPI',
        invoiceNumber: '',
        products: const [],
        imageUrl: widget.imagePath,
        warrantyMonths: warrantyMonths,
        createdAt: now,
        updatedAt: now,
        userId: userId,
      );

      if (widget.existingReceipt != null) {
        final updated = widget.existingReceipt!.copyWith(
          merchant: store,
          category: _saveAsWarranty ? 'Electronics' : _category,
          purchaseDate: _hasConfirmedDate ? _selectedDate : now,
          subtotal: total,
          totalAmount: total,
          imageUrl: widget.imagePath ?? widget.existingReceipt!.imageUrl,
          warrantyMonths: warrantyMonths,
          updatedAt: now,
        );
        await repo.updateReceipt(updated);
      } else {
        await repo.addReceipt(receipt);
      }
      ref.invalidate(dashboardReceiptsProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.go('/home');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Receipt saved'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final border = isDark ? AppColors.outlineDark : AppColors.outlineLight;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    final bill = widget.parsedBill;
    final totalMissing = !_saveAsWarranty && !widget.isManualEntry && _totalCtrl.text.trim().isEmpty;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: spaceMd),
          child: Center(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => context.pop(),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceVariantDark : AppColors.softLightFill,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_back_ios_new_rounded, color: textPrimary, size: 17),
              ),
            ),
          ),
        ),
        title: Text(
          widget.isManualEntry ? 'Manual Entry' : 'Review Receipt',
          style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(spaceLg, spaceSm, spaceLg, spaceMd),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_canSave && _saveDisabledHint != null) ...[
                Text(
                  _saveDisabledHint!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textSec),
                ),
                const SizedBox(height: 6),
              ],
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  key: const Key('save-receipt-button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _canSave ? _saveReceipt : null,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 20),
                  label: const Text('Save receipt', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(spaceLg, spaceSm, spaceLg, spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Photo Preview (Dark Rounded Container) ───────────────────
            if (widget.imagePath != null && widget.imagePath!.isNotEmpty) ...[
              Container(
                height: 320,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.heroDark,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        key: const Key('bill-thumbnail'),
                        onTap: _openFullImageViewer,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Center(
                            child: RotatedBox(
                              quarterTurns: _quarterTurns,
                              child: Image.file(
                                File(widget.imagePath!),
                                fit: BoxFit.contain,
                                cacheWidth: 500,
                                errorBuilder: (_, __, ___) => const Center(
                                  child: Icon(Icons.receipt_long_outlined, color: Colors.white54, size: 42),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: spaceMd,
                      top: 0,
                      bottom: 0,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _openFullImageViewer,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.crop_rounded, color: Colors.white, size: 18),
                            ),
                          ),
                          const SizedBox(height: spaceSm),
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.rotate_right_rounded, color: Colors.white, size: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: spaceMd),
            ],

            // ── Warranty Prompt ──────────────────────────────────────────
            if (bill != null && bill.hasWarrantySignal) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(spaceMd),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This looks like a warranty card. Save as warranty?',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : AppColors.obsidianBlack,
                          ),
                    ),
                    const SizedBox(height: spaceSm),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () => setState(() => _saveAsWarranty = true),
                            child: const Text('Save as warranty'),
                          ),
                        ),
                        const SizedBox(width: spaceSm),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _saveAsWarranty = false),
                            child: const Text('Keep as bill'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: spaceMd),
            ],

            // ── Ticket Card ──────────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(spaceMd),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Hero: Total amount (mint-tinted container)
                  if (!_saveAsWarranty) ...[
                    Container(
                      padding: const EdgeInsets.all(spaceMd),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceVariantDark : AppColors.softLightFill,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total amount',
                                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: textSec),
                                ),
                                TextFormField(
                                  key: const Key('total-amount-field'),
                                  controller: _totalCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                                  ],
                                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: textPrimary,
                                      ),
                                  decoration: InputDecoration(
                                    prefixText: '${AppConstants.currencyRupee} ',
                                    hintText: '0.00',
                                    helperText: totalMissing
                                        ? 'Total not found, scan the bottom of the bill'
                                        : null,
                                    helperStyle: const TextStyle(color: AppColors.warning),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.only(top: 4),
                                  ),
                                ),
                                if (bill?.checkTotal == true)
                                  const Text(
                                    'Check total',
                                    style: TextStyle(
                                      color: AppColors.warning,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Tooltip(
                            message: 'Scan again',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => context.push('/scan'),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: isDark ? AppColors.surfaceVariantDark : AppColors.softLightFill,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.document_scanner_outlined, color: AppColors.accent, size: 22),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: spaceMd),
                  ],

                  // Store (flattened, label above field)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _saveAsWarranty ? 'Product name' : 'Store',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: textSec),
                        ),
                        const SizedBox(height: 4),
                        TextFormField(
                          key: const Key('store-field'),
                          controller: _storeCtrl,
                          textInputAction: TextInputAction.next,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                          decoration: InputDecoration(
                            hintText: _saveAsWarranty ? 'Product name' : 'Store name',
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(color: border, height: 1),

                  // Date (flattened, label above field)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _saveAsWarranty ? 'Purchase date' : 'Date *',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: textSec),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: const Key('date-field'),
                                controller: _dateCtrl,
                                readOnly: true,
                                onTap: _pickDate,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                decoration: InputDecoration(
                                  hintText: _hasConfirmedDate ? null : 'Add date',
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: _pickDate,
                              icon: Icon(Icons.calendar_today_outlined, color: textPrimary, size: 18),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_saveAsWarranty) ...[
                    const SizedBox(height: spaceSm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: spaceSm, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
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
                            child: Icon(Icons.verified_user_outlined, color: textPrimary, size: 18),
                          ),
                          const SizedBox(width: spaceMd),
                          Expanded(
                            child: TextFormField(
                              controller: _warrantyMonthsCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              onChanged: (_) => setState(_syncExpiryFromMonths),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Warranty (months)',
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: spaceSm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: spaceSm, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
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
                            child: Icon(Icons.event_outlined, color: textPrimary, size: 18),
                          ),
                          const SizedBox(width: spaceMd),
                          Expanded(
                            child: TextFormField(
                              controller: _expiryDateCtrl,
                              readOnly: true,
                              onTap: _pickExpiryDate,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Expiry date',
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _pickExpiryDate,
                            icon: Icon(Icons.calendar_today_outlined, color: textPrimary, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: spaceSm),

                  // Items (between Total and Category)
                  Divider(color: border, height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Items', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: textSec, fontWeight: FontWeight.w600)),
                      TextButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Item editing coming soon')),
                          );
                        },
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add item'),
                      ),
                    ],
                  ),
                  if ((bill?.items ?? const []).isEmpty)
                    Text('No items found', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textSec))
                  else
                    Column(
                      children: [
                        for (final item in bill!.items)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.name, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textPrimary, fontWeight: FontWeight.w500)),
                                      if (item.quantity != null && item.rate != null)
                                        Text(
                                          '${item.quantity!.toStringAsFixed(item.quantity! % 1 == 0 ? 0 : 1)} × ₹${item.rate!.toStringAsFixed(2)}',
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: textSec),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '₹${item.amount.toStringAsFixed(2)}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textPrimary, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  Divider(color: border, height: 24),

                  // Category (plain text field style with chevron)
                  InkWell(
                    key: const Key('category-chip'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickCategory,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.surfaceVariantDark : AppColors.softLightFill,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(_categoryIcon(_category), color: textPrimary, size: 18),
                          ),
                          const SizedBox(width: spaceMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Category', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: textSec)),
                                const SizedBox(height: 2),
                                Text(
                                  _category,
                                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                        color: textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: textSec, size: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
