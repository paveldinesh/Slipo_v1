import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../auth/data/auth_repository.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../receipt/data/receipt_repository.dart';
import '../../receipt/domain/receipt_model.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';

class AddWarrantyScreen extends ConsumerStatefulWidget {
  const AddWarrantyScreen({super.key});

  @override
  ConsumerState<AddWarrantyScreen> createState() => _AddWarrantyScreenState();
}

class _AddWarrantyScreenState extends ConsumerState<AddWarrantyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _productCtrl = TextEditingController();
  final _storeCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _customMonthsCtrl = TextEditingController();
  final _productFocus = FocusNode();

  bool _productTouched = false;
  DateTime _purchaseDate = DateTime.now();
  int _selectedDuration = 12;
  bool _isCustomDuration = false;
  String _category = 'Electronics';
  String? _imagePath;
  bool _isSaving = false;

  static const _durations = [3, 6, 12, 24, 36];
  static const _categories = ['Electronics', 'Fashion', 'Health', 'Travel', 'Food', 'Grocery', 'Other'];

  @override
  void initState() {
    super.initState();
    _productFocus.addListener(() {
      if (!_productFocus.hasFocus && !_productTouched) {
        setState(() => _productTouched = true);
        _formKey.currentState?.validate();
      }
    });
  }

  @override
  void dispose() {
    _productCtrl.dispose();
    _storeCtrl.dispose();
    _priceCtrl.dispose();
    _customMonthsCtrl.dispose();
    _productFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _purchaseDate = picked);
    }
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      setState(() => _imagePath = picked.path);
    }
  }

  Future<void> _save() async {
    setState(() => _productTouched = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final months = _isCustomDuration
        ? (int.tryParse(_customMonthsCtrl.text.trim()) ?? 12)
        : _selectedDuration;
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final userId =
        ref.read(authRepositoryProvider).currentUser?.uid ?? AppConstants.mockUserId;
    final now = DateTime.now();
    final shortId =
        'WAR-${now.millisecondsSinceEpoch.toString().substring(6)}';

    setState(() => _isSaving = true);
    try {
      final receipt = ReceiptModel(
        id: shortId,
        merchant: _productCtrl.text.trim(),
        category: _category,
        purchaseDate: _purchaseDate,
        currency: AppConstants.currencyRupee,
        subtotal: price,
        tax: 0.0,
        totalAmount: price,
        paymentMethod:
            _storeCtrl.text.trim().isNotEmpty ? _storeCtrl.text.trim() : 'Other',
        invoiceNumber: shortId,
        products: const [],
        imageUrl: _imagePath,
        ocrText: 'WARRANTY_CARD',
        warrantyMonths: months,
        createdAt: now,
        updatedAt: now,
        userId: userId,
      );
      await ref.read(receiptRepositoryProvider).addReceipt(receipt);
      ref.invalidate(dashboardReceiptsProvider);
      if (!mounted) return;
      context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save warranty: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Add Warranty')),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(spaceLg, spaceSm, spaceLg, spaceMd),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save warranty'),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(spaceLg),
        child: Form(
          key: _formKey,
          autovalidateMode: _productTouched ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Product name *', style: theme.textTheme.bodyMedium),
              const SizedBox(height: spaceXs),
              TextFormField(
                controller: _productCtrl,
                focusNode: _productFocus,
                decoration: const InputDecoration(hintText: 'e.g. Sony WH-1000XM5'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Product name is required' : null,
              ),
              const SizedBox(height: spaceMd),

              Text('Store or brand (optional)', style: theme.textTheme.bodyMedium),
              const SizedBox(height: spaceXs),
              TextFormField(
                controller: _storeCtrl,
                decoration: const InputDecoration(hintText: 'e.g. Croma / Amazon'),
              ),
              const SizedBox(height: spaceMd),

              Text('Purchase date *', style: theme.textTheme.bodyMedium),
              const SizedBox(height: spaceXs),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(suffixIcon: Icon(Icons.calendar_today_rounded, size: 18)),
                  child: Text(DateFormat('d MMM yyyy').format(_purchaseDate)),
                ),
              ),
              const SizedBox(height: spaceMd),

              Text('Warranty duration *', style: theme.textTheme.bodyMedium),
              const SizedBox(height: spaceXs),
              DropdownButtonFormField<int>(
                initialValue: _isCustomDuration ? -1 : _selectedDuration,
                items: [
                  for (final m in _durations)
                    DropdownMenuItem(value: m, child: Text('$m months')),
                  const DropdownMenuItem(value: -1, child: Text('Custom')),
                ],
                onChanged: (v) {
                  setState(() {
                    if (v == -1) {
                      _isCustomDuration = true;
                    } else if (v != null) {
                      _isCustomDuration = false;
                      _selectedDuration = v;
                    }
                  });
                },
              ),
              if (_isCustomDuration) ...[
                const SizedBox(height: spaceSm),
                TextFormField(
                  controller: _customMonthsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: 'Enter months (e.g. 18)'),
                  validator: (v) {
                    if (!_isCustomDuration) return null;
                    final n = int.tryParse(v?.trim() ?? '');
                    return (n == null || n <= 0) ? 'Enter a valid number of months' : null;
                  },
                ),
              ],
              const SizedBox(height: spaceMd),

              Text('Category', style: theme.textTheme.bodyMedium),
              const SizedBox(height: spaceXs),
              DropdownButtonFormField<String>(
                initialValue: _category,
                items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: spaceMd),

              Text('Price (optional)', style: theme.textTheme.bodyMedium),
              const SizedBox(height: spaceXs),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: '0.00'),
              ),
              const SizedBox(height: spaceMd),

              Text('Warranty card / bill photo (optional)', style: theme.textTheme.bodyMedium),
              const SizedBox(height: spaceXs),
              OutlinedButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(_imagePath == null ? 'Attach photo' : 'Change photo'),
              ),
              if (_imagePath != null) ...[
                const SizedBox(height: spaceSm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(File(_imagePath!), height: 140, width: double.infinity, fit: BoxFit.cover),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
