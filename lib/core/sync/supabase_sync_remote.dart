import 'dart:async';
import 'dart:io';

import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseSyncRemote implements SyncRemote {
  const SupabaseSyncRemote(this._client);

  static const _timeout = Duration(seconds: 30);

  final SupabaseClient _client;

  @override
  Future<RemoteMemberships> memberships() async {
    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw const SyncException(SyncProblem.sessionExpired);
      }
      // Access rules limit both answers to the practices of this person.
      final (members, practices) = await (
        _client.from('practice_members').select().eq('user_id', userId),
        _client.from('practices').select(),
      ).wait.timeout(_timeout);
      return RemoteMemberships(members: members, practices: practices);
    } on SyncException {
      rethrow;
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?)> catch (error) {
      final (first, second) = error.errors;
      throw syncExceptionOf((first ?? second)!.error);
    } catch (error) {
      throw syncExceptionOf(error);
    }
  }

  @override
  Future<PushAnswer> push(List<SyncOperation> operations) async =>
      PushAnswer.fromJson(
        await _call('sync_push', {
          'p_ops': [for (final operation in operations) operation.toJson()],
        }),
      );

  @override
  Future<PullPage> pull(
    String practiceId,
    String table,
    PullCursor after,
  ) async => PullPage.fromJson(
    await _call('sync_pull', {
      'p_practice_id': practiceId,
      'p_table': table,
      'p_after_xid': after.xid,
      'p_after_id': after.id,
    }),
  );

  Future<Map<String, Object?>> _call(
    String function,
    Map<String, Object?> arguments,
  ) async {
    try {
      return await _client
          .rpc<Map<String, Object?>>(function, params: arguments)
          .timeout(_timeout);
    } catch (error) {
      throw syncExceptionOf(error);
    }
  }
}

/// What a failed call means for the engine.
SyncException syncExceptionOf(Object error) => switch (error) {
  SocketException() ||
  ClientException() ||
  TimeoutException() ||
  HandshakeException() ||
  AuthRetryableFetchException() => SyncException(
    SyncProblem.unreachable,
    '$error',
  ),
  AuthException() => SyncException(SyncProblem.sessionExpired, error.message),
  PostgrestException(:final code, :final message) => SyncException(
    switch (code) {
      // Expired or missing token, or "not authenticated" from our functions.
      '401' ||
      'PGRST301' ||
      'PGRST302' ||
      'PGRST303' ||
      '42501' => SyncProblem.sessionExpired,
      '429' ||
      '500' ||
      '502' ||
      '503' ||
      '504' ||
      '520' ||
      '522' => SyncProblem.temporary,
      // Serialization, deadlock, cancelled statement, no connection left.
      '40001' ||
      '40P01' ||
      '55P03' ||
      '57014' ||
      '53300' => SyncProblem.temporary,
      'PGRST000' ||
      'PGRST001' ||
      'PGRST002' ||
      'PGRST003' => SyncProblem.temporary,
      _ => SyncProblem.unexpected,
    },
    '$code $message',
  ),
  _ => SyncException(SyncProblem.unexpected, '$error'),
};
