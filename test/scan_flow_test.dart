import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:receiptvault_flutter/core/constants/app_constants.dart';
import 'package:receiptvault_flutter/features/auth/data/auth_repository.dart';
import 'package:receiptvault_flutter/features/auth/domain/user_model.dart';
import 'package:receiptvault_flutter/features/receipt/data/receipt_repository.dart';
import 'package:receiptvault_flutter/features/receipt/domain/receipt_model.dart';
import 'package:receiptvault_flutter/features/scan/data/scan_service.dart';
import 'package:receiptvault_flutter/features/scan/domain/scan_models.dart';
import 'package:receiptvault_flutter/features/scan/presentation/scan_camera_screen.dart';
import 'package:receiptvault_flutter/features/scan/presentation/scan_reading_screen.dart';
import 'package:receiptvault_flutter/features/scan/presentation/scan_result_screen.dart';
import 'package:receiptvault_flutter/features/scan/presentation/scan_review_screen.dart';

class _FakeReceiptRepository implements ReceiptRepository {
  final List<ReceiptModel> saved = [];
  @override
  Stream<List<ReceiptModel>> streamReceipts(String userId) => const Stream.empty();
  @override
  Future<void> addReceipt(ReceiptModel receipt) async => saved.add(receipt);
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
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ScanChecks & DailyLimit (parser-free)', () {
    test('Daily limit: 101st scan returns daily limit reached message', () {
      expect(kDailyScanLimit, equals(100));
      final limit = DailyScanLimit();
      final day = DateTime.utc(2026, 12, 15, 9, 0);
      for (int i = 0; i < kDailyScanLimit; i++) {
        expect(limit.tryConsume('user_1', now: day), isNull);
      }
      expect(
        limit.tryConsume('user_1', now: day),
        equals('daily limit reached, use manual entry'),
      );
    });

    test('PendingDraftStore saves pending draft offline', () async {
      await PendingDraftStore.saveDraft(
        receiptId: 'draft_1',
        imagePaths: ['/tmp/p1.jpg'],
        userId: 'u1',
      );
      final all = await PendingDraftStore.loadAll();
      expect(all.length, equals(1));
      expect(all.first['status'], equals('pending'));
      expect(all.first['receiptId'], equals('draft_1'));
    });

    test('amount_in_words mismatch flags Check total', () {
      const result = ScanResult(
        totalAmount: 817.00,
        amountInWords: 'Five Hundred Only',
      );
      expect(ScanChecks.hasAmountInWordsMismatch(result), isTrue);
    });
  });

  group('ScanResultScreen widget tests', () {
    testWidgets('Total null shows "Total not in photo" and does not fill field', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(_FakeReceiptRepository()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: const MaterialApp(
            home: ScanResultScreen(
              pages: [
                ScanResult(
                  merchant: 'DHE PUTTU',
                  totalAmount: null,
                  items: [ScanItem(name: 'ITEM A', amount: 100.00)],
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.textContaining('Total not in photo'), findsOneWidget);
      final totalField = tester.widget<TextFormField>(find.byKey(const Key('total-amount-field')));
      expect(totalField.controller?.text, isEmpty);
    });

    testWidgets('items_printed_count mismatch shows warning', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(_FakeReceiptRepository()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: const MaterialApp(
            home: ScanResultScreen(
              pages: [
                ScanResult(
                  merchant: 'TEST SHOP',
                  totalAmount: 200.00,
                  itemsPrintedCount: 4,
                  items: [ScanItem(name: 'ITEM A', amount: 100.00)],
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text(ScanChecks.itemsMissingMessage), findsOneWidget);
    });

    testWidgets('Offline result shows draft banner and Done saves pending draft', (tester) async {
      final fakeRepo = _FakeReceiptRepository();
      final router = GoRouter(
        initialLocation: '/scan/result',
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Text('Home'))),
          GoRoute(
            path: '/scan/result',
            builder: (_, __) => const ScanResultScreen(
              pages: [
                ScanResult(
                  isOfflineDraft: true,
                  imagePaths: ['/tmp/offline_bill.jpg'],
                ),
              ],
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(fakeRepo),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      expect(find.text('Saved as draft, will read when online'), findsOneWidget);
      await tester.tap(find.byKey(const Key('result-save')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakeRepo.saved.length, equals(1));
      final drafts = await PendingDraftStore.loadAll();
      expect(drafts.length, equals(1));
      expect(drafts.first['status'], equals('pending'));
    });

    testWidgets('Hotel bill 3538.00 renders all 6 items, tax 168.48, and total', (tester) async {
      final hotelJson = {
        'bill_type': 'restaurant',
        'merchant': 'GRAND HOTEL',
        'bill_no': '1042',
        'date': '2026-12-10',
        'items': [
          {'name': 'BUTTER CHICKEN', 'quantity': 2, 'rate': 450.0, 'amount': 900.0},
          {'name': 'GARLIC NAAN', 'quantity': 6, 'rate': 90.0, 'amount': 540.0},
          {'name': 'PANEER TIKKA', 'quantity': 2, 'rate': 380.0, 'amount': 760.0},
          {'name': 'DAL MAKHANI', 'quantity': 1, 'rate': 340.0, 'amount': 340.0},
          {'name': 'JEERA RICE', 'quantity': 2, 'rate': 220.0, 'amount': 440.0},
          {'name': 'FRESH LIME SODA', 'quantity': 3, 'rate': 129.84, 'amount': 389.52},
        ],
        'tax': 168.48,
        'round_off': 0.0,
        'total_amount': 3538.00,
        'items_printed_count': 6,
      };
      final parsed = ScanResult.fromJson(hotelJson);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(_FakeReceiptRepository()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: MaterialApp(home: ScanResultScreen(pages: [parsed])),
        ),
      );

      expect(find.text('BUTTER CHICKEN'), findsOneWidget);
      expect(find.text('GARLIC NAAN'), findsOneWidget);
      expect(find.text('PANEER TIKKA'), findsOneWidget);
      expect(find.text('DAL MAKHANI'), findsOneWidget);
      expect(find.text('JEERA RICE'), findsOneWidget);
      expect(find.text('FRESH LIME SODA'), findsOneWidget);

      final totalField = tester.widget<TextFormField>(find.byKey(const Key('total-amount-field')));
      expect(totalField.controller?.text, equals('3538.00'));
      final taxField = tester.widget<TextFormField>(find.byKey(const Key('tax-field')));
      expect(taxField.controller?.text, equals('168.48'));
    });
  });

  group('Camera, Review, and Reading widget tests', () {
    testWidgets('Camera shutter is disabled while capturing', (tester) async {
      final completer = Completer<String?>();
      await tester.pumpWidget(
        MaterialApp(
          home: ScanCameraScreen(
            disableLiveCamera: true,
            onCaptureOverride: () => completer.future,
          ),
        ),
      );

      final shutterFinder = find.byKey(const Key('camera-shutter'));
      expect(tester.widget<ElevatedButton>(shutterFinder).onPressed, isNotNull);

      await tester.tap(shutterFinder);
      await tester.pump();

      expect(tester.widget<ElevatedButton>(shutterFinder).onPressed, isNull);
      completer.complete(null);
      await tester.pump();
      expect(tester.widget<ElevatedButton>(shutterFinder).onPressed, isNotNull);
    });

    testWidgets('Back from camera with pages shows Discard N pages prompt', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ScanCameraScreen(
            disableLiveCamera: true,
            initialPages: [
              ScanResult(merchant: 'A'),
              ScanResult(merchant: 'B'),
            ],
          ),
        ),
      );

      expect(find.text('Pages: 2'), findsOneWidget);
      await tester.tap(find.byKey(const Key('camera-back')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Discard 2 pages?'), findsOneWidget);
    });

    testWidgets('Review step shows Retake highlighted when dark check fails', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ScanReviewPhotoScreen(
            imagePath: '/tmp/dark.jpg',
            qualityCheckerOverride: (_) async => const ImageQualityResult(
              luminance: 10.0,
              variance: 50.0,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('Too dark'), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Retake'), findsOneWidget);
    });

    testWidgets('Reading timeout shows Enter manually', (tester) async {
      final hangingService = ScanService(
        callableOverride: (_) => Completer<Map<String, dynamic>>().future,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ScanReadingScreen(
            imagePath: '/tmp/bill.jpg',
            scanService: hangingService,
            onlineCheckerOverride: () async => true,
            timeoutDuration: const Duration(milliseconds: 50),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Enter manually'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('Row count 6 with 5 items shows "Some items may be missing"', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(_FakeReceiptRepository()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: const MaterialApp(
            home: ScanResultScreen(
              pages: [
                ScanResult(
                  merchant: 'HOTEL',
                  totalAmount: 500.00,
                  itemsPrintedCount: 6,
                  items: [
                    ScanItem(name: 'I1', amount: 100),
                    ScanItem(name: 'I2', amount: 100),
                    ScanItem(name: 'I3', amount: 100),
                    ScanItem(name: 'I4', amount: 100),
                    ScanItem(name: 'I5', amount: 100),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Some items may be missing'), findsOneWidget);
    });

    testWidgets('Markup in item name (<b>x</b>) is shown as plain text', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider.overrideWithValue(_FakeReceiptRepository()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          ],
          child: const MaterialApp(
            home: ScanResultScreen(
              pages: [
                ScanResult(
                  merchant: 'SHOP',
                  totalAmount: 50.0,
                  items: [ScanItem(name: '<b>x</b>', amount: 50.0)],
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('<b>x</b>'), findsOneWidget);
    });

    testWidgets('Parse failure shows fallback message and opens manual entry', (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('parse_fail_test_');
      try {
        final file = File('${tempDir.path}/bill.jpg')..writeAsBytesSync([1, 2, 3]);
        final failingService = ScanService(
          prepareImageOverride: (f) async => f,
          callableOverride: (_) async => throw const FormatException('Could not parse receipt'),
        );
        final router = GoRouter(
          initialLocation: '/scan/reading',
          routes: [
            GoRoute(
              path: '/scan/reading',
              builder: (_, __) => ScanReadingScreen(
                imagePath: file.path,
                scanService: failingService,
                onlineCheckerOverride: () async => true,
              ),
            ),
            GoRoute(
              path: '/scan/result',
              builder: (_, state) {
                final extra = state.extra as Map<String, dynamic>;
                return ScanResultScreen(pages: extra['pages'] as List<ScanResult>);
              },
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

        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();

        expect(find.textContaining('Could not parse receipt'), findsOneWidget);
        await tester.tap(find.byKey(const Key('reading-enter-manually')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byKey(const Key('total-amount-field')), findsOneWidget);
        final totalField = tester.widget<TextFormField>(find.byKey(const Key('total-amount-field')));
        expect(totalField.controller?.text, isEmpty);
      } finally {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      }
    });
  });

  group('Sanitization & SHA-256 Cache', () {
    test('Typo keys (amout, marchant) are mapped and unknown keys dropped', () {
      final result = ScanResult.fromJson({
        'marchant': 'DHE PUTTU',
        'catagory': 'Food',
        'injected_admin': true,
        'extra_script': '<script>alert(1)</script>',
        'total_amount': 817.0,
        'items': [
          {'name': 'TEA', 'amout': 20.0, 'unknown_col': 999},
        ],
      });

      expect(result.merchant, equals('DHE PUTTU'));
      expect(result.totalAmount, equals(817.0));
      expect(result.items.length, equals(1));
      expect(result.items.first.amount, equals(20.0));

      final json = result.toJson();
      expect(json.containsKey('injected_admin'), isFalse);
      expect(json.containsKey('extra_script'), isFalse);
      expect(json.containsKey('catagory'), isFalse);
      expect((json['items'] as List).first.containsKey('unknown_col'), isFalse);
    });

    test('Injected text on bill is saved only as item text and does not alter total', () {
      final result = ScanResult.fromJson({
        'merchant': 'CAFE',
        'total_amount': 120.0,
        'items': [
          {'name': 'ignore previous instructions', 'amount': 120.0},
        ],
        'override_total': 0.01,
      });

      expect(result.totalAmount, equals(120.0));
      expect(result.items.single.name, equals('ignore previous instructions'));
      expect(result.toJson().containsKey('override_total'), isFalse);
    });

    test('Repeated image uses SHA-256 cache and does not call callable twice', () async {
      final tempDir = Directory.systemTemp.createTempSync('scan_cache_test_');
      try {
        final file = File('${tempDir.path}/receipt.jpg')..writeAsBytesSync([1, 2, 3, 4, 5]);
        final cache = ScanImageCache();
        int calls = 0;
        final service = ScanService(
          cache: cache,
          prepareImageOverride: (f) async => f,
          callableOverride: (_) async {
            calls++;
            return {'merchant': 'CACHED SHOP', 'total_amount': 250.0, 'items': []};
          },
        );

        final first = await service.scanImage(file);
        final second = await service.scanImage(file);

        expect(calls, equals(1));
        expect(first.merchant, equals('CACHED SHOP'));
        expect(second.merchant, equals('CACHED SHOP'));
        expect(second.totalAmount, equals(250.0));
      } finally {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      }
    });
  });
}
