import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class TreatmentsState extends Equatable {
  const TreatmentsState({
    this.services,
    this.plans,
    this.query = '',
    this.category,
    this.failed = false,
    this.writeFailed = false,
  });

  /// Null while the first reading is running.
  final List<CareService>? services;
  final List<TreatmentPlan>? plans;
  final String query;
  final ServiceCategory? category;
  final bool failed;
  final bool writeFailed;

  List<CareService> get found => [
    for (final service in services ?? const <CareService>[])
      if ((category == null || service.category == category) &&
          PatientSearch.fold(service.name).contains(PatientSearch.fold(query)))
        service,
  ];

  /// Those of the catalogue, in the order of the design.
  List<ServiceCategory> get categories => [
    for (final category in ServiceCategory.values)
      if (services?.any((service) => service.category == category) ?? false)
        category,
  ];

  TreatmentPlan? plan(String id) =>
      plans?.where((plan) => plan.id == id).firstOrNull;

  /// The latest treatments first.
  List<(TreatmentPlan, TreatmentItem)> get done => [
    for (final plan in plans ?? const <TreatmentPlan>[])
      for (final item in plan.items)
        if (item.isDone) (plan, item),
  ]..sort((a, b) => _when(b).compareTo(_when(a)));

  static DateTime _when((TreatmentPlan, TreatmentItem) row) =>
      row.$2.completedAt ?? DateTime.utc(0);

  TreatmentsState copyWith({
    List<CareService>? services,
    List<TreatmentPlan>? plans,
    String? query,
    ServiceCategory? Function()? category,
    bool? failed,
    bool? writeFailed,
  }) => TreatmentsState(
    services: services ?? this.services,
    plans: plans ?? this.plans,
    query: query ?? this.query,
    category: category == null ? this.category : category(),
    failed: failed ?? this.failed,
    writeFailed: writeFailed ?? this.writeFailed,
  );

  @override
  List<Object?> get props => [
    services,
    plans,
    query,
    category,
    failed,
    writeFailed,
  ];
}

/// The catalogue and the plans, of the practice or of one patient.
class TreatmentsCubit extends Cubit<TreatmentsState> {
  TreatmentsCubit(
    this._services,
    this._plans, {
    required this._practiceId,
    required this._newId,
    this.patientId,
  }) : super(const TreatmentsState()) {
    _subscriptions = [
      _services
          .watchServices(_practiceId)
          .listen(
            (services) => emit(state.copyWith(services: services)),
            onError: _fail,
          ),
      _plans
          .watchPlans(_practiceId, patientId: patientId)
          .listen(
            (plans) => emit(state.copyWith(plans: plans)),
            onError: _fail,
          ),
    ];
  }

  final ServiceRepository _services;
  final TreatmentPlanRepository _plans;
  final String _practiceId;
  final String Function() _newId;
  final String? patientId;
  late final List<StreamSubscription<Object?>> _subscriptions;

  void _fail(Object _) => emit(state.copyWith(failed: true));

  void search(String query) => emit(state.copyWith(query: query));

  void show(ServiceCategory? category) =>
      emit(state.copyWith(category: () => category));

  /// Without an id, the treatment is new.
  Future<bool> saveService(CareService service) => _write(
    () => _services.saveService(
      _practiceId,
      service.id.isNotEmpty
          ? service
          : CareService(
              id: _newId(),
              name: service.name,
              category: service.category,
              durationMinutes: service.durationMinutes,
              sessions: service.sessions,
              price: service.price,
            ),
    ),
  );

  Future<bool> archiveService(CareService service) =>
      _write(() => _services.archiveService(service.id));

  /// The id of the new plan, null when it could not be saved.
  Future<String?> createPlan(String patientId, String title) async {
    final id = _newId();
    final created = await _write(
      () => _plans.createPlan(
        _practiceId,
        id: id,
        patientId: patientId,
        title: title,
      ),
    );
    return created ? id : null;
  }

  Future<bool> accept(TreatmentPlan plan) =>
      _write(() => _plans.acceptPlan(plan.id));

  Future<bool> cancel(TreatmentPlan plan) =>
      _write(() => _plans.cancelPlan(plan.id));

  /// [item] comes without its id.
  Future<bool> addItem(String planId, TreatmentItem item) => _write(
    () => _plans.addItem(
      _practiceId,
      planId,
      TreatmentItem(
        id: _newId(),
        label: item.label,
        serviceId: item.serviceId,
        tooth: item.tooth,
        surfaces: item.surfaces,
        price: item.price,
      ),
    ),
  );

  /// To the plan in progress, or to a new one named [title].
  Future<bool> addToPatient(
    String patientId,
    TreatmentItem item, {
    required String title,
  }) async {
    final open = state.plans
        ?.where((plan) => plan.patientId == patientId && plan.isOpen)
        .firstOrNull;
    final planId = open?.id ?? await createPlan(patientId, title);
    return planId != null && await addItem(planId, item);
  }

  Future<bool> changeStatus(TreatmentItem item, ItemStatus status) =>
      _write(() => _plans.changeItemStatus(_practiceId, item.id, status));

  Future<bool> _write(Future<Result<void>> Function() action) async {
    final result = await action();
    if (!isClosed) emit(state.copyWith(writeFailed: result is Err));
    return result is Ok;
  }

  @override
  Future<void> close() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    return super.close();
  }
}
