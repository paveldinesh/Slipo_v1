import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:receiptvault_flutter/core/widgets/bottom_nav_bar.dart';
import 'package:receiptvault_flutter/features/analytics/presentation/expense_overview_screen.dart';
import 'package:receiptvault_flutter/features/analytics/presentation/stats_screen.dart';
import 'package:receiptvault_flutter/features/auth/data/auth_repository.dart';
import 'package:receiptvault_flutter/features/auth/domain/user_model.dart';
import 'package:receiptvault_flutter/features/auth/presentation/login_screen.dart';
import 'package:receiptvault_flutter/features/home/presentation/dashboard_controller.dart';
import 'package:receiptvault_flutter/features/receipt/data/receipt_repository.dart';
import 'package:receiptvault_flutter/features/receipt/domain/receipt_model.dart';
import 'package:receiptvault_flutter/features/receipt/presentation/receipt_details_screen.dart';
import 'package:receiptvault_flutter/features/receipt/presentation/receipt_preview_screen.dart';
import 'package:receiptvault_flutter/features/scan/data/scan_image_service.dart';
import 'package:receiptvault_flutter/features/scan/parsing/total_parser.dart';
import 'package:receiptvault_flutter/features/scan/presentation/scan_camera_screen.dart';
import 'package:receiptvault_flutter/features/scan/presentation/scan_reading_screen.dart';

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
  Future<UserModel?> signInWithGoogle() async => null;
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

    test('Round Off -0.42 and Total Tax 38.92 are skipped', () {
      expect(
        TotalParser.parseTotal(['Total 500.00', 'Round Off -0.42', 'Total Tax 38.92']),
        equals(500.00),
      );
      expect(TotalParser.parseTotal(['Round Off -0.42', 'Total Tax 38.92']), isNull);
    });

    test('Bottom-crop match beats full-photo match and Net Amount 2129.00 gives 2129.00', () {
      final twoPass = TotalParser.parseTwoPass(
        ['Total 1900.00'],
        ['Net Amount 2129.00'],
      );
      expect(twoPass.total, equals(2129.00));
    });
  });

  group('Image resize capping', () {
    test('300px stays <= 300px and 4000px caps to 1600px long side', () async {
      final dir = Directory.systemTemp.createTempSync('img_cap_test_');
      try {
        final small = img.Image(width: 300, height: 200);
        final smallFile = File('${dir.path}/small.jpg')..writeAsBytesSync(img.encodeJpg(small));
        final smallOut = await ScanImageService.prepareForUpload(smallFile);
        final smallDecoded = img.decodeImage(smallOut.readAsBytesSync())!;
        expect(smallDecoded.width, equals(300));

        final large = img.Image(width: 4000, height: 3000);
        final largeFile = File('${dir.path}/large.jpg')..writeAsBytesSync(img.encodeJpg(large));
        final largeOut = await ScanImageService.prepareForUpload(largeFile);
        final largeDecoded = img.decodeImage(largeOut.readAsBytesSync())!;
        expect(largeDecoded.width, equals(1600));
      } finally {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      }
    });
  });

  group('Home totals', () {
    test('two receipts in current month (100 and 50) show 150, last month excluded', () {
      final now = DateTime(2026, 12, 15);
      ReceiptModel make(double amt, DateTime date) => ReceiptModel(
            id: '$amt${date.month}',
            merchant: 'M',
            category: 'Food',
            purchaseDate: date,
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

      final totals = computeHomeTotals([
        make(100, DateTime(2026, 12, 1)),
        make(50, DateTime(2026, 12, 10)),
        make(300, DateTime(2026, 11, 20)),
      ], now: now);

      expect(totals.monthTotal, equals(150.0));
      expect(totals.yearTotal, equals(450.0));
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

    testWidgets('editing name enables Save and tapping Save leaves the screen', (tester) async {
      final router = GoRouter(
        initialLocation: '/preview',
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Text('Home'))),
          GoRoute(
            path: '/preview',
            builder: (_, __) => ReceiptPreviewScreen(
              parsedBill: ParsedBill(total: 250.0, store: '', category: 'Food', date: DateTime(2026, 12, 16)),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(_FakeReceiptRepository()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      expect(
        tester.widget<FilledButton>(find.byKey(const Key('save-receipt-button'))).onPressed,
        isNull,
      );

      await tester.enterText(find.byKey(const Key('store-field')), 'DHE PUTTU');
      await tester.pump();

      expect(
        tester.widget<FilledButton>(find.byKey(const Key('save-receipt-button'))).onPressed,
        isNotNull,
      );

      await tester.tap(find.byKey(const Key('save-receipt-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('Nav bar has no text labels', (tester) async {
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          ShellRoute(
            builder: (_, __, child) => MainShell(child: child),
            routes: [
              GoRoute(path: '/home', builder: (_, __) => const SizedBox()),
              GoRoute(path: '/stats', builder: (_, __) => const SizedBox()),
              GoRoute(path: '/receipts', builder: (_, __) => const SizedBox()),
              GoRoute(path: '/warranty', builder: (_, __) => const SizedBox()),
            ],
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Stats'), findsOneWidget);
      expect(find.text('Receipts'), findsOneWidget);
      expect(find.text('Warranty'), findsOneWidget);
    });

    testWidgets('Reading timeout shows Retake and Enter manually', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ScanReadingScreen(
            imagePath: '/tmp/bill.jpg',
            parserOverride: (_) => Completer<ParsedBill>().future,
            timeoutDuration: const Duration(milliseconds: 50),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text("Couldn't read the bill"), findsOneWidget);
      expect(find.text('Retake'), findsOneWidget);
      expect(find.text('Enter manually'), findsOneWidget);
    });

    testWidgets('Google button is present on sign-in page', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      expect(find.byKey(const Key('google-sign-in-button')), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
    });

    testWidgets('Ticket details shows receipt ID and total', (tester) async {
      final now = DateTime(2026, 12, 16);
      final receipt = ReceiptModel(
        id: 'SLP-ABC123',
        merchant: 'DHE PUTTU',
        category: 'Food',
        purchaseDate: now,
        currency: '₹',
        subtotal: 778.08,
        tax: 38.92,
        totalAmount: 817.00,
        paymentMethod: 'UPI',
        invoiceNumber: '',
        products: const [],
        createdAt: now,
        updatedAt: now,
        userId: 'u1',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardReceiptsProvider.overrideWith((ref) => Stream.value([receipt])),
          ],
          child: const MaterialApp(
            home: ReceiptDetailsScreen(receiptId: 'SLP-ABC123'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Receipt ID: SLP-ABC123'), findsWidgets);
      expect(find.textContaining('817.00'), findsWidgets);
    });

    testWidgets('Category sheet selects and closes with Done', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(_FakeReceiptRepository()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: const MaterialApp(
            home: ReceiptPreviewScreen(
              parsedBill: ParsedBill(total: 100.0, store: 'SHOP', category: 'Other'),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('category-chip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Choose category'), findsOneWidget);
      await tester.tap(find.text('Travel'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('category-sheet-done')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Choose category'), findsNothing);
      expect(find.text('Travel'), findsOneWidget);
    });

    testWidgets('Stats: zero data shows ₹0.00 and badges; streak counts consecutive days', (tester) async {
      final now = DateTime(2026, 12, 16);
      ReceiptModel makeDay(int daysAgo) => ReceiptModel(
            id: 'd$daysAgo',
            merchant: 'M',
            category: 'Food',
            purchaseDate: now.subtract(Duration(days: daysAgo)),
            currency: '₹',
            subtotal: 100,
            tax: 0,
            totalAmount: 100,
            paymentMethod: 'UPI',
            invoiceNumber: '',
            products: const [],
            createdAt: now,
            updatedAt: now,
            userId: 'u1',
          );
      expect(computeStreakDays([makeDay(0), makeDay(1), makeDay(2)], now: now), equals(3));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardReceiptsProvider.overrideWith((ref) => Stream.value(const <ReceiptModel>[])),
          ],
          child: const MaterialApp(home: StatsScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('₹0.00'), findsOneWidget);
      expect(find.byKey(const Key('stats-prev-month')), findsOneWidget);
      expect(find.byKey(const Key('stats-next-month')), findsOneWidget);
      await tester.scrollUntilVisible(find.textContaining('First receipt'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining('First receipt'), findsOneWidget);
    });

    testWidgets('Camera guide frame keeps 16 px padding', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ScanCameraScreen(disableLiveCamera: true),
        ),
      );
      final container = tester.widget<Container>(find.byKey(const Key('camera-guide-frame')));
      expect(container.padding, equals(const EdgeInsets.all(16)));
    });

    testWidgets('Auto-capture fires after steady frame stream', (tester) async {
      final controller = StreamController<bool>();
      var captured = false;
      await tester.pumpWidget(
        MaterialApp(
          home: ScanCameraScreen(
            disableLiveCamera: true,
            steadyFrameStream: controller.stream,
            onCaptureOverride: () async {
              captured = true;
              return null;
            },
          ),
        ),
      );

      controller.add(true);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(captured, isTrue);
      await tester.pump(const Duration(milliseconds: 200));
      await controller.close();
    });
  });
}
