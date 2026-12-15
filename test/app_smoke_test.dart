import 'package:flutter_test/flutter_test.dart';
import 'package:receiptvault_flutter/core/constants/app_constants.dart';
import 'package:receiptvault_flutter/features/receipt/domain/line_item_model.dart';

void main() {
  test('AppConstants and LineItemModel smoke test', () {
    expect(AppConstants.appName, equals('ReceiptVault'));
    const item = LineItemModel(name: 'Coffee', quantity: 1, rate: 50.0, amount: 50.0);
    expect(item.toProductMap()['price'], equals(50.0));
  });
}
