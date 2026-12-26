import 'package:supabase_flutter/supabase_flutter.dart';

typedef TeamRow = Map<String, Object?>;

/// The part of the team that is only on the server.
abstract interface class StaffRemote {
  /// Neither accepted nor revoked.
  Future<List<TeamRow>> invitations(String practiceId);

  /// The latest changes to one of [tables], most recent first.
  Future<List<TeamRow>> log(String practiceId, List<String> tables);

  /// When this account last changed something.
  Future<DateTime?> lastChange(String practiceId, String userId);

  Future<void> revoke(String invitationId);

  Future<void> setAccess(String memberId, String role, String status);
}

class SupabaseStaffRemote implements StaffRemote {
  const SupabaseStaffRemote(this._client);

  static const _limit = 100;

  final SupabaseClient _client;

  @override
  Future<List<TeamRow>> invitations(String practiceId) => _client
      .from('practice_invitations')
      .select('id, email, role, expires_at')
      .eq('practice_id', practiceId)
      .isFilter('accepted_at', null)
      .isFilter('revoked_at', null)
      .order('created_at');

  @override
  Future<List<TeamRow>> log(String practiceId, List<String> tables) => _client
      .from('audit_log')
      .select('actor_id, entity_table, action, changed_fields, created_at')
      .eq('practice_id', practiceId)
      .inFilter('entity_table', tables)
      .order('created_at', ascending: false)
      .limit(_limit);

  @override
  Future<DateTime?> lastChange(String practiceId, String userId) async {
    final row = await _client
        .from('audit_log')
        .select('created_at')
        .eq('practice_id', practiceId)
        .eq('actor_id', userId)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : DateTime.parse(row['created_at'] as String);
  }

  @override
  Future<void> revoke(String invitationId) => _client.rpc<void>(
    'revoke_invitation',
    params: {'p_invitation_id': invitationId},
  );

  @override
  Future<void> setAccess(String memberId, String role, String status) =>
      _client.rpc<void>(
        'set_member_access',
        params: {'p_member_id': memberId, 'p_role': role, 'p_status': status},
      );
}
