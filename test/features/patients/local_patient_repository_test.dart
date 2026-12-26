import 'dart:async';
import 'dart:io';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/database_opener.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/patients/data/local_patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_draft.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import '../../support/fake_files.dart';
import '../../support/fake_server.dart';
import '../../support/sync_harness.dart';

class _Keys implements DatabaseKeyStore {
  final _keys = <String, String>{};

  @override
  Future<void> delete(String accountId) async => _keys.remove(accountId);

  @override
  Future<String?> read(String accountId) async => _keys[accountId];

  @override
  Future<void> write(String accountId, String key) async =>
      _keys[accountId] = key;
}

const _names = {
  KnownAllergy.penicillin: 'Pénicilline',
  KnownAllergy.latex: 'Latex',
  KnownAllergy.anesthetics: 'Anesthésiques',
};

const _draft = PatientDraft(
  id: 'p1',
  fullName: ' Amira Ben Salah ',
  birthDate: '06/05/1992',
  phone: '+216 20 000 118',
  knownAllergies: {KnownAllergy.penicillin},
  medication: 'Metformine\n\nRamipril',
);

/// The real local database and queue, without a network.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory directory;
  late FakeServer server;
  late AccountWorkspace workspace;
  late LocalPatientRepository patients;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('patients');
    server = FakeServer()..addMember(practiceId);
    workspace = AccountWorkspace(
      opener: DatabaseOpener(
        directory: directory,
        keys: _Keys(),
        now: DateTime.now,
      ),
      remote: server,
      files: FakeFiles(),
      connectivity: () => const Stream.empty(),
      newId: const Uuid().v4,
      now: DateTime.now,
    );
    await workspace.open(userId);
    await workspace.services.engine.refreshMemberships();
    patients = LocalPatientRepository(
      workspace,
      newId: const Uuid().v4,
      now: DateTime.now,
    );
  });

  tearDown(() async {
    await workspace.close();
    directory.deleteSync(recursive: true);
  });

  AppDatabase db() => workspace.services.database;

  Future<void> save(PatientDraft draft) async => expect(
    await patients.save(practiceId, draft, allergyNames: _names),
    isA<Ok<void>>(),
  );

  Future<PatientSummary> only() async =>
      (await patients.watchAll(practiceId).first).single;

  test(
    'a patient created offline appears at once, queued with alerts',
    () async {
      final names = StreamIterator(
        patients
            .watchAll(practiceId)
            .map((list) => list.map((s) => s.patient.fullName).toList()),
      );
      await names.moveNext();
      expect(names.current, isEmpty);
      await save(_draft);
      await names.moveNext();
      expect(names.current, ['Amira Ben Salah']);
      await names.cancel();

      final patient = (await only()).patient;
      expect(patient.birthDate, DateTime.utc(1992, 5, 6));
      expect(patient.fileNumber, isNull);
      expect(patient.alerts.map((a) => (a.kind, a.label, a.code)), [
        (AlertKind.allergy, 'Pénicilline', 'penicillin'),
        (AlertKind.medication, 'Metformine', null),
        (AlertKind.medication, 'Ramipril', null),
      ]);
      // The patient and three alerts.
      expect(await workspace.waitingChanges(), 4);
    },
  );

  test('saving again changes only what differs', () async {
    await save(_draft);
    final before = (await only()).patient;
    await save(PatientDraft.of(before));
    expect(await workspace.waitingChanges(), 4);
    expect((await only()).patient, before);

    await save(
      PatientDraft.of(before)
          .copyWith(medication: 'Ramipril')
          .toggleNoKnownAllergies(),
    );
    final after = (await only()).patient;
    expect(after.noKnownAllergies, isTrue);
    expect(after.alerts, [before.alerts.last]);
  });

  test('details of an alert survive a change of the patient', () async {
    await save(_draft);
    final alert = (await only()).patient.alerts.first;
    await workspace.services.store.update(
      db().patientAlerts,
      alert.id,
      const PatientAlertsCompanion(details: Value('Réaction en 2016')),
    );
    await save(
      PatientDraft.of((await only()).patient).copyWith(phone: '98 765 432'),
    );
    final patient = (await only()).patient;
    expect(patient.phone, '98 765 432');
    expect(patient.alerts.first.details, 'Réaction en 2016');
  });

  test('another practice does not see the patient', () async {
    await save(_draft);
    expect(await patients.watchAll('other').first, isEmpty);
    expect(await patients.watch('other', 'p1').first, isNull);
  });

  test('the balance counts issued invoices, the visit those done', () async {
    await save(_draft);
    Future<void> invoice(String id, String status, int total, int paid) async {
      await db()
          .into(db().invoices)
          .insert(
            InvoicesCompanion.insert(
              id: id,
              practiceId: practiceId,
              patientId: 'p1',
              invoiceDate: DateTime.utc(2026, 6, 28),
              status: Value(status),
            ),
          );
      await db()
          .into(db().invoiceItems)
          .insert(
            InvoiceItemsCompanion.insert(
              id: 'l-$id',
              practiceId: practiceId,
              invoiceId: id,
              label: 'Soin',
              unitPriceMillimes: total,
            ),
          );
      if (paid == 0) return;
      await db()
          .into(db().payments)
          .insert(
            PaymentsCompanion.insert(
              id: 'p-$id',
              practiceId: practiceId,
              invoiceId: id,
              amountMillimes: paid,
              method: 'cash',
              paidAt: DateTime.utc(2026, 6, 28),
            ),
          );
    }

    await invoice('i1', 'issued', 200000, 65000);
    await invoice('i2', 'issued', 10000, 0);
    await invoice('i3', 'draft', 500000, 0);
    await invoice('i4', 'cancelled', 500000, 0);

    final done = DateTime.utc(2026, 6, 28, 9);
    Future<void> visit(String id, String status, DateTime at) => db()
        .into(db().appointments)
        .insert(
          AppointmentsCompanion.insert(
            id: id,
            practiceId: practiceId,
            patientId: 'p1',
            dentistId: 'd1',
            startsAt: at,
            durationMinutes: 30,
            status: Value(status),
            reason: const Value('Contrôle'),
          ),
        );
    await visit('a1', 'done', done);
    await visit('a2', 'planned', DateTime.utc(2027));

    final record = (await patients.watch(practiceId, 'p1').first)!;
    expect(record.summary.balance, const Money(145000));
    expect(record.summary.lastVisit, done);
    expect(record.timeline.map((event) => (event.kind, event.label)), [
      (TimelineKind.created, null),
      (TimelineKind.appointment, 'Contrôle'),
    ]);
  });
}
