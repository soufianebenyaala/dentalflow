import 'dart:async';

import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/reports/domain/practice_report.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ReportsState extends Equatable {
  const ReportsState({
    required this.report,
    this.profile = const BillingProfile(),
    this.period = ReportPeriod.month,
    this.months = 6,
    this.asTable = false,
    this.failed = false,
  });

  final PracticeReport report;

  /// Written on the exported report.
  final BillingProfile profile;

  /// Of the takings, the treatments and the appointments.
  final ReportPeriod period;

  /// Of the chart.
  final int months;

  /// The takings by month as numbers instead of columns.
  final bool asTable;
  final bool failed;

  ReportsState copyWith({
    PracticeReport? report,
    BillingProfile? profile,
    ReportPeriod? period,
    int? months,
    bool? asTable,
    bool? failed,
  }) => ReportsState(
    report: report ?? this.report,
    profile: profile ?? this.profile,
    period: period ?? this.period,
    months: months ?? this.months,
    asTable: asTable ?? this.asTable,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => [report, profile, period, months, asTable, failed];
}

class ReportsCubit extends Cubit<ReportsState> {
  ReportsCubit({
    required this._appointments,
    required InvoiceRepository invoices,
    required TreatmentPlanRepository plans,
    required PatientRepository patients,
    required InventoryRepository inventory,
    required this._practiceId,
    required Set<Permission> access,
    required this._now,
  }) : super(
         ReportsState(report: PracticeReport(today: AgendaRules.dayOf(_now()))),
       ) {
    _hasAgenda = access.contains(Permission.agenda);
    _listen(_appointments.watchSetup(_practiceId), _onSetup);
    if (access.contains(Permission.billing)) {
      _listen(
        invoices.watchAll(_practiceId),
        (all) => _update((report) => report.copyWith(invoices: all)),
      );
      _listen(
        invoices.watchProfile(_practiceId),
        (profile) => emit(state.copyWith(profile: profile)),
      );
    }
    _listen(
      plans.watchPlans(_practiceId),
      (all) => _update((report) => report.copyWith(plans: all)),
    );
    if (access.contains(Permission.patients)) {
      _listen(
        patients.watchAll(_practiceId),
        (all) => _update(
          (report) => report.copyWith(
            patients: [for (final summary in all) summary.patient],
          ),
        ),
      );
    }
    if (access.contains(Permission.inventory)) {
      _listen(
        inventory.watchAll(_practiceId),
        (all) => _update((report) => report.copyWith(products: all)),
      );
    }
  }

  final AppointmentRepository _appointments;
  final String _practiceId;
  final DateTime Function() _now;
  late final bool _hasAgenda;
  final _others = <StreamSubscription<void>>[];
  StreamSubscription<List<Appointment>>? _year;
  DateTime? _from;

  void _listen<T>(Stream<T> stream, void Function(T value) onValue) =>
      _others.add(
        stream.listen(
          onValue,
          onError: (_) => emit(state.copyWith(failed: true)),
        ),
      );

  void _update(PracticeReport Function(PracticeReport report) change) =>
      emit(state.copyWith(report: change(state.report)));

  void _onSetup(AgendaSetup setup) {
    final today = AgendaRules.dayOf(setup.time.toWall(_now()));
    _update((report) => report.copyWith(setup: setup, today: today));
    final from = ReportPeriod.year.from(today);
    if (!_hasAgenda || from == _from) return;
    _from = from;
    unawaited(_year?.cancel());
    _year = _appointments
        .watchRange(_practiceId, from, today.add(const Duration(days: 1)))
        .listen(
          (all) => _update((report) => report.copyWith(appointments: all)),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
  }

  void show(ReportPeriod period) => emit(state.copyWith(period: period));

  void showMonths(int months) => emit(state.copyWith(months: months));

  void toggleTable() => emit(state.copyWith(asTable: !state.asTable));

  @override
  Future<void> close() {
    unawaited(_year?.cancel());
    for (final subscription in _others) {
      unawaited(subscription.cancel());
    }
    return super.close();
  }
}
