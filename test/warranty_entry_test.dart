import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:receiptvault_flutter/features/home/presentation/dashboard_controller.dart';
import 'package:receiptvault_flutter/features/receipt/domain/receipt_model.dart';
import 'package:receiptvault_flutter/features/receipt/presentation/receipt_preview_screen.dart';
import 'package:receiptvault_flutter/features/warranty/presentation/warranty_screen.dart';
import 'package:receiptvault_flutter/widgets/receipt_ui.dart';

void main() {
  group('Warranty-only entry', () {
    test('has warrantyMonths set and no total', () {
      final now = DateTime(2026, 1, 15);
      final entry = ReceiptModel(
        id: 'w_1',
        merchant: 'Sony WH-1000XM5',
        category: 'Electronics',
        purchaseDate: now,
        currency: '₹',
        subtotal: 0.0,
        tax: 0.0,
        totalAmount: 0.0,
        paymentMethod: 'Other',
        invoiceNumber: 'WAR-123456',
        products: const [],
        ocrText: 'WARRANTY_CARD',
        warrantyMonths: 24,
        createdAt: now,
        updatedAt: now,
        userId: 'u1',
      );
      expect(entry.warrantyMonths, equals(24));
      expect(entry.totalAmount, equals(0.0));
      expect(entry.ocrText, equals('WARRANTY_CARD'));
    });

    test('warrantyExpiry calculates 12 months and 36 months accurately', () {
      final base = DateTime(2026, 3, 10);
      final r12 = ReceiptModel(
        id: 'w_12',
        merchant: 'Item 12',
        category: 'Electronics',
        purchaseDate: base,
        currency: '₹',
        subtotal: 0,
        tax: 0,
        totalAmount: 0,
        paymentMethod: 'Other',
        invoiceNumber: 'WAR-1',
        products: const [],
        ocrText: 'WARRANTY_CARD',
        warrantyMonths: 12,
        createdAt: base,
        updatedAt: base,
        userId: 'u1',
      );
      final r36 = r12.copyWith(warrantyMonths: 36);

      expect(warrantyExpiry(r12), equals(DateTime(2027, 3, 10)));
      expect(warrantyExpiry(r36), equals(DateTime(2029, 3, 10)));
    });
  });

  group('OCR warranty keyword detection', () {
    test('WARRANTY CARD 12 MONTHS triggers warranty mode', () {
      expect(ReceiptPreviewScreen.looksLikeWarrantyCard('WARRANTY CARD 12 MONTHS'), isTrue);
    });

    test('normal bill stays in bill mode', () {
      expect(
        ReceiptPreviewScreen.looksLikeWarrantyCard('COFFEE SHOP\nLatte 120.00\nTOTAL 120.00'),
        isFalse,
      );
    });
  });

  group('WarrantyScreen empty state', () {
    testWidgets('renders Add your first warranty button when empty', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardReceiptsProvider.overrideWith((ref) => Stream.value(const [])),
          ],
          child: const MaterialApp(home: WarrantyScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Add your first warranty'), findsOneWidget);
    });
  });
}
