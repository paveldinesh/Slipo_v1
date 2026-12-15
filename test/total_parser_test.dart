import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:receiptvault_flutter/features/analytics/presentation/expense_overview_screen.dart';
import 'package:receiptvault_flutter/features/auth/data/auth_repository.dart';
import 'package:receiptvault_flutter/features/auth/domain/user_model.dart';
import 'package:receiptvault_flutter/features/receipt/data/receipt_repository.dart';
import 'package:receiptvault_flutter/features/receipt/domain/receipt_model.dart';
import 'package:receiptvault_flutter/features/receipt/presentation/receipt_preview_screen.dart';
import 'package:receiptvault_flutter/features/scan/parsing/total_parser.dart';

class _FakeReceiptRepository implements ReceiptRepository {
  @override
  Stream<List<ReceiptModel>> streamReceipts(String userId) => const Stream.empty();
  @override
  Future<void> addReceipt(ReceiptModel receipt) async {}
  @override
  Future<void> updateReceipt(ReceiptModel receipt) async {}
  @override
  Future<void> deleteReceipt(String receiptId) async {}
  @override
  Future<void> seedInitialData(String userId) async {}
}

class _FakeAuthRepository implements AuthRepository {
  @override
  Stream<UserModel?> get authStateChanges => const Stream.empty();
  @override
  Future<UserModel?> signIn(String email, String password) async => null;
  @override
  Future<UserModel?> signUp(String email, String password, String name) async => null;
  @override
  Future<void> signOut() async {}
  @override
  UserModel? get currentUser => null;
}

void main() {
  group('TotalParser (pure Dart)', () {
    test('Net Amount wins over Total: Total 778.50 then Net Amount 817.00 gives 817.00', () {
      final total = TotalParser.parseTotal([
        'Total 778.50',
        'CGST 19.46',
        'SGST 19.46',
        'Net Amount 817.00',
      ]);
      expect(total, equals(817.00));
    });

    test('Bottom-most total wins', () {
      final total = TotalParser.parseTotal([
        'Total 100.00',
        'Total 250.00',
      ]);
      expect(total, equals(250.00));
    });

    test('Grand Total 3538.00 wins over Sub Total 3389.50', () {
      final total = TotalParser.parseTotal([
        'Sub Total 3389.50',
        'CGST 84.24',
        'SGST 84.24',
        'Grand Total 3538.00',
      ]);
      expect(total, equals(3538.00));
    });

    test('VAT, discount and EUR lines are ignored', () {
      final total = TotalParser.parseTotal([
        'Total 500.00',
        'VAT Total 50.00',
        'Discount Total 20.00',
        'Total EUR 6.00',
      ]);
      expect(total, equals(500.00));
    });

    test('Split line (label on one line, amount on the next) gives the amount', () {
      final total = TotalParser.parseTotal([
        'Net Amount',
        '817.00',
      ]);
      expect(total, equals(817.00));
    });

    test('No total printed gives null, and sum of items is never used', () {
      final total = TotalParser.parseTotal([
        'COFFEE 60.00',
        'THALI 500.00',
      ]);
      expect(total, isNull);
    });

    test('Future date rejected and DD/MM/YYYY parsed', () {
      final now = DateTime(2026, 12, 15);
      expect(TotalParser.parseDate(['Dt: 01/01/2099'], now: now), isNull);
      expect(
        TotalParser.parseDate(['Dt: 03/03/2018'], now: now),
        equals(DateTime(2018, 3, 3)),
      );
    });

    test('Category: known store maps correctly; unknown store gives Other', () {
      expect(TotalParser.assignCategory('STARBUCKS COFFEE', const []), equals('Food'));
      expect(TotalParser.assignCategory('SHELL STATION', const []), equals('Travel'));
      expect(TotalParser.assignCategory('RANDOM VENDOR', const []), equals('Other'));
    });
  });

  group('Expense Overview', () {
    test('totals per category sorted highest to lowest, empty categories hidden', () {
      final month = DateTime(2026, 12, 1);
      final now = DateTime(2026, 12, 10);
      ReceiptModel make(String cat, double amt, {DateTime? date}) => ReceiptModel(
            id: '$cat$amt',
            merchant: 'M',
            category: cat,
            purchaseDate: date ?? now,
            currency: '₹',
            subtotal: amt,
            tax: 0,
            totalAmount: amt,
            paymentMethod: 'UPI',
            invoiceNumber: '',
            products: const [],
            createdAt: now,
            updatedAt: now,
            userId: 'u1',
          );

      final overview = computeMonthlyOverview([
        make('Food', 200),
        make('Travel', 800),
        make('Food', 300),
        make('Health', 0),
        make('Grocery', 1000, date: DateTime(2026, 11, 5)),
      ], month);

      expect(overview.totalSpent, equals(1300));
      expect(overview.categories.length, equals(2));
      expect(overview.categories[0].category, equals('Travel'));
      expect(overview.categories[0].amount, equals(800));
      expect(overview.categories[1].category, equals('Food'));
      expect(overview.categories[1].amount, equals(500));
    });
  });

  group('ReceiptPreviewScreen widget tests', () {
    testWidgets('total null shows "Total not found" and an empty field', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(_FakeReceiptRepository()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: const MaterialApp(
            home: ReceiptPreviewScreen(
              parsedBill: ParsedBill(
                total: null,
                store: 'DHE PUTTU',
                category: 'Food',
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('Total not found'), findsOneWidget);
      final totalField = tester.widget<TextFormField>(find.byKey(const Key('total-amount-field')));
      expect(totalField.controller?.text, isEmpty);
    });
  });
}
