import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/error/supabase_failures.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/utils/practice_time.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/staff/data/staff_remote.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';
import 'package:dentalflow/features/staff/domain/staff_repository.dart';
import 'package:drift/drift.dart';

/// Members and permissions from the local copy, the rest from the server.
class SyncedStaffRepository implements StaffRepository {
  const SyncedStaffRepository(
    this._workspace,
    this._remote, {
    required this._now,
  });

  final AccountWorkspace _workspace;
  final StaffRemote _remote;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;

  SimpleSelectStatement<$PracticeMembersTable, PracticeMemberRow> _members(
    String practiceId,
  ) => _db.select(_db.practiceMembers)
    ..where((m) => m.practiceId.equals(practiceId) & m.deletedAt.isNull())
    ..orderBy([
      (m) => OrderingTerm.desc(m.isOwner),
      (m) => OrderingTerm.asc(m.displayName),
    ]);

  @override
  Stream<List<Member>> watchMembers(String practiceId) {
    final account = _workspace.services.accountId;
    return _members(practiceId)
        .map(
          (row) => Member(
            id: row.id,
            userId: row.userId,
            name: row.displayName,
            role: PracticeRole.values.byName(row.role),
            isOwner: row.isOwner,
            isActive: row.status == 'active',
            isSelf: row.userId == account,
          ),
        )
        .watch();
  }

  SimpleSelectStatement<$RolePermissionsTable, RolePermissionRow> _permissions(
    String practiceId,
  ) =>
      _db.select(_db.rolePermissions)
        ..where((p) => p.practiceId.equals(practiceId) & p.deletedAt.isNull());

  @override
  Stream<RoleAccess> watchAccess(String practiceId) =>
      _permissions(practiceId).watch().map((rows) {
        final allowed = {
          for (final row in rows)
            if (row.allowed) (row.role, row.permission),
        };
        return {
          for (final role in PracticeRole.values)
            role: {
              for (final permission in Permission.values)
                if (allowed.contains((role.name, permission.code))) permission,
            },
        };
      });

  @override
  Future<Result<void>> saveAccess(
    String practiceId,
    Map<(PracticeRole, Permission), bool> changes,
  ) async {
    try {
      await _db.transaction(() async {
        final rows = {
          for (final row in await _permissions(practiceId).get())
            (row.role, row.permission): row.id,
        };
        for (final MapEntry(key: (role, permission), value: allowed)
            in changes.entries) {
          await _workspace.services.store.update(
            _db.rolePermissions,
            rows[(role.name, permission.code)]!,
            RolePermissionsCompanion(allowed: Value(allowed)),
          );
        }
      });
      return const Ok(null);
    } on Object catch (error) {
      return Err(StorageFailure('$error'));
    }
  }

  @override
  Future<Result<TeamOnline>> readOnline(
    String practiceId,
  ) => guardSupabase(() async {
    final db = _db;
    final practice = await (db.select(
      db.practices,
    )..where((p) => p.id.equals(practiceId))).getSingleOrNull();
    final time = PracticeTime(practice?.timezone ?? PracticeTime.defaultZone);
    final members = await _members(practiceId).get();
    final invitations = await _remote.invitations(practiceId);
    final log = await _remote.log(practiceId, [
      for (final subject in TeamSubject.values) subject.table,
    ]);
    final lastSeen = await Future.wait([
      for (final member in members)
        _remote.lastChange(practiceId, member.userId),
    ]);
    final now = _now();
    return TeamOnline(
      today: time.toWall(now),
      invitations: [for (final row in invitations) _invitation(row, time, now)],
      activity: TeamActivity.latest([
        for (final row in log) _activity(row, time),
      ]),
      lastSeen: {
        for (final (index, at) in lastSeen.indexed)
          if (at != null) members[index].userId: time.toWall(at),
      },
    );
  });

  static SentInvitation _invitation(
    TeamRow row,
    PracticeTime time,
    DateTime now,
  ) {
    final expiresAt = DateTime.parse(row['expires_at']! as String);
    return SentInvitation(
      id: row['id']! as String,
      email: row['email']! as String,
      role: PracticeRole.values.byName(row['role']! as String),
      expiresAt: time.toWall(expiresAt),
      isExpired: !expiresAt.isAfter(now),
    );
  }

  static TeamActivity _activity(TeamRow row, PracticeTime time) {
    final subject = TeamSubject.values.firstWhere(
      (s) => s.table == row['entity_table'],
    );
    final fields = row['changed_fields'] as List<Object?>? ?? const [];
    return TeamActivity(
      memberId: row['actor_id'] as String?,
      subject: subject,
      action: switch (row['action']) {
        'insert' => TeamAction.created,
        'delete' => TeamAction.removed,
        _
            when subject == TeamSubject.appointment &&
                fields.contains('starts_at') =>
          TeamAction.moved,
        _ => TeamAction.changed,
      },
      at: time.toWall(DateTime.parse(row['created_at']! as String)),
    );
  }

  @override
  Future<Result<void>> revoke(SentInvitation invitation) =>
      guardSupabase(() => _remote.revoke(invitation.id));

  @override
  Future<Result<void>> changeAccess(
    Member member, {
    required PracticeRole role,
    required bool isActive,
  }) => guardSupabase(() async {
    await _remote.setAccess(
      member.id,
      role.name,
      isActive ? 'active' : 'suspended',
    );
    // The local copy follows. A failure here changes nothing on the server and
    // is tried again by itself.
    await _workspace.services.coordinator.syncNow();
  });
}
