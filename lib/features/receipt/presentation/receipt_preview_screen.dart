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
  DateTime _selectedDate = DateTime.now();
  bool _hasConfirmedDate = false;
  late String _category;
  bool _saveAsWarranty = false;
  bool _isSaving = false;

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
      } else {
        _selectedDate = DateTime.now();
        _hasConfirmedDate = true;
        _dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(_selectedDate));
      }
    }

    _totalCtrl.addListener(_onFieldChanged);
    _storeCtrl.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  bool get _canSave {
    if (_isSaving) return false;
    final storeOk = _storeCtrl.text.trim().isNotEmpty;
    if (!storeOk) return false;
    if (_saveAsWarranty) return true;
    final total = double.tryParse(_totalCtrl.text.trim());
    return total != null && total > 0;
  }

  @override
  void dispose() {
    _totalCtrl.removeListener(_onFieldChanged);
    _storeCtrl.removeListener(_onFieldChanged);
    _totalCtrl.dispose();
    _storeCtrl.dispose();
    _dateCtrl.dispose();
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

  Future<void> _pickCategory() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final cat in TotalParser.categories)
              ListTile(
                title: Text(cat),
                trailing: cat == _category ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () => Navigator.of(ctx).pop(cat),
              ),
          ],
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
      final total = _saveAsWarranty ? 0.0 : (rawTotal ?? 0.0);
      final store = _storeCtrl.text.trim().isNotEmpty ? _storeCtrl.text.trim() : 'Unknown Store';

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
        warrantyMonths: _saveAsWarranty ? (widget.parsedBill?.warrantyMonths ?? 12) : null,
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
          warrantyMonths: _saveAsWarranty ? (widget.existingReceipt!.warrantyMonths ?? 12) : null,
          updatedAt: now,
        );
        await repo.updateReceipt(updated);
      } else {
        await repo.addReceipt(receipt);
      }
      ref.invalidate(dashboardReceiptsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Receipt saved'),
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

    final bill = widget.parsedBill;
    final totalMissing = !_saveAsWarranty && !widget.isManualEntry && _totalCtrl.text.trim().isEmpty;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textPrimary),
          onPressed: () => context.pop(),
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
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              key: const Key('save-receipt-button'),
              onPressed: _canSave ? _saveReceipt : null,
              child: const Text('Save receipt'),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Photo Thumbnail (tappable for full-bill zoom) ────────────
            if (widget.imagePath != null && widget.imagePath!.isNotEmpty) ...[
              GestureDetector(
                key: const Key('bill-thumbnail'),
                onTap: _openFullImageViewer,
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
                      File(widget.imagePath!),
                      fit: BoxFit.cover,
                      cacheWidth: 300,
                      errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.receipt_long_outlined)),
                    ),
                  ),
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

            // ── Ticket Card ──────────────────────────────────────────────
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
                  // Hero: TOTAL (largest text on screen)
                  if (!_saveAsWarranty) ...[
                    Text(
                      'TOTAL',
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
                    Divider(color: border),
                    const SizedBox(height: spaceSm),
                  ],

                  // Store
                  TextFormField(
                    key: const Key('store-field'),
                    controller: _storeCtrl,
                    textInputAction: TextInputAction.next,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                    decoration: const InputDecoration(
                      labelText: 'Store',
                      hintText: 'Store name',
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: spaceSm),

                  // Date
                  TextFormField(
                    key: const Key('date-field'),
                    controller: _dateCtrl,
                    readOnly: true,
                    onTap: _pickDate,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Date',
                      hintText: _hasConfirmedDate ? null : 'Tap to confirm date',
                      border: InputBorder.none,
                      isDense: true,
                      suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: spaceSm),

                  // Category chip (tap to change)
                  ActionChip(
                    key: const Key('category-chip'),
                    avatar: const Icon(Icons.category_outlined, size: 16, color: AppColors.primary),
                    label: Text(_category),
                    onPressed: _pickCategory,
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
