import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/features/prescriptions/domain/medication.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription_repository.dart';
import 'package:drift/drift.dart';

class LocalPrescriptionRepository
    implements PrescriptionRepository, MedicationRepository {
  const LocalPrescriptionRepository(this._workspace, {required this._now});

  static const _lockedCode = 'prescription_locked';

  final AccountWorkspace _workspace;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;

  @override
  Stream<List<Prescription>> watchAll(String practiceId, {String? patientId}) =>
      _watch(
        practiceId,
        (p) => patientId == null
            ? const Constant(true)
            : p.patientId.equals(patientId),
      );

  @override
  Stream<Prescription?> watch(String practiceId, String id) =>
      _watch(practiceId, (p) => p.id.equals(id)).map((all) => all.firstOrNull);

  @override
  Future<Prescription?> ofConsultation(String practiceId, String id) async =>
      (await _read(practiceId, (p) => p.consultationId.equals(id))).firstOrNull;

  Stream<List<Prescription>> _watch(
    String practiceId,
    Expression<bool> Function($PrescriptionsTable table) test,
  ) {
    final db = _db;
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {db.prescriptions, db.prescriptionItems, db.patients},
        )
        .watch()
        .asyncMap((_) => _read(practiceId, test));
  }

  Future<List<Prescription>> _read(
    String practiceId,
    Expression<bool> Function($PrescriptionsTable table) test,
  ) async {
    final (parents, lines) = (_db.prescriptions, _db.prescriptionItems);
    final chosen =
        parents.practiceId.equals(practiceId) &
        parents.deletedAt.isNull() &
        test(parents);
    final parentRows =
        await (_db.select(parents).join([
                innerJoin(
                  _db.patients,
                  _db.patients.id.equalsExp(parents.patientId) &
                      _db.patients.deletedAt.isNull(),
                ),
              ])
              ..where(chosen)
              ..orderBy([
                OrderingTerm.desc(parents.prescribedOn),
                OrderingTerm.desc(parents.createdAt),
              ]))
            .get();
    final lineRows =
        await (_db.select(lines).join([
                innerJoin(
                  parents,
                  parents.id.equalsExp(lines.prescriptionId),
                  useColumns: false,
                ),
              ])
              ..where(chosen & lines.deletedAt.isNull())
              ..orderBy([OrderingTerm.asc(lines.position)]))
            .get();
    final byParent = <String, List<PrescriptionItem>>{};
    for (final result in lineRows) {
      final row = result.readTable(lines);
      (byParent[row.prescriptionId] ??= []).add(
        PrescriptionItem(
          id: row.id,
          medicationId: row.medicationId,
          name: row.name,
          dose: row.dose ?? '',
          timesPerDay: int.tryParse(row.frequency ?? ''),
          days: row.durationDays,
          instructions: row.instructions ?? '',
        ),
      );
    }
    return [
      for (final result in parentRows)
        if (result.readTable(parents) case final row)
          Prescription(
            id: row.id,
            patientId: row.patientId,
            patientName: result.readTable(_db.patients).fullName,
            dentistId: row.dentistId,
            consultationId: row.consultationId,
            prescribedOn: row.prescribedOn,
            language: row.language == PrescriptionLanguage.arabic.code
                ? PrescriptionLanguage.arabic
                : PrescriptionLanguage.french,
            instructions: row.instructions ?? '',
            isFinalized: row.status == 'finalized',
            items: byParent[row.id] ?? const [],
          ),
    ];
  }

  @override
  Future<Prescriber?> prescriber(String practiceId, {String? dentistId}) async {
    final members = _db.practiceMembers;
    final rows =
        await (_db.select(members)
              ..where(
                (m) =>
                    m.practiceId.equals(practiceId) &
                    m.role.equals('dentist') &
                    m.deletedAt.isNull(),
              )
              ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
            .get();
    final dentist = dentistId != null
        ? rows.where((m) => m.id == dentistId).firstOrNull
        : rows
                  .where((m) => m.userId == _workspace.services.accountId)
                  .firstOrNull ??
              rows.firstOrNull;
    final practice = await (_db.select(
      _db.practices,
    )..where((p) => p.id.equals(practiceId))).getSingleOrNull();
    if (dentist == null || practice == null) return null;
    return Prescriber(
      dentistId: dentist.id,
      name: dentist.displayName,
      licenseNumber: dentist.licenseNumber,
      practiceName: practice.name,
      address: practice.address,
      region: practice.region,
      phone: practice.phone,
    );
  }

  static String? _orNull(String text) =>
      text.trim().isEmpty ? null : text.trim();

  @override
  Future<Result<void>> save(String practiceId, Prescription next) =>
      _write(() async {
        final (store, parents, lines) = (
          _workspace.services.store,
          _db.prescriptions,
          _db.prescriptionItems,
        );
        final row = await _parent(next.id);
        if (row?.status == 'finalized') {
          return const Err(ValidationFailure(_lockedCode));
        }
        if (row == null) {
          await store.insert(
            parents,
            PrescriptionsCompanion.insert(
              id: next.id,
              practiceId: practiceId,
              patientId: next.patientId,
              dentistId: next.dentistId,
              consultationId: Value(next.consultationId),
              prescribedOn: next.prescribedOn,
              language: Value(next.language.code),
              instructions: Value(_orNull(next.instructions)),
            ),
          );
        } else {
          await store.update(
            parents,
            next.id,
            PrescriptionsCompanion(
              language: Value(next.language.code),
              instructions: Value(_orNull(next.instructions)),
            ),
            mergeWithLast: true,
          );
        }

        final known = {
          for (final line
              in await (_db.select(lines)..where(
                    (l) =>
                        l.prescriptionId.equals(next.id) & l.deletedAt.isNull(),
                  ))
                  .get())
            line.id: line,
        };
        for (final (position, item) in next.written.indexed) {
          final line = known.remove(item.id);
          final values = PrescriptionItemsCompanion(
            medicationId: Value(item.medicationId),
            name: Value(item.name.trim()),
            dose: Value(_orNull(item.dose)),
            frequency: Value(item.timesPerDay?.toString()),
            durationDays: Value(item.days),
            instructions: Value(_orNull(item.instructions)),
            position: Value(position),
          );
          if (line == null) {
            await store.insert(
              lines,
              values.copyWith(
                id: Value(item.id),
                practiceId: Value(practiceId),
                prescriptionId: Value(next.id),
              ),
            );
          } else {
            await store.update(lines, item.id, values, mergeWithLast: true);
          }
        }
        for (final id in known.keys) {
          await store.update(
            lines,
            id,
            PrescriptionItemsCompanion(deletedAt: Value(_now())),
          );
        }

        // Last, and apart: the server refuses the lines of a locked one.
        if (next.isFinalized) {
          await store.update(
            parents,
            next.id,
            PrescriptionsCompanion(
              status: const Value('finalized'),
              finalizedAt: Value(_now()),
            ),
          );
        }
        return const Ok(null);
      });

  @override
  Future<Result<void>> deleteDraft(String id) => _write(() async {
    if ((await _parent(id))?.status == 'finalized') {
      return const Err(ValidationFailure(_lockedCode));
    }
    await _workspace.services.store.update(
      _db.prescriptions,
      id,
      PrescriptionsCompanion(deletedAt: Value(_now())),
    );
    return const Ok(null);
  });

  Future<PrescriptionRow?> _parent(String id) => (_db.select(
    _db.prescriptions,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  @override
  Stream<List<Medication>> watchMedications(String practiceId) {
    final db = _db;
    return (db.select(db.medications)
          ..where(
            (m) =>
                m.practiceId.equals(practiceId) &
                m.isActive.equals(true) &
                m.deletedAt.isNull(),
          )
          ..orderBy([(m) => OrderingTerm.asc(m.name.lower())]))
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              Medication(
                id: row.id,
                name: row.name,
                drugClass: row.drugClass,
                contraindicatedFor: row.contraindicatedFor.toSet(),
                defaultDose: row.defaultDose,
              ),
          ],
        );
  }

  @override
  Future<Result<void>> addMedication(
    String practiceId,
    Medication medication,
  ) => _write(() async {
    await _workspace.services.store.insert(
      _db.medications,
      MedicationsCompanion.insert(
        id: medication.id,
        practiceId: practiceId,
        name: medication.name.trim(),
        drugClass: Value(medication.drugClass),
        contraindicatedFor: Value(medication.contraindicatedFor.toList()),
        defaultDose: Value(medication.defaultDose),
      ),
    );
    return const Ok(null);
  });

  Future<Result<void>> _write(Future<Result<void>> Function() action) async {
    try {
      return await _db.transaction(action);
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}
