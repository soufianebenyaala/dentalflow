import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/revenue.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:equatable/equatable.dart';

/// It always ends today. The quarter and the year are the last three and twelve
/// months, so that January is not an empty year.
enum ReportPeriod {
  month(1),
  quarter(3),
  year(12);

  const ReportPeriod(this.months);

  final int months;

  /// The first day.
  DateTime from(DateTime today) =>
      DateTime.utc(today.year, today.month - months + 1);
}

/// How long an invoice has been waiting.
enum DebtAge { week, month, older }

/// The figures of the practice. They are computed from what the device knows,
/// waiting changes included. A list is null while it is read, or for a role
/// without access to it.
class PracticeReport extends Equatable {
  const PracticeReport({
    required this.today,
    this.setup,
    this.invoices,
    this.appointments,
    this.plans,
    this.patients,
    this.products,
  });

  /// On the clock of the practice, without the time.
  final DateTime today;
  final AgendaSetup? setup;
  final List<Invoice>? invoices;

  /// Of the last twelve months at least.
  final List<Appointment>? appointments;
  final List<TreatmentPlan>? plans;
  final List<Patient>? patients;
  final List<Product>? products;

  DateTime _wall(DateTime moment) => setup?.time.toWall(moment) ?? moment;

  bool _isIn(DateTime day, ReportPeriod period) =>
      !day.isBefore(period.from(today)) &&
      day.isBefore(today.add(const Duration(days: 1)));

  Revenue get revenue => Revenue.of(invoices ?? const [], dayOf: _wall);

  Money revenueOf(ReportPeriod period) =>
      revenue.between(period.from(today), today.add(const Duration(days: 1)));

  /// The last [count] days when the practice was open or was paid.
  List<(DateTime, Money)> lastDays({int count = 7}) {
    final revenue = this.revenue;
    final days = <(DateTime, Money)>[];
    // Three weeks go over any usual closing.
    for (var back = 0; back < 21 && days.length < count; back++) {
      final day = today.subtract(Duration(days: back));
      final amount = revenue.on(day).amount;
      if ((setup?.hours.isOpenOn(day) ?? true) || !amount.isZero) {
        days.add((day, amount));
      }
    }
    return days.reversed.toList();
  }

  /// The treatments done the most, with how many times.
  List<(String, int)> topCare(ReportPeriod period, {int count = 4}) {
    final counts = <String, int>{};
    for (final plan in plans ?? const <TreatmentPlan>[]) {
      for (final item in plan.items) {
        if (item.status == ItemStatus.done &&
            item.completedAt != null &&
            _isIn(_wall(item.completedAt!), period)) {
          counts[item.label] = (counts[item.label] ?? 0) + 1;
        }
      }
    }
    final all = [for (final entry in counts.entries) (entry.key, entry.value)]
      ..sort((a, b) => b.$2 != a.$2 ? b.$2 - a.$2 : a.$1.compareTo(b.$1));
    return all.take(count).toList();
  }

  ({int honoured, int cancelled, int absent}) visits(ReportPeriod period) {
    int count(AppointmentStatus status) => (appointments ?? const [])
        .where((a) => a.status == status && _isIn(a.day, period))
        .length;
    return (
      honoured: count(AppointmentStatus.done),
      cancelled: count(AppointmentStatus.cancelled),
      absent: count(AppointmentStatus.noShow),
    );
  }

  /// How many records there were at the end of each of the last [count] months.
  /// One whose creation is unknown was always there.
  List<(DateTime, int)> patientsByMonth({int count = 6}) => [
    for (var back = count - 1; back >= 0; back--)
      if (DateTime.utc(today.year, today.month - back) case final month)
        (
          month,
          (patients ?? const []).where((patient) {
            final created = patient.createdAt;
            return created == null ||
                _wall(created)
                    .isBefore(DateTime.utc(month.year, month.month + 1));
          }).length,
        ),
  ];

  /// The open invoices by how long they have waited.
  Map<DebtAge, ({int count, Money amount})> get debts {
    final debts = {
      for (final age in DebtAge.values) age: (count: 0, amount: Money.zero),
    };
    for (final invoice in invoices ?? const <Invoice>[]) {
      if (!invoice.isOpen) continue;
      final days = today
          .difference(
            DateTime.utc(invoice.day.year, invoice.day.month, invoice.day.day),
          )
          .inDays;
      final age = days < 7
          ? DebtAge.week
          : days <= 30
          ? DebtAge.month
          : DebtAge.older;
      debts[age] = (
        count: debts[age]!.count + 1,
        amount: debts[age]!.amount + invoice.due,
      );
    }
    return debts;
  }

  /// What the stock cost, by category. Categories without a product are left
  /// out.
  Map<ProductCategory, ({int count, Money value})> get stockValue {
    final values = <ProductCategory, ({int count, Money value})>{};
    for (final category in ProductCategory.values) {
      final all = [
        for (final product in products ?? const <Product>[])
          if (product.category == category) product,
      ];
      if (all.isEmpty) continue;
      values[category] = (
        count: all.length,
        value: all.fold(
          Money.zero,
          (sum, product) => product.price == null || product.onHand <= 0
              ? sum
              : sum + product.price! * product.onHand,
        ),
      );
    }
    return values;
  }

  /// Products that count for nothing in [stockValue].
  int get unpricedProducts => (products ?? const <Product>[])
      .where((product) => product.price == null && product.onHand > 0)
      .length;

  PracticeReport copyWith({
    DateTime? today,
    AgendaSetup? setup,
    List<Invoice>? invoices,
    List<Appointment>? appointments,
    List<TreatmentPlan>? plans,
    List<Patient>? patients,
    List<Product>? products,
  }) => PracticeReport(
    today: today ?? this.today,
    setup: setup ?? this.setup,
    invoices: invoices ?? this.invoices,
    appointments: appointments ?? this.appointments,
    plans: plans ?? this.plans,
    patients: patients ?? this.patients,
    products: products ?? this.products,
  );

  @override
  List<Object?> get props => [
    today,
    setup,
    invoices,
    appointments,
    plans,
    patients,
    products,
  ];
}
