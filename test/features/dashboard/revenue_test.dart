import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/utils/practice_time.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/revenue.dart';
import 'package:dentalflow/features/dashboard/presentation/dashboard_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Payment payment(
    String id,
    int dinars,
    DateTime at, {
    String? reverses,
    bool refused = false,
  }) => Payment(
    id: id,
    amount: Money(dinars * 1000),
    method: PaymentMethod.cash,
    paidAt: at,
    reversesId: reverses,
    isRefused: refused,
  );
  Revenue of(List<Payment> payments) => Revenue.of([
    Invoice(
      id: 'i',
      patientId: 'p',
      day: DateTime.utc(2027),
      isIssued: true,
      payments: payments,
    ),
  ], dayOf: PracticeTime('Africa/Tunis').toWall);

  test('a month begins at midnight in Tunis, not in London', () {
    // 00:30 on the first of February in Tunis.
    final revenue = of([payment('a', 50, DateTime.utc(2027, 1, 31, 23, 30))]);
    expect(revenue.inMonth(DateTime.utc(2027)), Money.zero);
    expect(revenue.inMonth(DateTime.utc(2027, 2)), const Money(50000));
    expect(revenue.on(DateTime.utc(2027, 2)).payments, 1);
  });

  test('a reversal takes the money back and a refusal never counts', () {
    final revenue = of([
      payment('a', 50, DateTime.utc(2027, 1, 5, 9)),
      payment('b', -50, DateTime.utc(2027, 1, 5, 10), reverses: 'a'),
      payment('c', 30, DateTime.utc(2027, 1, 5, 11)),
      payment('d', 90, DateTime.utc(2027, 1, 5, 12), refused: true),
    ]);
    final day = revenue.on(DateTime.utc(2027, 1, 5));
    expect((day.amount, day.payments), (const Money(30000), 1));
  });

  test('the last months go over the new year', () {
    final months = of([payment('a', 10, DateTime.utc(2026, 11, 5))])
        .months(DateTime.utc(2027, 1, 11), 3);
    expect(months, [
      (DateTime.utc(2026, 11), const Money(10000)),
      (DateTime.utc(2026, 12), Money.zero),
      (DateTime.utc(2027), Money.zero),
    ]);
  });

  test('greets a doctor by the family name', () {
    expect(shortName('Dr Leïla Mansouri'), 'Dr Mansouri');
    expect(shortName('Dr Amira Ben Salah'), 'Dr Ben Salah');
    expect(shortName('Dr Mansouri'), 'Dr Mansouri');
    expect(shortName('Ines Gharbi'), 'Ines');
    expect(shortName(''), '');
  });
}
