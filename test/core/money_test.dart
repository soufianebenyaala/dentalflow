import 'package:dentalflow/core/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String plain(String s) => s.replaceAll(RegExp('[\u00A0\u202F]'), ' ');

  test('reads what people type', () {
    expect(Money.tryParse('120'), const Money(120000));
    expect(Money.tryParse('120,5'), const Money(120500));
    expect(Money.tryParse('1 200.045'), const Money(1200045));
    expect(Money.tryParse('0,001'), const Money(1));
  });

  test('refuses what is not an amount', () {
    for (final text in ['', '-5', '1,2345', '1.2.3', 'abc', ',5']) {
      expect(Money.tryParse(text), isNull, reason: text);
    }
  });

  test('writes three decimals, or none when compact and whole', () {
    expect(plain(const Money(120000).format('fr')), '120,000 DT');
    expect(plain(const Money(1284000).format('fr', compact: true)), '1 284 DT');
    expect(
      plain(const Money(1284500).format('fr', compact: true)),
      '1 284,500 DT',
    );
    expect(plain(const Money(120000).format('en')), '120.000 DT');
    expect(plain(const Money(120000).format('ar')), '120,000 د.ت');
  });

  test('adds without rounding', () {
    var total = Money.zero;
    for (var i = 0; i < 1000; i++) {
      total += const Money(1);
    }
    expect(total, const Money(1000));
  });
}
