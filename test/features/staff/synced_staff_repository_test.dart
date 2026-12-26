import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/staff/data/staff_remote.dart';
import 'package:dentalflow/features/staff/data/synced_staff_repository.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

class _Remote implements StaffRemote {
  List<TeamRow> entries = [];
  Exception? error;
  final accessSet = <(String, String, String)>[];

  @override
  Future<List<TeamRow>> invitations(String practiceId) async {
    if (error case final error?) throw error;
    return [
      for (final (id, day) in [('old', '09'), ('open', '20')])
        {
          'id': id,
          'email': '$id@example.tn',
          'role': 'assistant',
          'expires_at': '2027-01-${day}T09:00:00Z',
        },
    ];
  }

  @override
  Future<List<TeamRow>> log(String practiceId, List<String> tables) async =>
      entries;

  @override
  Future<DateTime?> lastChange(String practiceId, String userId) async =>
      DateTime.utc(2027, 1, 11, 8);

  @override
  Future<void> revoke(String invitationId) async {}

  @override
  Future<void> setAccess(String memberId, String role, String status) async =>
      accessSet.add((memberId, role, status));
}

void main() {
  late OfflineAccount account;
  late SyncedStaffRepository staff;
  late _Remote remote;
  const allow = (PracticeRole.secretary, Permission.clinicalNotes);

  setUp(() async {
    account = await OfflineAccount.open();
    remote = _Remote();
    staff = SyncedStaffRepository(
      account.workspace,
      remote,
      now: () => DateTime.utc(2027, 1, 11, 9),
    );
    for (final code in ['agenda', 'clinical_notes']) {
      await account.db
          .into(account.db.rolePermissions)
          .insertOnConflictUpdate(
            RolePermissionRow(
              id: 'p-$code',
              practiceId: practiceId,
              role: 'secretary',
              permission: code,
              allowed: code == 'agenda',
              version: 1,
              createdAt: DateTime.utc(2027),
              updatedAt: DateTime.utc(2027),
            ),
          );
    }
  });
  tearDown(() => account.close());

  test('members come from this device, and the owner is fixed', () async {
    final member = (await staff.watchMembers(practiceId).first).single;
    expect(member.isOwner && member.isSelf && member.isActive, isTrue);
    expect(member.canChange, isFalse);
  });

  test('a permission is saved offline and queued once', () async {
    expect(
      (await staff.watchAccess(practiceId).first)[PracticeRole.secretary],
      {Permission.agenda},
    );
    expect(await staff.saveAccess(practiceId, {allow: true}), isA<Ok<void>>());
    expect(
      (await staff.watchAccess(practiceId).first)[PracticeRole.secretary],
      {Permission.agenda, Permission.clinicalNotes},
    );
    await staff.saveAccess(practiceId, {allow: true});
    final queued = await account.db.select(account.db.syncQueue).get();
    expect(queued.single.entityTable, 'role_permissions');
    expect(queued.single.patch, '{"allowed":true}');
  });

  test('a permission that is not on this device saves nothing', () async {
    final answer = await staff.saveAccess(practiceId, {
      allow: true,
      (PracticeRole.assistant, Permission.billing): true,
    });
    expect(answer, isA<Err<void>>());
    expect(
      (await staff.watchAccess(practiceId).first)[PracticeRole.secretary],
      {Permission.agenda},
    );
  });

  test('the log is read in the time of the practice', () async {
    TeamRow entry(String table, String action, List<String> fields) => {
      'actor_id': userId,
      'entity_table': table,
      'action': action,
      'changed_fields': fields,
      'created_at': '2027-01-11T08:12:00Z',
    };
    remote.entries = [
      entry('appointments', 'update', ['ends_at', 'starts_at']),
      entry('role_permissions', 'update', ['allowed']),
      entry('role_permissions', 'update', ['allowed']),
      entry('invoices', 'insert', []),
      entry('patients', 'delete', ['deleted_at']),
      entry('appointments', 'update', ['status']),
    ];
    final answer = await staff.readOnline(practiceId);
    final online = (answer as Ok<TeamOnline>).value;
    expect(
      [for (final a in online.activity) (a.subject, a.action)],
      [
        (TeamSubject.appointment, TeamAction.moved),
        (TeamSubject.permission, TeamAction.changed),
        (TeamSubject.invoice, TeamAction.created),
        (TeamSubject.patient, TeamAction.removed),
        (TeamSubject.appointment, TeamAction.changed),
      ],
    );
    expect(online.activity.first.at.hour, 9);
    expect(online.lastSeen[userId]!.hour, 9);
    expect([for (final i in online.invitations) i.isExpired], [true, false]);
  });

  test('what the server refuses is a failure', () async {
    remote.error = Exception('unknown');
    expect(await staff.readOnline(practiceId), isA<Err<TeamOnline>>());
    const member = Member(
      id: 'm2',
      userId: 'other',
      name: 'Ines',
      role: PracticeRole.secretary,
    );
    final answer = await staff.changeAccess(
      member,
      role: PracticeRole.secretary,
      isActive: false,
    );
    expect(answer, isA<Ok<void>>());
    expect(remote.accessSet, [('m2', 'secretary', 'suspended')]);
  });
}
