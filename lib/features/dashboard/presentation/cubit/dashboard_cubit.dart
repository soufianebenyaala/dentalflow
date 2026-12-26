import 'dart:async';

import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/billing/domain/revenue.dart';
import 'package:dentalflow/features/dashboard/domain/activity.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// What the dashboard shows. A part is null while it is read, and stays null
/// for a role that has no access to it.
class DashboardState extends Equatable {
  const DashboardState({
    required this.now,
    this.setup,
    this.week,
    this.patients,
    this.invoices,
    this.products,
    this.activity,
    this.dentistId,
    this.failed = false,
  });

  /// On the clock of the practice.
  final DateTime now;
  final AgendaSetup? setup;

  /// The appointments from Monday to Sunday, by start.
  final List<Appointment>? week;
  final List<PatientSummary>? patients;

  /// The latest first.
  final List<Invoice>? invoices;
  final List<Product>? products;
  final List<Activity>? activity;

  /// The person signed in, when they are a dentist: the next patient is theirs.
  final String? dentistId;
  final bool failed;

  DateTime get today => AgendaRules.dayOf(now);

  /// Those that take place: a cancelled one is not work.
  List<Appointment> on(DateTime day) => [
    for (final appointment in week ?? const <Appointment>[])
      if (appointment.day == day &&
          appointment.status != AppointmentStatus.cancelled)
        appointment,
  ];

  List<Appointment> get ofToday => on(today);

  int countToday(AppointmentStatus status) =>
      ofToday.where((appointment) => appointment.status == status).length;

  /// Who is still expected today. Someone in the waiting room is, even late.
  List<Appointment> get upcoming => [
    for (final appointment in ofToday)
      if ((dentistId == null || appointment.dentistId == dentistId) &&
          switch (appointment.status) {
            AppointmentStatus.waiting => true,
            AppointmentStatus.planned ||
            AppointmentStatus.confirmed => appointment.end.isAfter(now),
            _ => false,
          })
        appointment,
  ];

  Appointment? get next => upcoming.firstOrNull;

  List<DateTime> get weekDays => AgendaRules.weekDays(
    today,
    setup?.hours ?? OpeningHours.fromJson(const {}),
    [
      for (final appointment in week ?? const <Appointment>[])
        if (appointment.status != AppointmentStatus.cancelled) appointment,
    ],
  );

  PatientSummary? patient(String id) =>
      patients?.where((summary) => summary.patient.id == id).firstOrNull;

  bool _isThisMonth(DateTime? moment) {
    if (moment == null) return false;
    final wall = setup?.time.toWall(moment) ?? moment;
    return wall.year == now.year && wall.month == now.month;
  }

  int get newPatients =>
      patients?.where((s) => _isThisMonth(s.patient.createdAt)).length ?? 0;

  int get seenPatients =>
      patients?.where((s) => _isThisMonth(s.lastVisit)).length ?? 0;

  /// The oldest first: they are the ones to ask for.
  List<Invoice> get open => [
    for (final invoice in (invoices ?? const <Invoice>[]).reversed)
      if (invoice.isOpen) invoice,
  ];

  Money get due => open.fold(Money.zero, (sum, invoice) => sum + invoice.due);

  Revenue get revenue =>
      Revenue.of(invoices ?? const [], dayOf: setup?.time.toWall ?? _same);

  static DateTime _same(DateTime moment) => moment;

  List<Product> get toOrder => [
    for (final product in products ?? const <Product>[])
      if (product.isToOrder) product,
  ];

  DashboardState copyWith({
    DateTime? now,
    AgendaSetup? setup,
    List<Appointment>? week,
    List<PatientSummary>? patients,
    List<Invoice>? invoices,
    List<Product>? products,
    List<Activity>? activity,
    String? dentistId,
    bool? failed,
  }) => DashboardState(
    now: now ?? this.now,
    setup: setup ?? this.setup,
    week: week ?? this.week,
    patients: patients ?? this.patients,
    invoices: invoices ?? this.invoices,
    products: products ?? this.products,
    activity: activity ?? this.activity,
    dentistId: dentistId ?? this.dentistId,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => [
    now,
    setup,
    week,
    patients,
    invoices,
    products,
    activity,
    dentistId,
    failed,
  ];
}

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit({
    required this._appointments,
    required PatientRepository patients,
    required InvoiceRepository invoices,
    required InventoryRepository inventory,
    required ActivityRepository activity,
    required this._practiceId,
    required Set<Permission> access,
    required this._memberName,
    required this._now,
  }) : super(DashboardState(now: _now())) {
    _listen(_appointments.watchSetup(_practiceId), _onSetup);
    if (access.contains(Permission.patients)) {
      _listen(
        patients.watchAll(_practiceId),
        (all) => emit(state.copyWith(patients: all)),
      );
    }
    if (access.contains(Permission.billing)) {
      _listen(
        invoices.watchAll(_practiceId),
        (all) => emit(state.copyWith(invoices: all)),
      );
    }
    if (access.contains(Permission.inventory)) {
      _listen(
        inventory.watchAll(_practiceId),
        (all) => emit(state.copyWith(products: all)),
      );
    }
    _listen(
      activity.watchLatest(
        _practiceId,
        kinds: {
          if (access.contains(Permission.billing)) ActivityKind.payment,
          if (access.contains(Permission.prescriptions))
            ActivityKind.prescription,
          if (access.contains(Permission.patients)) ActivityKind.document,
        },
      ),
      (latest) => emit(state.copyWith(activity: latest)),
    );
    _hasAgenda = access.contains(Permission.agenda);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
  }

  final AppointmentRepository _appointments;
  final String _practiceId;
  final String _memberName;
  final DateTime Function() _now;
  late final bool _hasAgenda;
  late final Timer _clock;
  final _others = <StreamSubscription<void>>[];
  StreamSubscription<List<Appointment>>? _week;
  DateTime? _monday;

  void _listen<T>(Stream<T> stream, void Function(T value) onValue) =>
      _others.add(stream.listen(onValue, onError: _onError));

  void _onError(Object _) => emit(state.copyWith(failed: true));

  void _onSetup(AgendaSetup setup) {
    emit(
      state.copyWith(
        setup: setup,
        now: setup.time.toWall(_now()),
        dentistId: setup.dentists
            .where((dentist) => dentist.name == _memberName)
            .firstOrNull
            ?.id,
      ),
    );
    _follow();
  }

  /// Listens to the current week, which changes when the app stays open.
  void _follow() {
    final monday = AgendaRules.mondayOf(state.today);
    if (!_hasAgenda || monday == _monday) return;
    _monday = monday;
    unawaited(_week?.cancel());
    _week = _appointments
        .watchRange(_practiceId, monday, monday.add(const Duration(days: 7)))
        .listen((week) => emit(state.copyWith(week: week)), onError: _onError);
  }

  void _tick() {
    if (state.setup case final setup?) {
      emit(state.copyWith(now: setup.time.toWall(_now())));
      _follow();
    }
  }

  @override
  Future<void> close() {
    _clock.cancel();
    unawaited(_week?.cancel());
    for (final subscription in _others) {
      unawaited(subscription.cancel());
    }
    return super.close();
  }
}
