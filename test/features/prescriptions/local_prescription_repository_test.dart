import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/prescriptions/data/local_prescription_repository.dart';
import 'package:dentalflow/features/prescriptions/domain/medication.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalPrescriptionRepository prescriptions;

  setUp(() async {
    account = await OfflineAccount.open();
    prescriptions = LocalPrescriptionRepository(
      account.workspace,
      now: () => DateTime.utc(2027, 1, 11, 9),
    );
    await account.addPatient('p1', 'Amira Ben Salah');
  });
  tearDown(() => account.close());

  final draft = Prescription(
    id: 'rx',
    patientId: 'p1',
    patientName: 'Amira Ben Salah',
    dentistId: offlineDentist,
    prescribedOn: DateTime.utc(2027, 1, 11),
    items: const [
      PrescriptionItem(id: 'a', name: 'Paracétamol 1 g', dose: '1 comprimé'),
      PrescriptionItem(id: 'b', name: 'Ibuprofène', timesPerDay: null),
      PrescriptionItem(id: 'c'),
    ],
  );
  Future<Prescription?> read() => prescriptions.watch(practiceId, 'rx').first;

  test('lines are added, changed and removed; empty ones are left', () async {
    await prescriptions.save(practiceId, draft);
    expect(await read(), draft.copyWith(items: draft.items.take(2).toList()));
    final waiting = await account.workspace.waitingChanges();
    await prescriptions.save(practiceId, draft);
    expect(await account.workspace.waitingChanges(), waiting);

    final changed = [draft.items[1].copyWith(dose: '1 gélule')];
    await prescriptions.save(practiceId, draft.copyWith(items: changed));
    expect((await read())!.items, changed);
  });

  test('a finalized one is locked', () async {
    await prescriptions.save(practiceId, draft.copyWith(isFinalized: true));
    expect((await read())!.isFinalized, isTrue);
    expect(
      await prescriptions.save(practiceId, draft.copyWith(items: const [])),
      isA<Err<void>>(),
    );
    expect(await prescriptions.deleteDraft('rx'), isA<Err<void>>());
    expect((await read())!.items, hasLength(2));
  });

  test('the list of the practice does not change what was written', () async {
    await prescriptions.addMedication(
      practiceId,
      const Medication(
        id: 'm1',
        name: 'Amoxicilline',
        contraindicatedFor: {'penicillin'},
      ),
    );
    final list = await prescriptions.watchMedications(practiceId).first;
    expect(list.single.contraindicatedFor, {'penicillin'});
    final prescriber = await prescriptions.prescriber(practiceId);
    expect(prescriber!.dentistId, offlineDentist);
  });
}
