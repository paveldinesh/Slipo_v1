import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';
import '../../auth/data/auth_repository.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/product_model.dart';
import '../../receipt/domain/receipt_model.dart';
import '../data/scan_service.dart';
import '../domain/scan_models.dart';

class ScanResultScreen extends ConsumerStatefulWidget {
  final List<ScanResult> pages;

  const ScanResultScreen({
    super.key,
    required this.pages,
  });

  @override
  ConsumerState<ScanResultScreen> createState() => _ScanResultScreenState();
}

class _ScanResultScreenState extends ConsumerState<ScanResultScreen> {
  late ScanResult _merged;
  late TextEditingController _merchantCtrl;
  late TextEditingController _totalCtrl;
  late TextEditingController _taxCtrl;
  late TextEditingController _dateCtrl;
  late List<ScanItem> _items;
  DateTime _purchaseDate = DateTime.now();
  bool _saveAsWarranty = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _merged = ScanChecks.mergePages(widget.pages);
    _items = List<ScanItem>.from(_merged.items);
    _saveAsWarranty = _merged.isWarranty;

    _merchantCtrl = TextEditingController(text: _merged.merchant ?? '');
    _totalCtrl = TextEditingController(
      text: _merged.totalAmount != null && _merged.totalAmount! > 0
          ? _merged.totalAmount!.toStringAsFixed(2)
          : '',
    );
    _taxCtrl = TextEditingController(
      text: _merged.tax != null ? _merged.tax!.toStringAsFixed(2) : '',
    );

    final parsedDate = _merged.date != null ? DateTime.tryParse(_merged.date!) : null;
    if (parsedDate != null) {
      _purchaseDate = parsedDate;
    }
    _dateCtrl = TextEditingController(
      text: parsedDate != null ? DateFormat('yyyy-MM-dd').format(parsedDate) : '',
    );
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    _totalCtrl.dispose();
    _taxCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  void _openFullImageViewer(int initialIndex) {
    final paths = _merged.imagePaths;
    if (paths.isEmpty) return;
    final controller = PageController(initialPage: initialIndex);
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
            title: Text(paths.length > 1 ? 'Page ${initialIndex + 1}/${paths.length}' : 'Full Bill'),
          ),
          body: PageView.builder(
            controller: controller,
            itemCount: paths.length,
            itemBuilder: (_, idx) => InteractiveViewer(
              minScale: 0.5,
              maxScale: 5.0,
              child: Center(child: Image.file(File(paths[idx]), fit: BoxFit.contain)),
            ),
          ),
        ),
      ),
    ).then((_) => controller.dispose());
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() {
        _purchaseDate = picked;
        _dateCtrl.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _saveReceipt() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final repo = ref.read(receiptRepositoryProvider);
      final userId = ref.read(authRepositoryProvider).currentUser?.uid ?? AppConstants.mockUserId;
      final now = DateTime.now();
      final id = now.millisecondsSinceEpoch.toString();

      final rawTotal = double.tryParse(_totalCtrl.text.trim());
      final total = _saveAsWarranty ? 0.0 : (rawTotal ?? 0.0);
      final tax = double.tryParse(_taxCtrl.text.trim()) ?? 0.0;
      final subtotal = total > tax ? total - tax : 0.0;
      final merchant = _merchantCtrl.text.trim().isNotEmpty
          ? _merchantCtrl.text.trim()
          : (_merged.isOfflineDraft ? 'Pending Scan' : 'Scanned Receipt');

      final receipt = ReceiptModel(
        id: id,
        merchant: merchant,
        category: _saveAsWarranty ? 'Electronics' : (_merged.billType == 'restaurant' ? 'Food' : 'Other'),
        purchaseDate: _purchaseDate,
        currency: AppConstants.currencyRupee,
        subtotal: subtotal,
        tax: tax,
        totalAmount: total,
        paymentMethod: _merged.billType == 'upi' ? 'UPI' : 'Cash',
        invoiceNumber: _merged.billNo ?? '',
        products: _items
            .map((i) => ProductModel(name: i.name, quantity: i.quantity, price: i.amount ?? 0.0))
            .toList(),
        warrantyMonths: _saveAsWarranty ? (_merged.warrantyMonths ?? 12) : null,
        createdAt: now,
        updatedAt: now,
        userId: userId,
      );

      await repo.addReceipt(receipt);
      if (_merged.isOfflineDraft && _merged.imagePaths.isNotEmpty) {
        await PendingDraftStore.saveDraft(
          receiptId: id,
          imagePaths: _merged.imagePaths,
          userId: userId,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_merged.isOfflineDraft ? 'Saved as pending draft' : 'Receipt saved'),
          backgroundColor: AppColors.success,
        ),
      );
      context.go('/home');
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

    final totalMissing = !_saveAsWarranty && ScanChecks.isTotalMissing(_merged) && _totalCtrl.text.trim().isEmpty;
    final itemsMismatch = ScanChecks.hasItemsCountMismatch(_merged);
    final wordsMismatch = ScanChecks.hasAmountInWordsMismatch(_merged);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(widget.pages);
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: textPrimary),
            onPressed: () => context.pop(widget.pages),
          ),
          title: Text('Review Ticket', style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold)),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(spaceLg, spaceSm, spaceLg, spaceMd),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('result-add-page'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => context.pop(widget.pages),
                    child: const Text('Add another page'),
                  ),
                ),
                const SizedBox(width: spaceMd),
                Expanded(
                  child: FilledButton(
                    key: const Key('result-save'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: _isSaving ? null : _saveReceipt,
                    child: Text(_merged.isOfflineDraft ? 'Done' : 'Save receipt'),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Offline Draft Banner ───────────────────────────────────
              if (_merged.isOfflineDraft) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(spaceMd),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.warningBorder),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.cloud_off_rounded, color: AppColors.warning, size: 18),
                      SizedBox(width: spaceSm),
                      Expanded(
                        child: Text(
                          'Saved as draft, will read when online',
                          style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: spaceMd),
              ],

              // ── Warranty Prompt ────────────────────────────────────────
              if (_merged.isWarranty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(spaceMd),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                  ),
                  child: Row(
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
                          child: const Text('Keep as receipt'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: spaceMd),
              ],

              // ── Tappable Bill Photo Thumbnail ──────────────────────────
              if (_merged.imagePaths.isNotEmpty) ...[
                GestureDetector(
                  key: const Key('bill-thumbnail'),
                  onTap: () => _openFullImageViewer(0),
                  child: Container(
                    height: 110,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.file(
                        File(_merged.imagePaths.first),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.receipt_long_outlined)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: spaceMd),
              ],

              // ── Ticket Card ────────────────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(spaceLg),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Merchant Title
                    TextFormField(
                      key: const Key('merchant-field'),
                      controller: _merchantCtrl,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                      decoration: const InputDecoration(
                        hintText: 'Merchant name',
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                    Divider(color: border),
                    const SizedBox(height: spaceSm),

                    // Items List (biggest section)
                    Text(
                      'Items (${_items.length})',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: textSec,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: spaceSm),
                    if (_items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: spaceMd),
                        child: Text(
                          'No items listed',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textSec),
                        ),
                      )
                    else
                      ..._items.map((item) {
                        final amtStr = item.amount != null
                            ? '${AppConstants.currencyRupee}${item.amount!.toStringAsFixed(2)}'
                            : '—';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.name,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textPrimary),
                                ),
                              ),
                              if (item.needsCheck)
                                const Padding(
                                  padding: EdgeInsets.only(right: 6),
                                  child: Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.warning),
                                ),
                              Text(
                                amtStr,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: textPrimary,
                                    ),
                              ),
                            ],
                          ),
                        );
                      }),

                    if (itemsMismatch) ...[
                      const SizedBox(height: spaceSm),
                      const Text(
                        ScanChecks.itemsMissingMessage,
                        style: TextStyle(color: AppColors.warning, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],

                    const SizedBox(height: spaceMd),
                    Divider(color: border),
                    const SizedBox(height: spaceSm),

                    // Total (largest number)
                    if (!_saveAsWarranty) ...[
                      Text(
                        'Total',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: textSec),
                      ),
                      TextFormField(
                        key: const Key('total-amount-field'),
                        controller: _totalCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                        decoration: InputDecoration(
                          hintText: totalMissing ? ScanChecks.totalMissingMessage : '0.00',
                          hintStyle: totalMissing
                              ? const TextStyle(color: AppColors.warning, fontSize: 13)
                              : null,
                          border: InputBorder.none,
                        ),
                      ),
                      if (wordsMismatch)
                        const Text(
                          ScanChecks.checkTotalMessage,
                          style: TextStyle(color: AppColors.warning, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      const SizedBox(height: spaceSm),
                    ],

                    // Small rows: Tax + Date (or Warranty duration)
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            key: const Key('tax-field'),
                            controller: _taxCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textPrimary),
                            decoration: const InputDecoration(
                              labelText: 'Tax (CGST+SGST)',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: spaceMd),
                        Expanded(
                          child: TextFormField(
                            key: const Key('date-field'),
                            controller: _dateCtrl,
                            readOnly: true,
                            onTap: _pickDate,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textPrimary),
                            decoration: const InputDecoration(
                              labelText: 'Date',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

