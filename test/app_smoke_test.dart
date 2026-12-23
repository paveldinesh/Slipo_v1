import 'package:flutter_test/flutter_test.dart';
import 'package:receiptvault_flutter/core/constants/app_constants.dart';
import 'package:receiptvault_flutter/features/scan/parsing/total_parser.dart';

void main() {
  test('AppConstants and ParsedLineItem smoke test', () {
    expect(AppConstants.currencyRupee, '₹');
    const item = ParsedLineItem(name: 'Coffee', quantity: 2, rate: 100.0, amount: 200.0);
    expect(item.name, 'Coffee');
    expect(item.quantity, 2);
    expect(item.rate, 100.0);
    expect(item.amount, 200.0);
  });
}
