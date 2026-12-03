import 'package:flutter_test/flutter_test.dart';

import 'package:niyya/core/format/input_amount.dart';
import 'package:niyya/core/format/money.dart';

void main() {
  test('formats minor units with grouping and currency', () {
    expect(formatMoney(123456), 'EGP 1,234.56');
    expect(formatMoney(-100), '-EGP 1.00');
    expect(formatMoney(5, currency: 'USD'), 'USD 0.05');
    expect(formatMoney(100, withCurrency: false), '1.00');
  });

  test('parses decimal inputs into minor units', () {
    expect(parseAmountToMinor('1,234.50'), 123450);
    expect(parseAmountToMinor(' 3000 '), 300000);
    expect(parseAmountToMinor('0'), isNull);
    expect(parseAmountToMinor('nope'), isNull);
  });
}
