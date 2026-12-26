import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/invoice_ledger.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:drift/drift.dart';

class LocalTreatmentRepository
    implements ServiceRepository, TreatmentPlanRepository {
  const LocalTreatmentRepository(this._workspace, {required this._now});

  final AccountWorkspace _workspace;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;

  @override
  Stream<List<CareService>> watchServices(String practiceId) {
    final db = _db;
    return (db.select(db.services)
          ..where(
            (s) =>
                s.practiceId.equals(practiceId) &
                s.isActive.equals(true) &
                s.deletedAt.isNull(),
          )
          ..orderBy([(s) => OrderingTerm.asc(s.name.lower())]))
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              CareService(
                id: row.id,
                name: row.name,
                category: ServiceCategory.of(row.category),
                durationMinutes: row.durationMinutes,
                sessions: row.sessions,
                price: Money(row.priceMillimes),
              ),
          ],
        );
  }

  @override
  Future<Result<void>> saveService(String practiceId, CareService service) =>
      _write(() async {
        final (store, table) = (_workspace.services.store, _db.services);
        final known = await (_db.select(
          table,
        )..where((s) => s.id.equals(service.id))).getSingleOrNull();
        final values = ServicesCompanion(
          name: Value(service.name.trim()),
          category: Value(service.category.code),
          durationMinutes: Value(service.durationMinutes),
          sessions: Value(service.sessions),
          priceMillimes: Value(service.price.millimes),
        );
        if (known != null) {
          await store.update(table, service.id, values);
        } else {
          await store.insert(
            table,
            values.copyWith(
              id: Value(service.id),
              practiceId: Value(practiceId),
            ),
          );
        }
      });

  @override
  Future<Result<void>> archiveService(String id) => _write(
    () => _workspace.services.store.update(
      _db.services,
      id,
      const ServicesCompanion(isActive: Value(false)),
    ),
  );

  @override
  Stream<List<TreatmentPlan>> watchPlans(
    String practiceId, {
    String? patientId,
  }) {
    final db = _db;
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            db.treatmentPlans,
            db.treatmentItems,
            db.patients,
            db.services,
            db.practiceMembers,
            ...InvoiceLedger.tables(db),
          },
        )
        .watch()
        .asyncMap((_) => _read(practiceId, patientId));
  }

  Future<List<TreatmentPlan>> _read(
    String practiceId,
    String? patientId,
  ) async {
    final (plans, items) = (_db.treatmentPlans, _db.treatmentItems);
    var chosen =
        plans.practiceId.equals(practiceId) &
        plans.deletedAt.isNull() &
        plans.status.isNotValue('cancelled');
    if (patientId != null) chosen &= plans.patientId.equals(patientId);

    final planRows =
        await (_db.select(plans).join([
                innerJoin(
                  _db.patients,
                  _db.patients.id.equalsExp(plans.patientId) &
                      _db.patients.deletedAt.isNull(),
                ),
              ])
              ..where(chosen)
              ..orderBy([OrderingTerm.desc(plans.createdAt)]))
            .get();
    final itemRows =
        await (_db.select(items).join([
                innerJoin(
                  plans,
                  plans.id.equalsExp(items.planId),
                  useColumns: false,
                ),
                leftOuterJoin(
                  _db.services,
                  _db.services.id.equalsExp(items.serviceId),
                ),
                leftOuterJoin(
                  _db.practiceMembers,
                  _db.practiceMembers.id.equalsExp(items.dentistId),
                ),
              ])
              ..where(
                chosen &
                    items.deletedAt.isNull() &
                    items.status.isNotValue(ItemStatus.cancelled.code),
              )
              ..orderBy([
                OrderingTerm.asc(items.position),
                OrderingTerm.asc(items.createdAt),
              ]))
            .get();
    final paid = await InvoiceLedger(_db).paidByPlan(practiceId);
    final byPlan = <String, List<TreatmentItem>>{};
    for (final result in itemRows) {
      final row = result.readTable(items);
      (byPlan[row.planId] ??= []).add(
        TreatmentItem(
          id: row.id,
          label: row.label,
          serviceId: row.serviceId,
          durationMinutes: result
              .readTableOrNull(_db.services)
              ?.durationMinutes,
          dentistName: result.readTableOrNull(_db.practiceMembers)?.displayName,
          tooth: row.tooth == null ? null : Tooth(row.tooth!),
          surfaces: {for (final code in row.surfaces) ?ToothSurface.of(code)},
          price: Money(row.priceMillimes),
          status: ItemStatus.of(row.status),
          createdAt: row.createdAt,
          completedAt: row.completedAt,
        ),
      );
    }
    return [
      for (final result in planRows)
        if (result.readTable(plans) case final row)
          TreatmentPlan(
            id: row.id,
            patientId: row.patientId,
            patientName: result.readTable(_db.patients).fullName,
            title: row.title,
            acceptedAt: row.acceptedAt,
            items: byPlan[row.id] ?? const [],
            paid: paid[row.id] ?? Money.zero,
            createdAt: row.createdAt,
          ),
    ];
  }

  @override
  Future<Result<void>> createPlan(
    String practiceId, {
    required String id,
    required String patientId,
    required String title,
  }) => _write(
    () => _workspace.services.store.insert(
      _db.treatmentPlans,
      TreatmentPlansCompanion.insert(
        id: id,
        practiceId: practiceId,
        patientId: patientId,
        title: title.trim(),
      ),
    ),
  );

  @override
  Future<Result<void>> renamePlan(String id, String title) =>
      _updatePlan(id, TreatmentPlansCompanion(title: Value(title.trim())));

  @override
  Future<Result<void>> acceptPlan(String id) => _updatePlan(
    id,
    TreatmentPlansCompanion(
      status: const Value('accepted'),
      acceptedAt: Value(_now()),
    ),
  );

  @override
  Future<Result<void>> cancelPlan(String id) => _updatePlan(
    id,
    const TreatmentPlansCompanion(status: Value('cancelled')),
  );

  Future<Result<void>> _updatePlan(String id, TreatmentPlansCompanion values) =>
      _write(
        () => _workspace.services.store.update(_db.treatmentPlans, id, values),
      );

  @override
  Future<Result<void>> addItem(
    String practiceId,
    String planId,
    TreatmentItem item,
  ) => _write(() async {
    final table = _db.treatmentItems;
    final last = table.position.max();
    final position =
        await (_db.selectOnly(table)
              ..addColumns([last])
              ..where(table.planId.equals(planId)))
            .map((row) => row.read(last))
            .getSingle();
    await _workspace.services.store.insert(
      table,
      TreatmentItemsCompanion.insert(
        id: item.id,
        practiceId: practiceId,
        planId: planId,
        serviceId: Value(item.serviceId),
        label: item.label.trim(),
        tooth: Value(item.tooth?.number),
        surfaces: Value([
          for (final surface in ToothSurface.values)
            if (item.surfaces.contains(surface)) surface.code,
        ]),
        priceMillimes: Value(item.price.millimes),
        position: Value((position ?? -1) + 1),
      ),
    );
  });

  @override
  Future<Result<void>> changeItemStatus(
    String practiceId,
    String id,
    ItemStatus status,
  ) => _write(() async {
    final done = status == ItemStatus.done;
    final dentistId = done ? await _dentistId(practiceId) : null;
    await _workspace.services.store.update(
      _db.treatmentItems,
      id,
      TreatmentItemsCompanion(
        status: Value(status.code),
        completedAt: Value(done ? _now() : null),
        dentistId: Value.absentIfNull(dentistId),
      ),
    );
  });

  /// Null when an assistant or a secretary is signed in.
  Future<String?> _dentistId(String practiceId) async {
    final members = _db.practiceMembers;
    final row =
        await (_db.select(members)
              ..where(
                (m) =>
                    m.practiceId.equals(practiceId) &
                    m.userId.equals(_workspace.services.accountId) &
                    m.role.equals('dentist') &
                    m.deletedAt.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    return row?.id;
  }

  Future<Result<void>> _write(Future<void> Function() action) async {
    try {
      await _db.transaction(action);
      return const Ok(null);
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}
