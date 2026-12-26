import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/sync/supabase_sync_remote.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs a call to Supabase and turns what it throws into a [Failure].
Future<Result<T>> guardSupabase<T>(Future<T> Function() call) async {
  try {
    return Ok(await call().timeout(const Duration(seconds: 30)));
  } catch (error) {
    return Err(failureOf(error));
  }
}

Failure failureOf(Object error) {
  if (error is AuthException && error is! AuthRetryableFetchException) {
    return AuthFailure(_authReason(error), error.message);
  }
  if (error is PostgrestException) {
    if (error.code == '42501') return PermissionFailure(error.message);
    if (error.code case final code?
        when code.startsWith('22') ||
            code.startsWith('23') ||
            code.startsWith('DF')) {
      return ValidationFailure(code, error.message);
    }
  }
  final SyncException(:problem, :message) = syncExceptionOf(error);
  return switch (problem) {
    SyncProblem.unreachable || SyncProblem.temporary => NetworkFailure(message),
    SyncProblem.sessionExpired => AuthFailure(
      AuthFailureReason.sessionExpired,
      message,
    ),
    SyncProblem.unexpected => UnexpectedFailure(message),
  };
}

AuthFailureReason _authReason(AuthException error) => switch (error.code) {
  'invalid_credentials' ||
  'user_not_found' => AuthFailureReason.invalidCredentials,
  'email_not_confirmed' => AuthFailureReason.emailNotConfirmed,
  'user_already_exists' || 'email_exists' => AuthFailureReason.emailAlreadyUsed,
  'weak_password' || 'same_password' => AuthFailureReason.weakPassword,
  'over_request_rate_limit' ||
  'over_email_send_rate_limit' => AuthFailureReason.tooManyAttempts,
  'session_not_found' ||
  'session_expired' ||
  'refresh_token_not_found' ||
  'refresh_token_already_used' => AuthFailureReason.sessionExpired,
  _ when error is AuthWeakPasswordException => AuthFailureReason.weakPassword,
  _ when error is AuthSessionMissingException =>
    AuthFailureReason.sessionExpired,
  _ => AuthFailureReason.other,
};
