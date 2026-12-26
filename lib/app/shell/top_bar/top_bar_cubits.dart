import 'dart:async';

import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Where the top bar reads. Only while one of its panels is open.
class TopBarSources {
  const TopBarSources({
    required this.patients,
    required this.invoices,
    required this.appointments,
    required this.inventory,
    required this.now,
  });

  final PatientRepository patients;
  final InvoiceRepository invoices;
  final AppointmentRepository appointments;
  final InventoryRepository inventory;
  final DateTime Function() now;
}

class SearchState extends Equatable {
  const SearchState({
    this.query = '',
    this.patients = const [],
    this.invoices = const [],
    this.isReady = false,
  });

  final String query;
  final List<Patient> patients;
  final List<Invoice> invoices;
  final bool isReady;

  bool get isEmpty => patients.isEmpty && invoices.isEmpty;

  @override
  List<Object?> get props => [query, patients, invoices, isReady];
}

/// Patients and invoices the person may see, by what is typed.
class SearchCubit extends Cubit<SearchState> {
  SearchCubit(TopBarSources sources, String practiceId, Set<Permission> access)
    : super(const SearchState()) {
    if (access.contains(Permission.patients)) {
      _waiting++;
      _subscriptions.add(
        sources.patients.watchAll(practiceId).listen((all) {
          _patients = [
            for (final summary in PatientSearch.sorted(
              all,
              PatientSort.recent,
              ascending: false,
            ))
              summary.patient,
          ];
          _arrived(#patients);
        }, onError: (Object _) => _arrived(#patients)),
      );
    }
    if (access.contains(Permission.billing)) {
      _waiting++;
      _subscriptions.add(
        sources.invoices.watchAll(practiceId).listen((all) {
          _invoices = all;
          _arrived(#invoices);
        }, onError: (Object _) => _arrived(#invoices)),
      );
    }
    if (_waiting == 0) emit(const SearchState(isReady: true));
  }

  static const _rows = 8;

  final _subscriptions = <StreamSubscription<void>>[];
  final _received = <Symbol>{};
  int _waiting = 0;
  List<Patient> _patients = const [];
  List<Invoice> _invoices = const [];

  void _arrived(Symbol source) {
    _received.add(source);
    search(state.query);
  }

  /// Without a query, the patients seen last.
  void search(String query) {
    final text = PatientSearch.fold(query);
    final patients = _patients
        .where((patient) => PatientSearch.matches(patient, query))
        .take(text.isEmpty ? 6 : _rows)
        .toList();
    final invoices = text.isEmpty
        ? const <Invoice>[]
        : _invoices.where((invoice) => _matches(invoice, text)).toList();
    // Both kinds stay visible when a name finds many of each.
    final room = _rows - patients.length;
    final shown = invoices.take(room < 3 ? 3 : room).toList();
    emit(
      SearchState(
        query: query,
        patients: patients.take(_rows - shown.length).toList(),
        invoices: shown,
        isReady: _received.length == _waiting,
      ),
    );
  }

  static bool _matches(Invoice invoice, String text) {
    final words = PatientSearch.fold(
      '${invoice.number ?? ''} ${invoice.patientName}',
    );
    return text.split(' ').every(words.contains);
  }

  @override
  Future<void> close() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    return super.close();
  }
}

class NotificationsState extends Equatable {
  const NotificationsState({
    required this.today,
    this.waiting = const [],
    this.outOfStock = const [],
    this.open = const [],
    this.isReady = false,
    this.failed = false,
  });

  final DateTime today;

  /// Patients in the waiting room.
  final List<Appointment> waiting;
  final List<Product> outOfStock;

  /// Invoices left to pay, the oldest first.
  final List<Invoice> open;
  final bool isReady;
  final bool failed;

  /// An invoice of today is not late yet.
  List<Invoice> get unpaid => [
    for (final invoice in open)
      if (invoice.day.isBefore(today)) invoice,
  ];

  NotificationsState copyWith({
    DateTime? today,
    List<Appointment>? waiting,
    List<Product>? outOfStock,
    List<Invoice>? open,
    bool? isReady,
    bool? failed,
  }) => NotificationsState(
    today: today ?? this.today,
    waiting: waiting ?? this.waiting,
    outOfStock: outOfStock ?? this.outOfStock,
    open: open ?? this.open,
    isReady: isReady ?? this.isReady,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => [
    today,
    waiting,
    outOfStock,
    open,
    isReady,
    failed,
  ];
}

/// What needs attention now, from what is already on the device.
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(
    TopBarSources sources,
    String practiceId,
    Set<Permission> access,
  ) : super(NotificationsState(today: AgendaRules.dayOf(sources.now()))) {
    _listen(#setup, sources.appointments.watchSetup(practiceId), (setup) {
      final today = AgendaRules.dayOf(setup.time.toWall(sources.now()));
      if (access.contains(Permission.agenda) &&
          !_expected.contains(#appointments)) {
        _listen(
          #appointments,
          sources.appointments.watchRange(
            practiceId,
            today,
            today.add(const Duration(days: 1)),
          ),
          (all) => state.copyWith(
            waiting: [
              for (final appointment in all)
                if (appointment.status == AppointmentStatus.waiting)
                  appointment,
            ],
          ),
        );
      }
      return state.copyWith(today: today);
    });
    if (access.contains(Permission.inventory)) {
      _listen(
        #products,
        sources.inventory.watchAll(practiceId),
        (all) => state.copyWith(
          outOfStock: [
            for (final product in all)
              if (product.level == StockLevel.out) product,
          ],
        ),
      );
    }
    if (access.contains(Permission.billing)) {
      _listen(
        #invoices,
        sources.invoices.watchAll(practiceId),
        (all) => state.copyWith(
          open: [
            for (final invoice in all.reversed)
              if (invoice.isOpen) invoice,
          ],
        ),
      );
    }
  }

  final _subscriptions = <StreamSubscription<void>>[];
  final _expected = <Symbol>{};
  final _received = <Symbol>{};

  void _listen<T>(
    Symbol source,
    Stream<T> stream,
    NotificationsState Function(T value) next,
  ) {
    _expected.add(source);
    void show(NotificationsState state) {
      _received.add(source);
      emit(state.copyWith(isReady: _received.length == _expected.length));
    }

    _subscriptions.add(
      stream.listen(
        (value) => show(next(value)),
        onError: (Object _) => show(state.copyWith(failed: true)),
      ),
    );
  }

  @override
  Future<void> close() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    return super.close();
  }
}
