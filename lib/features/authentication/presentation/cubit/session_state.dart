part of 'session_cubit.dart';

sealed class SessionState extends Equatable {
  const SessionState();

  @override
  List<Object?> get props => [];
}

final class SessionStarting extends SessionState {
  const SessionStarting();
}

final class SessionSignedOut extends SessionState {
  const SessionSignedOut();
}

/// Came from a recovery link and must choose a password.
final class SessionRecovering extends SessionState {
  const SessionRecovering();
}

/// The local code is asked before anything is shown.
final class SessionLocked extends SessionState {
  const SessionLocked(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// Signed in, but the practices could not be read for the first time.
final class SessionUnavailable extends SessionState {
  const SessionUnavailable(this.account, this.failure);

  final Account account;
  final Failure failure;

  @override
  List<Object?> get props => [account, failure];
}

final class SessionNeedsPractice extends SessionState {
  const SessionNeedsPractice(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

final class SessionReady extends SessionState {
  const SessionReady({
    required this.account,
    required this.memberships,
    required this.current,
  });

  final Account account;
  final List<Membership> memberships;

  /// The practice on screen.
  final Membership current;

  @override
  List<Object?> get props => [account, memberships, current];
}
