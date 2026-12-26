import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/error/supabase_failures.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef AuditEntry = ({
  String action,
  String? actorId,
  DateTime at,
  Set<String> fields,
});

/// The log of changes kept by the server.
abstract interface class AuditSource {
  /// Most recent first.
  Future<Result<List<AuditEntry>>> read(
    String practiceId,
    String table,
    String id,
  );
}

class SupabaseAuditSource implements AuditSource {
  const SupabaseAuditSource(this._client);

  static const _limit = 200;

  final SupabaseClient _client;

  @override
  Future<Result<List<AuditEntry>>> read(
    String practiceId,
    String table,
    String id,
  ) => guardSupabase(() async {
    final rows = await _client
        .from('audit_log')
        .select('action, actor_id, created_at, changed_fields')
        .eq('practice_id', practiceId)
        .eq('entity_table', table)
        .eq('entity_id', id)
        .order('created_at')
        .limit(_limit);
    return [
      for (final row in rows)
        (
          action: row['action'] as String,
          actorId: row['actor_id'] as String?,
          at: DateTime.parse(row['created_at'] as String),
          fields: {
            for (final field in row['changed_fields'] as List<Object?>? ?? [])
              field! as String,
          },
        ),
    ];
  });
}
