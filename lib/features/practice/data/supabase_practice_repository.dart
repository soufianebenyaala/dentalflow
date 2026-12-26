import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/error/supabase_failures.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabasePracticeRepository implements PracticeRepository {
  const SupabasePracticeRepository(this._client, this._workspace);

  final SupabaseClient _client;
  final AccountWorkspace _workspace;

  @override
  Stream<List<Membership>> watchMemberships() => _memberships().watch();

  Selectable<Membership> _memberships() {
    final AccountServices(database: db, :accountId) = _workspace.services;
    final query =
        db.select(db.practiceMembers).join([
            innerJoin(
              db.practices,
              db.practices.id.equalsExp(db.practiceMembers.practiceId),
            ),
          ])
          ..where(
            db.practiceMembers.userId.equals(accountId) &
                db.practiceMembers.status.equals('active') &
                db.practiceMembers.deletedAt.isNull() &
                db.practices.deletedAt.isNull(),
          )
          ..orderBy([OrderingTerm.asc(db.practices.name)]);
    return query.map((row) {
      final member = row.readTable(db.practiceMembers);
      final practice = row.readTable(db.practices);
      return Membership(
        practiceId: practice.id,
        practiceName: practice.name,
        region: practice.region,
        role: PracticeRole.values.byName(member.role),
        isOwner: member.isOwner,
        displayName: member.displayName,
      );
    });
  }

  @override
  Stream<Set<Permission>> watchPermissions(Membership membership) {
    if (membership.isOwner) return Stream.value(Permission.values.toSet());
    final db = _workspace.services.database;
    final allowed = db.select(db.rolePermissions)
      ..where(
        (p) =>
            p.practiceId.equals(membership.practiceId) &
            p.role.equals(membership.role.name) &
            p.allowed.equals(true) &
            p.deletedAt.isNull(),
      );
    return allowed.watch().map((rows) {
      final codes = {for (final row in rows) row.permission};
      return {
        for (final permission in Permission.values)
          if (codes.contains(permission.code)) permission,
      };
    });
  }

  @override
  Future<Result<List<Membership>>> refreshMemberships() =>
      guardSupabase(() async {
        await _workspace.services.engine.refreshMemberships();
        return _memberships().get();
      });

  @override
  Future<Result<List<Invitation>>> invitations() => guardSupabase(() async {
    final rows = await _client.rpc<List<Object?>>('my_invitations');
    return [
      for (final row in rows.cast<Map<String, Object?>>())
        Invitation(
          id: row['id']! as String,
          practiceName: row['practice_name']! as String,
          role: PracticeRole.values.byName(row['role']! as String),
        ),
    ];
  });

  @override
  Future<Result<void>> accept(Invitation invitation, String displayName) =>
      guardSupabase(
        () => _client.rpc<void>(
          'accept_invitation',
          params: {
            'p_invitation_id': invitation.id,
            'p_display_name': displayName,
          },
        ),
      );

  @override
  Future<Result<void>> create(PracticeDraft draft) => guardSupabase(
    () => _client.rpc<void>(
      'create_practice',
      params: {
        'p_id': draft.id,
        'p_name': draft.name.trim(),
        'p_display_name': draft.displayName.trim(),
        'p_practice_type': draft.type.name,
        'p_region': draft.region,
        'p_phone': _optional(draft.phone),
        'p_address': _optional(draft.address),
        'p_tax_id': _optional(draft.taxId),
        'p_license_number': _optional(draft.licenseNumber),
        'p_specialty': draft.specialty,
        'p_opening_hours': PracticeDraft.openingHours,
      },
    ),
  );

  @override
  Future<Result<void>> invite(
    String practiceId,
    String email,
    PracticeRole role,
  ) => guardSupabase(
    () => _client.rpc<void>(
      'invite_member',
      params: {
        'p_practice_id': practiceId,
        'p_email': email.trim(),
        'p_role': role.name,
      },
    ),
  );

  static String? _optional(String text) =>
      text.trim().isEmpty ? null : text.trim();
}
