import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';

/// The catalogue of the design.
const designCatalog = [
  CareService(
    id: 's1',
    name: 'Consultation et contrôle',
    category: ServiceCategory.prevention,
    price: Money(40000),
  ),
  CareService(
    id: 's2',
    name: 'Détartrage',
    category: ServiceCategory.prevention,
    durationMinutes: 45,
    price: Money(80000),
  ),
  CareService(
    id: 's3',
    name: 'Obturation composite',
    durationMinutes: 45,
    price: Money(120000),
  ),
  CareService(
    id: 's4',
    name: 'Couronne céramique',
    category: ServiceCategory.prosthesis,
    durationMinutes: 60,
    sessions: 2,
    price: Money(560000),
  ),
];

/// The plan of the design: two treatments out of five are done, 445,000 DT.
final amiraPlan = TreatmentPlan(
  id: 'plan1',
  patientId: 'amira',
  patientName: 'Amira Ben Salah',
  title: 'Soins conservateurs',
  createdAt: DateTime.utc(2027, 1, 4, 9),
  items: [
    TreatmentItem(
      id: 'i1',
      label: 'Détartrage',
      price: const Money(80000),
      status: ItemStatus.done,
      completedAt: DateTime.utc(2027, 1, 7, 9),
    ),
    TreatmentItem(
      id: 'i2',
      label: 'Radiographie panoramique',
      price: const Money(35000),
      status: ItemStatus.done,
      completedAt: DateTime.utc(2027, 1, 5, 9),
    ),
    TreatmentItem(
      id: 'i3',
      label: 'Obturation composite',
      durationMinutes: 45,
      tooth: const Tooth(16),
      surfaces: const {ToothSurface.occlusal, ToothSurface.mesial},
      price: const Money(120000),
      status: ItemStatus.inProgress,
      createdAt: DateTime.utc(2027, 1, 4, 9),
    ),
    const TreatmentItem(
      id: 'i4',
      label: 'Obturation composite',
      tooth: Tooth(37),
      price: Money(120000),
    ),
    const TreatmentItem(
      id: 'i5',
      label: 'Obturation composite',
      tooth: Tooth(24),
      price: Money(90000),
    ),
  ],
);

class FakeTreatments implements ServiceRepository, TreatmentPlanRepository {
  FakeTreatments({
    List<CareService> services = const [],
    List<TreatmentPlan> plans = const [],
  }) : services = [...services],
       plans = [...plans];

  List<CareService> services;
  List<TreatmentPlan> plans;
  Result<void> answer = const Ok(null);
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = () async => unawaited(changes.cancel());
  });

  Result<void> _do(void Function() action) {
    if (answer case Err()) return answer;
    action();
    _changes.add(null);
    return answer;
  }

  TreatmentPlan planOf(String id) => plans.firstWhere((plan) => plan.id == id);

  void _replace(
    TreatmentPlan plan, {
    List<TreatmentItem>? items,
    DateTime? acceptedAt,
    String? title,
  }) => plans = [
    for (final other in plans)
      if (other.id != plan.id)
        other
      else
        TreatmentPlan(
          id: plan.id,
          patientId: plan.patientId,
          patientName: plan.patientName,
          title: title ?? plan.title,
          createdAt: plan.createdAt,
          acceptedAt: acceptedAt ?? plan.acceptedAt,
          items: items ?? plan.items,
        ),
  ];

  @override
  Stream<List<CareService>> watchServices(String practiceId) =>
      _watch(() => [...services]);

  @override
  Future<Result<void>> saveService(
    String practiceId,
    CareService service,
  ) async => _do(
    () => services = [
      for (final other in services)
        if (other.id != service.id) other,
      service,
    ],
  );

  @override
  Future<Result<void>> archiveService(String id) async => _do(
    () => services = [
      for (final service in services)
        if (service.id != id) service,
    ],
  );

  @override
  Stream<List<TreatmentPlan>> watchPlans(
    String practiceId, {
    String? patientId,
  }) => _watch(
    () => [
      for (final plan in plans)
        if (patientId == null || plan.patientId == patientId) plan,
    ],
  );

  @override
  Future<Result<void>> createPlan(
    String practiceId, {
    required String id,
    required String patientId,
    required String title,
  }) async => _do(
    () => plans = [
      TreatmentPlan(
        id: id,
        patientId: patientId,
        patientName: 'Amira Ben Salah',
        title: title,
      ),
      ...plans,
    ],
  );

  @override
  Future<Result<void>> renamePlan(String id, String title) async =>
      _do(() => _replace(planOf(id), title: title));

  @override
  Future<Result<void>> acceptPlan(String id) async => _do(
    () => _replace(planOf(id), acceptedAt: DateTime.utc(2027, 1, 11, 9, 52)),
  );

  @override
  Future<Result<void>> cancelPlan(String id) async => _do(
    () => plans = [
      for (final plan in plans)
        if (plan.id != id) plan,
    ],
  );

  @override
  Future<Result<void>> addItem(
    String practiceId,
    String planId,
    TreatmentItem item,
  ) async => _do(() {
    final plan = planOf(planId);
    _replace(plan, items: [...plan.items, item]);
  });

  @override
  Future<Result<void>> changeItemStatus(
    String practiceId,
    String id,
    ItemStatus status,
  ) async => _do(() {
    final plan = plans.firstWhere((p) => p.items.any((i) => i.id == id));
    _replace(
      plan,
      items: [
        for (final item in plan.items)
          if (item.id != id)
            item
          else if (status != ItemStatus.cancelled)
            item.withStatus(
              status,
              completedAt: status == ItemStatus.done
                  ? DateTime.utc(2027, 1, 11, 10)
                  : null,
            ),
      ],
    );
  });
}
