import 'package:equatable/equatable.dart';

/// Why an operation did not succeed. The interface turns each kind into a
/// message; [message] is for logs and never shown as it is.
sealed class Failure extends Equatable {
  const Failure([this.message]);

  final String? message;

  @override
  List<Object?> get props => [message];
}

/// The network or the server could not be reached.
final class NetworkFailure extends Failure {
  const NetworkFailure([super.message]);
}

enum AuthFailureReason {
  invalidCredentials,
  emailNotConfirmed,
  emailAlreadyUsed,
  weakPassword,
  tooManyAttempts,
  sessionExpired,
  other,
}

final class AuthFailure extends Failure {
  const AuthFailure(this.reason, [super.message]);

  final AuthFailureReason reason;

  @override
  List<Object?> get props => [reason, message];
}

/// The signed-in person does not have the right to do this.
final class PermissionFailure extends Failure {
  const PermissionFailure([super.message]);
}

/// A business rule refused the operation. [code] identifies the rule.
final class ValidationFailure extends Failure {
  const ValidationFailure(this.code, [super.message]);

  final String code;

  @override
  List<Object?> get props => [code, message];
}

/// The local database or a local file could not be read or written.
final class StorageFailure extends Failure {
  const StorageFailure([super.message]);
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure([super.message]);
}
