import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/synchronization/data/local_sync_overview_repository.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalSyncOverviewRepository repository;

  setUp(() async {
    account = await OfflineAccount.open();
    repository = LocalSyncOverviewRepository(account.workspace);
  });
  tearDown(() => account.close());

  Future<SyncOverview> read() => repository.watch().first;
  Future<void> sync() => account.workspace.services.engine.run();
  AppDatabase db() => account.db;

  Future<void> addPatient() => account.workspace.services.store.insert(
    db().patients,
    PatientsCompanion.insert(
      id: 'p',
      practiceId: practiceId,
      fullName: 'Amira Ben Salah',
      phone: const Value('0'),
    ),
  );

  Future<void> addAlert() => account.workspace.services.store.insert(
    db().patientAlerts,
    PatientAlertsCompanion.insert(
      id: 'alert',
      practiceId: practiceId,
      patientId: 'p',
      kind: 'allergy',
      label: 'Pénicilline',
    ),
  );

  test('nothing waits at first', () async {
    expect(await read(), const SyncOverview());
  });

  test('a record and its parts are one line, with its name', () async {
    await addPatient();
    await addAlert();
    final item = (await read()).items.single;
    expect(
      (item.subject, item.action, item.state, item.detail),
      (
        SyncSubject.patient,
        SyncAction.created,
        SyncItemState.waiting,
        'Amira Ben Salah',
      ),
    );
    await sync();
    expect(await read(), const SyncOverview());

    await addAlertAgain(account);
    expect((await read()).items.single.action, SyncAction.changed);
  });

  test('a removal says so', () async {
    await addPatient();
    await sync();
    await account.workspace.services.store.update(
      db().patients,
      'p',
      PatientsCompanion(deletedAt: Value(DateTime.now())),
    );
    expect((await read()).items.single.action, SyncAction.removed);
  });

  group('a conflict', () {
    setUp(() async {
      await addPatient();
      await sync();
      await account.workspace.services.store.update(
        db().patients,
        'p',
        const PatientsCompanion(phone: Value('mine'), birthDate: Value(null)),
      );
      account.server.write('patients', {
        'id': 'p',
        'phone': 'theirs',
        'updated_by': userId,
        'updated_at': '2026-12-26T09:03:00Z',
      });
      await sync();
    });

    test('shows both versions, with the author of the other', () async {
      final overview = await read();
      expect(overview.items.single.state, SyncItemState.conflict);
      final conflict = overview.conflicts.single;
      expect(conflict.detail, 'Amira Ben Salah');
      expect(conflict.otherName, 'Dr Mansouri');
      // In the time of the practice.
      expect(conflict.otherAt, DateTime.utc(2026, 12, 26, 10, 3));
      expect(conflict.fields, const [
        ConflictField(
          name: 'phone',
          kind: FieldKind.text,
          mine: 'mine',
          theirs: 'theirs',
        ),
      ]);
    });

    for (final (keepMine, kept) in [(true, 'mine'), (false, 'theirs')]) {
      test('is solved by keeping $kept', () async {
        final conflict = (await read()).conflicts.single;
        await repository.solve(conflict, keepMine: keepMine);
        await sync();
        expect(account.server.table('patients')['p']!['phone'], kept);
        expect((await db().select(db().patients).getSingle()).phone, kept);
        expect(await read(), const SyncOverview());
      });
    }
  });

  test('amounts and codes keep their meaning', () async {
    await account.workspace.services.store.insert(
      db().services,
      ServicesCompanion.insert(
        id: 's',
        practiceId: practiceId,
        name: 'Détartrage',
        category: const Value('care'),
        priceMillimes: const Value(80000),
      ),
    );
    await sync();
    await account.workspace.services.store.update(
      db().services,
      's',
      const ServicesCompanion(priceMillimes: Value(90000)),
    );
    account.server.write('services', {'id': 's', 'price_millimes': 100000});
    await sync();
    final field = (await read()).conflicts.single.fields.single;
    expect(field.kind, FieldKind.money);
    expect(
      (field.mine, field.theirs),
      (const Money(90000), const Money(100000)),
    );
  });

  group('a refusal', () {
    setUp(() async {
      account.server.refusals['patients'] = '42501';
      await addPatient();
      await sync();
    });

    test('says why, and can be sent again', () async {
      final refusal = (await read()).refusals.single;
      expect(refusal.reason, RefusalReason.permission);
      expect(refusal.action, SyncAction.created);
      account.server.refusals.clear();
      await repository.retry(refusal);
      expect((await read()).items.single.state, SyncItemState.waiting);
      await sync();
      expect(account.server.table('patients'), contains('p'));
    });

    test('can be given up', () async {
      await repository.discard((await read()).refusals.single);
      expect(await read(), const SyncOverview());
      expect(await db().select(db().patients).get(), isEmpty);
    });
  });
}

Future<void> addAlertAgain(OfflineAccount account) =>
    account.workspace.services.store.insert(
      account.db.patientAlerts,
      PatientAlertsCompanion.insert(
        id: 'alert-2',
        practiceId: practiceId,
        patientId: 'p',
        kind: 'allergy',
        label: 'Latex',
      ),
    );
