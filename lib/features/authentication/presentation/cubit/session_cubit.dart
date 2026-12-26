import 'dart:async';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/workspace.dart';
import 'package:dentalflow/features/authentication/domain/account.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'session_state.dart';

/// Who is using the application, and in which practice. The router follows it.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit({
    required this._auth,
    required this._workspace,
    required this._practices,
    required this._codes,
    required this._biometrics,
    required this._lockAfter,
    required this._now,
  }) : super(const SessionStarting());

  final AuthRepository _auth;
  final Workspace _workspace;
  final PracticeRepository _practices;
  final LocalCodeRepository _codes;
  final Biometrics _biometrics;

  /// How long the person may leave before the code is asked again.
  final Duration Function() _lockAfter;
  final DateTime Function() _now;

  StreamSubscription<void>? _recovery;
  StreamSubscription<List<Membership>>? _memberships;
  DateTime? _leftAt;

  Account? get account => switch (state) {
    SessionLocked(:final account) ||
    SessionUnavailable(:final account) ||
    SessionNeedsPractice(:final account) ||
    SessionReady(:final account) => account,
    _ => null,
  };

  /// Opens the remembered account from local data alone, so it works without a
  /// network.
  Future<void> start() async {
    _recovery = _auth.recoveryRequests.listen((_) => _recover());
    final account = await _auth.rememberedAccount();
    if (state is SessionRecovering) return;
    if (account == null) return emit(const SessionSignedOut());
    if (await _codes.isSet(account.id)) return emit(SessionLocked(account));
    await _enter(account);
  }

  Future<void> _recover() async {
    await _leaveAccount();
    emit(const SessionRecovering());
  }

  /// After a successful sign-in, a registration or a new password.
  Future<void> signedIn(Account account) async {
    if (state case SessionReady(account: final current)
        when current.id == account.id) {
      // The session was renewed in the middle of the work.
      unawaited(_workspace.synchronize());
      return;
    }
    await _enter(account);
  }

  Future<UnlockResult> unlock(String code) async {
    final account = this.account!;
    final result = await _codes.unlock(account.id, code);
    if (result is Unlocked) await _enter(account);
    return result;
  }

  Future<bool> canUnlockWithBiometrics() async =>
      account != null &&
      await _codes.usesBiometrics(account!.id) &&
      await _biometrics.isAvailable();

  /// False when the code is still needed.
  Future<bool> unlockWithBiometrics(String reason) async {
    if (!await canUnlockWithBiometrics()) return false;
    if (!await _biometrics.recognize(reason)) return false;
    // The person may have signed out or typed the code meanwhile.
    if (state case SessionLocked(:final account)) await _enter(account);
    return true;
  }

  Future<void> _enter(Account account) async {
    await _memberships?.cancel();
    try {
      await _workspace.open(account.id);
    } on Exception catch (error) {
      // A full disk or a locked key store. Nothing is deleted.
      return emit(SessionUnavailable(account, StorageFailure('$error')));
    }
    final known = await _practices.watchMemberships().first;
    if (known.isEmpty) {
      final answer = await _practices.refreshMemberships();
      if (answer case Err(:final failure)) {
        return emit(SessionUnavailable(account, failure));
      }
    }
    _memberships = _practices.watchMemberships().listen(
      (memberships) => _show(account, memberships),
    );
    unawaited(_workspace.synchronize());
  }

  void _show(Account account, List<Membership> memberships) {
    if (memberships.isEmpty) return emit(SessionNeedsPractice(account));
    final wanted = switch (state) {
      SessionReady(:final current) => current.practiceId,
      _ => null,
    };
    emit(
      SessionReady(
        account: account,
        memberships: memberships,
        current: memberships.firstWhere(
          (m) => m.practiceId == wanted,
          orElse: () => memberships.first,
        ),
      ),
    );
  }

  Future<void> retry() => _enter(account!);

  /// After creating a practice or accepting an invitation.
  Future<Result<void>> refreshPractices() async {
    final answer = await _practices.refreshMemberships();
    if (answer.isOk) unawaited(_workspace.synchronize());
    return answer;
  }

  void selectPractice(Membership membership) {
    if (state case SessionReady(:final account, :final memberships)) {
      emit(
        SessionReady(
          account: account,
          memberships: memberships,
          current: membership,
        ),
      );
    }
  }

  // Local code ----------------------------------------------------------------

  Future<bool> hasLocalCode() async =>
      account != null && await _codes.isSet(account!.id);

  Future<void> saveLocalCode(String code) => _codes.save(account!.id, code);

  Future<void> removeLocalCode() => _codes.remove(account!.id);

  Future<bool> hasBiometrics() => _biometrics.isAvailable();

  Future<bool> usesBiometrics() async =>
      account != null && await _codes.usesBiometrics(account!.id);

  /// Asks for the fingerprint or the face once before relying on it.
  Future<bool> useBiometrics({
    required bool value,
    required String reason,
  }) async {
    if (value && !await _biometrics.recognize(reason)) return false;
    await _codes.useBiometrics(account!.id, value: value);
    return true;
  }

  void applicationHidden() => _leftAt ??= _now();

  Future<void> applicationShown() async {
    final leftAt = _leftAt;
    _leftAt = null;
    if (leftAt == null || _now().difference(leftAt) < _lockAfter()) {
      return;
    }
    if (state
        case SessionReady(:final account) ||
            SessionNeedsPractice(:final account)
        when await hasLocalCode()) {
      // Synchronization goes on behind the lock.
      await _memberships?.cancel();
      emit(SessionLocked(account));
    }
  }

  // Leaving -------------------------------------------------------------------

  Future<int> waitingChanges() => _workspace.waitingChanges();

  /// Local data stays on the device, encrypted, and comes back at the next
  /// sign-in of the same account. With [erase] it is deleted.
  Future<void> signOut({bool erase = false}) async {
    final account = this.account;
    await _leaveAccount();
    if (account != null) {
      await _codes.remove(account.id);
      if (erase) await _workspace.erase(account.id);
    }
    await _auth.signOut();
    emit(const SessionSignedOut());
  }

  Future<void> _leaveAccount() async {
    await _memberships?.cancel();
    _memberships = null;
    await _workspace.close();
  }

  @override
  Future<void> close() async {
    await _recovery?.cancel();
    await _memberships?.cancel();
    return super.close();
  }
}
