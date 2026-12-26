import 'dart:convert';
import 'dart:io';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:dentalflow/core/sync/row_codec.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/core/sync/synced_tables.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import '../support/sync_harness.dart';

/// The engine against the real SQL functions, in the throwaway PostgreSQL of
/// `supabase/tests/run_local.sh --with-app`.
final String? _socket = Platform.environment['DENTALFLOW_TEST_PG'];

const _colleague = 'c0000000-0000-0000-0000-000000000009';

class PsqlRemote implements SyncRemote {
  PsqlRemote(this.user);

  final String user;

  Future<Map<String, Object?>> _call(String expression) async => jsonDecode(
    await _psql(
      "select set_config('request.jwt.claims', "
      "'{\"sub\":\"$user\",\"role\":\"authenticated\"}', false); "
      'set role authenticated; select $expression;',
    ),
  ) as Map<String, Object?>;

  @override
  Future<RemoteMemberships> memberships() async {
    Future<List<ServerRow>> rows(String query) async => [
      ...((await _call(
                "jsonb_build_object('rows', coalesce((select "
                "jsonb_agg(to_jsonb(t)) from ($query) t), '[]'::jsonb))",
              ))['rows']!
              as List<Object?>)
          .cast<ServerRow>(),
    ];
    return RemoteMemberships(
      members: await rows(
        "select * from public.practice_members where user_id = '$user'",
      ),
      practices: await rows('select * from public.practices'),
    );
  }

  @override
  Future<PushAnswer> push(List<SyncOperation> operations) async =>
      PushAnswer.fromJson(
        await _call(
          "public.sync_push('${jsonEncode(operations).replaceAll("'", "''")}')",
        ),
      );

  @override
  Future<PullPage> pull(
    String practice,
    String table,
    PullCursor after,
  ) async => PullPage.fromJson(
    await _call(
      "public.sync_pull('$practice', '$table', ${after.xid}, "
      "'${after.id}', 2)",
    ),
  );
}

/// Runs [sql] and returns its last line.
Future<String> _psql(String sql) async {
  final process = await Process.start('psql', [
    ...['-h', _socket!, '-U', 'postgres', '-XqAt', '-v', 'ON_ERROR_STOP=1'],
  ]);
  process.stdin.write(sql);
  await process.stdin.close();
  final errors = process.stderr.transform(utf8.decoder).join();
  final output = await process.stdout.transform(utf8.decoder).join();
  if (await process.exitCode != 0) throw StateError(await errors);
  return output.trim().split('\n').last;
}

void main() {
  if (_socket == null) {
    test('needs PostgreSQL', () {}, skip: 'run_local.sh --with-app');
    return;
  }

  late Device mine;
  late Device theirs;

  setUpAll(() async {
    await _psql(
      "insert into auth.users (id) values ('$userId'), ('$_colleague') "
      'on conflict do nothing; '
      "select set_config('request.jwt.claims', '{\"sub\":\"$userId\"}', false);"
      "select public.create_practice('$practiceId', 'Cabinet', 'Dr Test');"
      'insert into public.practice_members (practice_id, user_id, role, '
      "display_name) values ('$practiceId', '$_colleague', 'dentist', 'Dr B') "
      'on conflict do nothing;',
    );
  });

  setUp(() {
    mine = Device(PsqlRemote(userId));
    theirs = Device(PsqlRemote(_colleague), user: _colleague);
  });

  tearDown(() async {
    await mine.db.close();
    await theirs.db.close();
  });

  test('every local column exists on the server with the same name', () async {
    for (final table in syncedTables.keys) {
      final columns = (await _psql(
        "select string_agg(column_name, ',') from information_schema.columns "
        "where table_schema = 'public' and table_name = '$table'",
      )).split(',').toSet()..remove('sync_xid');
      final local = mine.db.allTables
          .firstWhere((t) => t.actualTableName == table)
          .columnsByName
          .keys
          .toSet();
      expect(local, columns, reason: table);
    }
  });

  test('a record travels from one device to the other and back', () async {
    final id = await mine.addPatient("Amira d'Été", phone: '20 000 000');
    await mine.edit(
      id,
      PatientsCompanion(birthDate: Value(DateTime.utc(1992, 5, 4))),
    );
    await mine.engine.run();
    expect(await mine.queue(), isEmpty);
    await theirs.engine.run();
    final row = (await theirs.patient(id))!;
    expect(row.fullName, "Amira d'Été");
    expect(row.birthDate, DateTime.utc(1992, 5, 4));
    expect(row.createdBy, userId);

    await theirs.edit(id, const PatientsCompanion(notes: Value('seen')));
    await mine.edit(id, const PatientsCompanion(phone: Value('21')));
    await theirs.engine.run();
    await mine.engine.run();
    final merged = (await mine.patient(id))!;
    expect((merged.notes, merged.phone), ('seen', '21'));
  });

  test(
    'the same field on both sides is a conflict the person solves',
    () async {
      final id = await mine.addPatient('Hedi', phone: '1');
      await mine.engine.run();
      await theirs.engine.run();
      await theirs.edit(id, const PatientsCompanion(phone: Value('theirs')));
      await theirs.engine.run();
      await mine.edit(id, const PatientsCompanion(phone: Value('mine')));
      await mine.engine.run();
      final entry = (await mine.queue()).single;
      expect(entry.status, QueueStatus.conflict);
      expect(entry.conflictFields, '["phone"]');
      await mine.store.resolveConflict(entry, {'phone'});
      await mine.engine.run();
      await theirs.engine.run();
      expect(await mine.queue(), isEmpty);
      expect((await theirs.patient(id))!.phone, 'mine');
    },
  );

  test('all kinds of columns survive a round trip', () async {
    final patientId = await mine.addPatient('Rim');
    final db = mine.db;
    final startsAt = DateTime.utc(2027, 1, 11, 9, 30);
    await mine.store.insert(
      db.services,
      ServicesCompanion.insert(
        id: 'a1000000-0000-0000-0000-000000000001',
        practiceId: practiceId,
        name: 'Détartrage',
        priceMillimes: const Value(80000),
        isActive: const Value(false),
      ),
    );
    await mine.store.insert(
      db.appointments,
      AppointmentsCompanion.insert(
        id: 'a2000000-0000-0000-0000-000000000001',
        practiceId: practiceId,
        patientId: patientId,
        dentistId: await _psql(
          "select id from practice_members where user_id = '$userId'",
        ),
        startsAt: startsAt,
        durationMinutes: 45,
      ),
    );
    await mine.store.insert(
      db.toothFindings,
      ToothFindingsCompanion.insert(
        id: 'a3000000-0000-0000-0000-000000000001',
        practiceId: practiceId,
        patientId: patientId,
        tooth: 16,
        condition: 'caries',
        surfaces: const Value(['O', 'M']),
        notedAt: DateTime.utc(2027, 1, 11),
      ),
    );
    await mine.engine.run();
    expect([
      for (final e in await mine.queue()) '${e.entityTable} ${e.errorMessage}',
    ], isEmpty);
    await theirs.engine.run();
    final other = theirs.db;
    final service = other.select(other.services)
      ..where((s) => s.id.equals('a1000000-0000-0000-0000-000000000001'));
    expect((await service.getSingle()).isActive, isFalse);
    expect(
      (await other.select(other.appointments).getSingle()).startsAt,
      startsAt,
    );
    expect((await other.select(other.toothFindings).getSingle()).surfaces, [
      'O',
      'M',
    ]);
    final practice = await other.select(other.practices).getSingle();
    expect(practice.name, isNotEmpty);
    expect(practice.openingHours, isA<Map<String, Object?>>());
    // Sending the unchanged list again must not look like a difference.
    await theirs.store.update(
      other.toothFindings,
      'a3000000-0000-0000-0000-000000000001',
      const ToothFindingsCompanion(surfaces: Value(['D'])),
    );
    await theirs.engine.run();
    expect(await theirs.queue(), isEmpty);
  });

  test('a refused record says why and stays', () async {
    await mine.addPatient('   ');
    await mine.engine.run();
    final entry = (await mine.queue()).single;
    expect(entry.status, QueueStatus.rejected);
    expect(entry.errorCode, isNotNull);
  });
}
