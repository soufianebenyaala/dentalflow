import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/medical_records/data/audit_source.dart';
import 'package:dentalflow/features/medical_records/data/local_consultation_repository.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalConsultationRepository consultations;
  final audit = _Audit();

  setUp(() async {
    account = await OfflineAccount.open();
    consultations = LocalConsultationRepository(
      account.workspace,
      audit,
      now: () => DateTime.utc(2027, 1, 11, 9),
    );
    await account.db
        .into(account.db.patients)
        .insert(
          PatientsCompanion.insert(
            id: 'p1',
            practiceId: practiceId,
            fullName: 'Amira Ben Salah',
          ),
        );
  });
  tearDown(() => account.close());

  final draft = Consultation(
    id: 'c1',
    patientId: 'p1',
    dentistId: offlineDentist,
    appointmentId: 'a1',
    consultedAt: DateTime.utc(2027, 1, 11, 10, 30),
    texts: const {ConsultationField.symptoms: 'Sensibilité'},
  );

  Future<Consultation> stored() async =>
      (await consultations.watch(practiceId, 'c1').first)!;
  Future<Result<void>> save(Consultation next, Consultation? base) =>
      consultations.save(practiceId, next, base: base);

  test('a text saved many times leaves as one change', () async {
    await save(draft, null);
    var base = draft;
    for (final text in ['C', 'Ca', 'Carie']) {
      final next = base.withText(ConsultationField.diagnosis, text);
      expect(await save(next, base), isA<Ok<void>>());
      base = next;
    }
    expect(await account.workspace.waitingChanges(), 1);
    final read = await stored();
    expect(read.text(ConsultationField.diagnosis), 'Carie');
    expect(read.patientName, 'Amira Ben Salah');
    expect(read.consultedAt, draft.consultedAt);

    // Once the entry was sent, a new one follows it.
    final batch = await account.workspace.services.store.takeBatch();
    expect(batch.single.patch, contains('Carie'));
    await save(base.withText(ConsultationField.notes, 'x'), base);
    expect(await account.workspace.waitingChanges(), 2);
  });

  test('a field changed by somebody else is left alone', () async {
    await save(draft, null);
    final base = await stored();
    await save(base.withText(ConsultationField.notes, 'reçu'), base);
    await save(base.withText(ConsultationField.diagnosis, 'Carie'), base);
    expect((await stored()).text(ConsultationField.notes), 'reçu');
  });

  test('finalized is locked', () async {
    await save(draft, null);
    final base = await stored();
    final complete = base.withText(ConsultationField.diagnosis, 'Carie');
    await save(complete.copyWith(status: ConsultationStatus.finalized), base);
    expect((await stored()).isFinalized, isTrue);
    expect(await consultations.watchDrafts(practiceId).first, isEmpty);
    expect(await save(draft, base), isA<Err<void>>());
    expect(await consultations.deleteDraft('c1'), isA<Err<void>>());
  });

  test('a draft is found by its appointment and can be deleted', () async {
    await save(draft, null);
    expect((await consultations.ofAppointment(practiceId, 'a1'))?.id, 'c1');
    await consultations.deleteDraft('c1');
    expect(await consultations.ofAppointment(practiceId, 'a1'), isNull);
    expect(await consultations.watchOfPatient(practiceId, 'p1').first, isEmpty);
  });

  test('the changes come from the server with names', () async {
    audit.answer = Ok([
      (
        action: 'update',
        actorId: userId,
        at: DateTime.utc(2027, 1, 11, 9, 41),
        fields: {'diagnosis', 'finalized_at', 'status'},
      ),
      (
        action: 'insert',
        actorId: userId,
        at: DateTime.utc(2027, 1, 11, 9, 31),
        fields: {'symptoms'},
      ),
    ]);
    final changes = (await consultations.changes(
      practiceId,
      'c1',
    ) as Ok<List<ConsultationChange>>).value;
    expect(changes.map((c) => c.kind), [
      ChangeKind.finalized,
      ChangeKind.opened,
    ]);
    expect(changes.first.author, 'Dr Mansouri');
    expect(changes.first.at, DateTime.utc(2027, 1, 11, 10, 41));

    audit.answer = const Err(NetworkFailure());
    expect(
      await consultations.changes(practiceId, 'c1'),
      isA<Err<List<ConsultationChange>>>(),
    );
  });
}

class _Audit implements AuditSource {
  Result<List<AuditEntry>> answer = const Ok([]);

  @override
  Future<Result<List<AuditEntry>>> read(
    String practiceId,
    String table,
    String id,
  ) async => answer;
}
