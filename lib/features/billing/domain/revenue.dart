import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';

/// The money received, by day. A reversal takes its payment back, on the day of
/// the reversal. A payment the server refused does not count.
class Revenue {
  Revenue._(this._byDay);

  /// [dayOf] gives the day of a moment on the clock of the practice.
  factory Revenue.of(
    Iterable<Invoice> invoices, {
    required DateTime Function(DateTime moment) dayOf,
  }) {
    final byDay = <DateTime, ({Money amount, int payments})>{};
    for (final invoice in invoices) {
      for (final payment in invoice.payments) {
        if (payment.isRefused) continue;
        final wall = dayOf(payment.paidAt);
        final day = DateTime.utc(wall.year, wall.month, wall.day);
        final before = byDay[day] ?? (amount: Money.zero, payments: 0);
        byDay[day] = (
          amount: before.amount + payment.amount,
          payments: before.payments + (payment.reversesId == null ? 1 : -1),
        );
      }
    }
    return Revenue._(byDay);
  }

  final Map<DateTime, ({Money amount, int payments})> _byDay;

  ({Money amount, int payments}) on(DateTime day) =>
      _byDay[DateTime.utc(day.year, day.month, day.day)] ??
      (amount: Money.zero, payments: 0);

  /// From [from], to [to] excluded.
  Money between(DateTime from, DateTime to) => _byDay.entries
      .where((entry) => !entry.key.isBefore(from) && entry.key.isBefore(to))
      .fold(Money.zero, (sum, entry) => sum + entry.value.amount);

  Money inMonth(DateTime day) => between(
    DateTime.utc(day.year, day.month),
    DateTime.utc(day.year, day.month + 1),
  );

  /// The [count] months that end with the one of [day], by their first day.
  List<(DateTime, Money)> months(DateTime day, int count) => [
    for (var back = count - 1; back >= 0; back--)
      if (DateTime.utc(day.year, day.month - back) case final month)
        (month, inMonth(month)),
  ];
}
