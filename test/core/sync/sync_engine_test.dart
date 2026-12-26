import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:dentalflow/core/sync/row_codec.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_server.dart';
import '../../support/sync_harness.dart';

void main() {
  late FakeServer server;
  late Device device;

  setUp(() {
    server = FakeServer()..addMember(practiceId);
    device = Device(server);
  });

  tearDown(() => device.db.close());

  Future<void> expectClean() async {
    expect(await device.queue(), isEmpty);
    expect(await device.db.select(device.db.syncShadows).get(), isEmpty);
  }

  group('offline work', () {
    test('a new record is saved with its queue entry', () async {
      final id = await device.addPatient('Amira', phone: '20 000 000');
      expect((await device.patient(id))!.version, 0);
      final entry = (await device.queue()).single;
      expect(entry.isInsert, isTrue);
      expect(entry.patch, contains('Amira'));
    });

    test('a failed save leaves nothing behind', () async {
      final id = await device.addPatient('Amira');
      await expectLater(
        device.store.insert(
          device.db.patients,
          PatientsCompanion.insert(
            id: id,
            practiceId: practiceId,
            fullName: 'Same id',
          ),
        ),
        throwsA(anything),
      );
      expect(await device.queue(), hasLength(1));
      expect((await device.patient(id))!.fullName, 'Amira');
    });

    test('only real changes are queued', () async {
      final id = await device.addPatient('Amira');
      expect(
        await device.edit(
          id,
          const PatientsCompanion(fullName: Value('Amira')),
        ),
        isFalse,
      );
      expect(await device.queue(), hasLength(1));
    });
  });

  group('push', () {
    test(
      'creates, then edits in order, one change of a record per call',
      () async {
        final id = await device.addPatient('Amira');
        await device.edit(id, const PatientsCompanion(phone: Value('1')));
        await device.edit(id, const PatientsCompanion(phone: Value('2')));
        await device.engine.run();
        expect(server.pushes.map((p) => p.length), [1, 1, 1]);
        expect(server.table('patients')[id], containsPair('phone', '2'));
        expect((await device.patient(id))!.version, 3);
        await expectClean();
      },
    );

    test('nothing after a second change of a record overtakes it', () async {
      final a = await device.addPatient('A');
      await device.addPatient('B');
      await device.edit(a, const PatientsCompanion(phone: Value('1')));
      await device.addPatient('C');
      await device.engine.run();
      expect(server.pushes.map((p) => p.length), [2, 2]);
    });

    test('without a network everything stays, then leaves', () async {
      final id = await device.addPatient('Amira');
      server.failure = SyncProblem.unreachable;
      await expectLater(device.engine.run(), throwsA(isA<SyncException>()));
      expect(await device.queue(), hasLength(1));
      expect(await device.store.lastSuccess(), isNull);
      server.failure = null;
      await device.engine.run();
      expect(server.table('patients'), contains(id));
      expect(await device.store.lastSuccess(), isNotNull);
      await expectClean();
    });

    test('a lost answer does not apply the change twice', () async {
      final id = await device.addPatient('Amira');
      server.loseNextAnswer = true;
      await expectLater(device.engine.run(), throwsA(isA<SyncException>()));
      await device.engine.run();
      expect(server.table('patients')[id], containsPair('version', 1));
      await expectClean();
    });

    test('a change made while sending is kept and sent', () async {
      final id = await device.addPatient('Amira');
      server.beforePush = () async {
        server.beforePush = null;
        await device.edit(id, const PatientsCompanion(phone: Value('9')));
      };
      await device.engine.run();
      expect(server.table('patients')[id], containsPair('phone', '9'));
      expect((await device.patient(id))!.phone, '9');
      await expectClean();
    });

    test('a value adjusted by the server does not create a conflict', () async {
      final id = await device.addPatient('Amira');
      await device.edit(
        id,
        const PatientsCompanion(fullName: Value('Amira B')),
      );
      await device.store.applyResult(
        PushResult(
          opId: (await device.queue()).first.opId,
          status: PushStatus.applied,
          row: {
            'id': id,
            'practice_id': practiceId,
            'full_name': 'AMIRA',
            'version': 1,
          },
        ),
      );
      expect((await device.queue()).single.base, '{"full_name":"AMIRA"}');
      expect((await device.patient(id))!.fullName, 'Amira B');
    });
  });

  group('pull', () {
    ServerRow patient(String id, String name) => {
      'id': id,
      'practice_id': practiceId,
      'full_name': name,
      'birth_date': '1990-02-03',
      'created_at': '2026-12-26T10:00:00.123456+00:00',
    };

    test('downloads every page, with dates intact', () async {
      for (var i = 0; i < 5; i++) {
        server.write('patients', patient('p$i', 'P$i'));
      }
      await device.engine.run();
      final rows = await device.db.select(device.db.patients).get();
      expect(rows, hasLength(5));
      expect(rows.first.birthDate, DateTime.utc(1990, 2, 3));
      expect(
        rows.first.createdAt,
        DateTime.utc(2026, 12, 26, 10, 0, 0, 123, 456),
      );
    });

    test(
      'never replaces a waiting change, but merges the other fields',
      () async {
        server.write('patients', patient('p', 'Amira'));
        await device.engine.run();
        await device.edit('p', const PatientsCompanion(phone: Value('mine')));
        server.write('patients', {'id': 'p', 'full_name': 'Amira Ben Salah'});
        // Received before the change is sent.
        final page = await server.pull(
          practiceId,
          'patients',
          await device.store.cursor(practiceId, 'patients'),
        );
        await device.store.applyPage(practiceId, 'patients', page);
        final row = (await device.patient('p'))!;
        expect((row.fullName, row.phone), ('Amira Ben Salah', 'mine'));
        await device.engine.run();
        expect(server.table('patients')['p'], containsPair('phone', 'mine'));
        await expectClean();
      },
    );

    test('an older answer does not replace a newer one', () async {
      server.write('patients', patient('p', 'v1'));
      final old = await server.pull(practiceId, 'patients', PullCursor.start);
      server.write('patients', {'id': 'p', 'full_name': 'v2'});
      await device.engine.run();
      await device.store.applyPage(practiceId, 'patients', old);
      expect((await device.patient('p'))!.fullName, 'v2');
    });

    test('a column added by a newer server is ignored', () async {
      server.write('patients', {...patient('p', 'Amira'), 'new_column': 1});
      await device.engine.run();
      expect((await device.patient('p'))!.fullName, 'Amira');
    });

    test('a restored server is downloaded again, the queue is kept', () async {
      server
        ..write('patients', patient('p', 'v1'))
        ..write('patients', {'id': 'p', 'full_name': 'v2'});
      await device.engine.run();
      final waiting = await device.addPatient('Waiting');
      server
        ..epoch = 'epoch-2'
        ..table('patients')['p']!['full_name'] = 'v1'
        ..table('patients')['p']!['version'] = 1;
      await device.engine.run();
      expect((await device.patient('p'))!.fullName, 'v1');
      expect(server.table('patients'), contains(waiting));
    });
  });

  group('conflict', () {
    late String id;

    /// Phone changed on both sides, address only here.
    setUp(() async {
      id = await device.addPatient('Amira', phone: '0');
      await device.engine.run();
      await device.edit(
        id,
        const PatientsCompanion(phone: Value('mine'), address: Value('Tunis')),
      );
      server.write('patients', {'id': id, 'phone': 'theirs'});
      await device.engine.run();
    });

    test('nothing is lost and later changes of the record wait', () async {
      final entry = (await device.queue()).single;
      expect(entry.status, QueueStatus.conflict);
      expect(entry.conflictFields, '["phone"]');
      expect((await device.patient(id))!.phone, 'mine');
      final theirs = await device.store.serverVersion('patients', id);
      expect(theirs, containsPair('phone', 'theirs'));
      await device.edit(id, const PatientsCompanion(notes: Value('later')));
      final other = await device.addPatient('Other');
      await device.engine.run();
      expect(server.table('patients')[id]!['notes'], isNull);
      expect(server.table('patients'), contains(other));
    });

    test('keeping mine sends it on top of the other version', () async {
      await device.store.resolveConflict((await device.queue()).single, {
        'phone',
      });
      await device.engine.run();
      expect(server.table('patients')[id], containsPair('phone', 'mine'));
      expect(server.table('patients')[id], containsPair('address', 'Tunis'));
      await expectClean();
    });

    test('keeping theirs still sends the fields without conflict', () async {
      await device.edit(id, const PatientsCompanion(phone: Value('mine 2')));
      await device.store.resolveConflict((await device.queue()).first, {});
      expect((await device.patient(id))!.phone, 'theirs');
      await device.engine.run();
      expect(server.table('patients')[id], containsPair('phone', 'theirs'));
      expect(server.table('patients')[id], containsPair('address', 'Tunis'));
      await expectClean();
    });

    test('the conflict is found again when its answer was lost', () async {
      await device.store.resolveConflict((await device.queue()).single, {
        'phone',
      });
      server
        ..write('patients', {'id': id, 'phone': 'theirs again'})
        ..loseNextAnswer = true;
      await expectLater(device.engine.run(), throwsA(isA<SyncException>()));
      await device.engine.run();
      final entry = (await device.queue()).single;
      expect(entry.status, QueueStatus.conflict);
      expect(entry.conflictFields, '["phone"]');
    });
  });

  group('refusal', () {
    test('stays on the device with its reason, other records go on', () async {
      server.refusals['appointments'] = '23514';
      final patientId = await device.addPatient('Amira');
      await device.store.insert(
        device.db.appointments,
        AppointmentsCompanion.insert(
          id: 'a',
          practiceId: practiceId,
          patientId: patientId,
          dentistId: userId,
          startsAt: DateTime.utc(2027),
          durationMinutes: 30,
        ),
      );
      final later = await device.addPatient('Later');
      await device.engine.run();
      final entry = (await device.queue()).single;
      expect((entry.status, entry.errorCode), (QueueStatus.rejected, '23514'));
      expect(
        await device.db.select(device.db.appointments).get(),
        hasLength(1),
      );
      expect(server.table('patients'), contains(later));

      server.refusals.clear();
      await device.store.retry(entry);
      await device.engine.run();
      await expectClean();
    });

    test(
      'what was refused after a problem is retried once it is solved',
      () async {
        server.refusals.addAll({
          'patients': '23514',
          'patient_alerts': '23503',
        });
        final id = await device.addPatient('Amira');
        await device.store.insert(
          device.db.patientAlerts,
          PatientAlertsCompanion.insert(
            id: 'alert',
            practiceId: practiceId,
            patientId: id,
            kind: 'allergy',
            label: 'Pénicilline',
          ),
        );
        await device.engine.run();
        expect(await device.queue(), hasLength(2));
        server.refusals.clear();
        await device.store.retry((await device.queue()).first);
        await device.engine.run();
        await expectClean();
        expect(server.table('patient_alerts'), contains('alert'));
      },
    );

    test('giving up an edit restores the server version', () async {
      final id = await device.addPatient('Amira', phone: '1');
      await device.engine.run();
      server.refusals['patients'] = 'DF002';
      await device.edit(id, const PatientsCompanion(phone: Value('2')));
      await device.engine.run();
      await device.edit(
        id,
        const PatientsCompanion(phone: Value('3'), notes: Value('n')),
      );
      await device.store.discard((await device.queue()).first);
      expect((await device.patient(id))!.phone, '3');
      server.refusals.clear();
      await device.engine.run();
      expect(server.table('patients')[id], containsPair('phone', '3'));
      await expectClean();
    });

    test('giving up a creation removes the record', () async {
      server.refusals['patients'] = '23514';
      final id = await device.addPatient('Amira');
      await device.edit(id, const PatientsCompanion(phone: Value('2')));
      await device.engine.run();
      await device.store.discard((await device.queue()).first);
      expect(await device.patient(id), isNull);
      await expectClean();
    });
  });

  group('access', () {
    test('leaving a practice removes its local copy', () async {
      const other = 'bbbbbbbb-0000-0000-0000-000000000000';
      server
        ..addMember(other)
        ..write('patients', {
          'id': 'p',
          'practice_id': practiceId,
          'full_name': 'Known',
        });
      await device.engine.run();
      expect(await device.access.practices(), hasLength(2));
      server
          .table('practice_members')
          .removeWhere((_, member) => member['practice_id'] == practiceId);
      await device.engine.run();
      expect(await device.access.practices(), [other]);
      expect(await device.patient('p'), isNull);
    });

    test(
      'losing a permission clears its tables but not waiting changes',
      () async {
        void allow(String permission, bool allowed) =>
            server.write('role_permissions', {
              'id': 'r-$permission',
              'practice_id': practiceId,
              'role': 'assistant',
              'permission': permission,
              'allowed': allowed,
            });
        server.addMember(practiceId, role: 'assistant', isOwner: false);
        allow('patients', true);
        server.write('patients', {
          'id': 'p',
          'practice_id': practiceId,
          'full_name': 'Known',
        });
        server.write('suppliers', {
          'id': 's',
          'practice_id': practiceId,
          'name': 'Hidden',
        });
        await device.engine.run();
        expect(await device.patient('p'), isNotNull);
        expect(await device.db.select(device.db.suppliers).get(), isEmpty);

        allow('patients', false);
        allow('inventory', true);
        server.refusals['patients'] = '42501';
        final waiting = await device.addPatient('Waiting');
        await device.engine.run();
        expect(await device.patient('p'), isNull);
        expect(await device.patient(waiting), isNotNull);
        expect(await device.db.select(device.db.suppliers).get(), hasLength(1));

        allow('patients', true);
        await device.engine.run();
        expect(await device.patient('p'), isNotNull);
      },
    );
  });
}
