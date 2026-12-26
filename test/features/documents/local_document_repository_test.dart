import 'dart:typed_data';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/sync/file_transfer.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/features/documents/data/local_document_repository.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_documents.dart';
import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalDocumentRepository documents;

  setUp(() async {
    account = await OfflineAccount.open();
    documents = LocalDocumentRepository(
      account.workspace,
      now: () => DateTime.utc(2027, 1, 11, 9),
    );
    await account.workspace.services.store.insert(
      account.db.patients,
      PatientsCompanion.insert(
        id: 'p1',
        practiceId: practiceId,
        fullName: 'Amira Ben Salah',
      ),
    );
  });
  tearDown(() => account.close());

  Future<Result<void>> add(String id, {DateTime? day}) => documents.add(
    practiceId,
    id: id,
    patientId: 'p1',
    kind: DocumentKind.xray,
    title: ' Panoramique ',
    day: day ?? DateTime.utc(2027, 1, 11),
    format: FileFormat.png,
    bytes: png,
  );
  Future<List<PatientDocument>> read() =>
      documents.watchOfPatient(practiceId, 'p1').first;
  Future<void> synchronize() async {
    await account.workspace.services.engine.run();
    await account.workspace.services.files.run();
  }

  /// As if another device had added it.
  Future<void> forgetFile(String id) => (account.db.delete(
    account.db.documentFiles,
  )..where((f) => f.documentId.equals(id))).go();

  test('is readable at once, the latest first', () async {
    expect(await add('old', day: DateTime.utc(2025)), isA<Ok<void>>());
    await add('new');
    final all = await read();
    expect(all.map((d) => d.id), ['new', 'old']);
    expect(all.first.title, 'Panoramique');
    expect(all.first.place, FilePlace.waiting);
    expect(all.first.sizeBytes, png.length);
    expect(all.first.addedBy, isNotNull);
    expect((await documents.open('new') as Ok<Uint8List>).value, png);
  });

  test('the file follows its record, once', () async {
    await add('d');
    // The server refuses the file of a document it does not know.
    await account.workspace.services.files.run();
    expect(account.files.stored, isEmpty);
    expect(await account.workspace.waitingChanges(), 3);

    await synchronize();
    expect(account.files.stored, {'$practiceId/p1/d': png});
    expect((await read()).single.place, FilePlace.device);
    await synchronize();
    expect(await account.workspace.waitingChanges(), 0);
    expect(account.server.table('documents')['d']!['uploaded_at'], isNotNull);

    account.files.stored.clear();
    await synchronize();
    expect(account.files.stored, isEmpty);
  });

  test('a cut line loses nothing', () async {
    await add('d');
    account.files.failure = const SyncException(SyncProblem.unreachable);
    await expectLater(synchronize(), throwsA(isA<SyncException>()));
    expect((await read()).single.place, FilePlace.waiting);
    account.files.failure = null;
    await synchronize();
    expect(account.files.stored, hasLength(1));
  });

  test('a file of another device is read once, then stays', () async {
    await add('d');
    await synchronize();
    await forgetFile('d');
    expect((await read()).single.place, FilePlace.online);

    account.files.failure = const SyncException(SyncProblem.unreachable);
    final offline = await documents.open('d') as Err<Uint8List>;
    expect(offline.failure, isA<NetworkFailure>());

    account.files.failure = null;
    expect((await documents.open('d') as Ok<Uint8List>).value, png);
    account.files.failure = const SyncException(SyncProblem.unreachable);
    expect(await documents.open('d'), isA<Ok<Uint8List>>());
    expect((await read()).single.place, FilePlace.device);
  });

  test('the files of the expected patients come by themselves', () async {
    await add('d');
    await synchronize();
    await forgetFile('d');
    Future<FilePlace> afterKeeping() async {
      await account.workspace.services.files.keepExpected();
      return (await read()).single.place;
    }

    Future<void> expectPatient(String id, Duration when, String status) =>
        account.workspace.services.store.insert(
          account.db.appointments,
          AppointmentsCompanion.insert(
            id: id,
            practiceId: practiceId,
            patientId: 'p1',
            dentistId: offlineDentist,
            startsAt: DateTime.now().add(when),
            durationMinutes: 30,
            status: Value(status),
          ),
        );
    await expectPatient('later', const Duration(days: 4), 'planned');
    await expectPatient('cancelled', const Duration(hours: 2), 'cancelled');
    expect(await afterKeeping(), FilePlace.online);

    await expectPatient('soon', const Duration(hours: 2), 'planned');
    account.files.failure = const SyncException(SyncProblem.unreachable);
    expect(await afterKeeping(), FilePlace.online);
    account.files.failure = null;
    expect(await afterKeeping(), FilePlace.device);
  });

  test('a damaged file is refused', () async {
    await add('d');
    await synchronize();
    await forgetFile('d');
    account.files.stored[account.files.stored.keys.single] = pdf;
    expect(await documents.open('d'), isA<Err<Uint8List>>());
    expect((await read()).single.place, FilePlace.online);
  });

  test('a document whose file was never sent says so', () async {
    await add('d');
    await forgetFile('d');
    expect((await read()).single.place, FilePlace.elsewhere);
  });

  test('can be renamed, annotated and removed', () async {
    await add('d');
    await documents.edit('d', title: 'Rétro 16', caption: 'Lésion sur 16');
    expect((await read()).single.caption, 'Lésion sur 16');
    await documents.edit('d', caption: ' ');
    expect((await read()).single.title, 'Rétro 16');
    expect((await read()).single.caption, isEmpty);
    await documents.remove('d');
    expect(await read(), isEmpty);
    expect(await account.db.select(account.db.documentFiles).get(), isEmpty);
  });

  test('the file of a document removed elsewhere is forgotten', () async {
    await add('d');
    await synchronize();
    await (account.db.update(account.db.documents)
          ..where((d) => d.id.equals('d')))
        .write(DocumentsCompanion(deletedAt: Value(DateTime.utc(2027))));
    await account.workspace.services.files.run();
    expect(await account.db.select(account.db.documentFiles).get(), isEmpty);
  });

  test('a file is known by its content', () {
    expect(FileFormat.of(png), FileFormat.png);
    expect(FileFormat.of(pdf), FileFormat.pdf);
    expect(FileFormat.of(Uint8List.fromList([1, 2, 3, 4, 5])), isNull);
    expect(FileFormat.of(Uint8List(0)), isNull);
    expect(FileTransfer.hashOf(png), hasLength(64));
  });
}
