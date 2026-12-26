import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Changes of the account itself. They need the network. The state is true
/// while one is on its way.
class AccountSecurityCubit extends Cubit<bool> {
  AccountSecurityCubit(this._auth) : super(false);

  final AuthRepository _auth;

  /// Returns what went wrong, or null. The current password is checked first:
  /// an open application is not enough to take the account.
  Future<Failure?> changePassword({
    required String email,
    required String current,
    required String next,
  }) => _run(() async {
    final known = await _auth.signIn(email, current);
    if (known is Err) return known;
    return _auth.saveNewPassword(next);
  });

  Future<Failure?> signOutElsewhere() => _run(_auth.signOutElsewhere);

  Future<Failure?> _run(Future<Result<void>> Function() action) async {
    emit(true);
    final answer = await action();
    if (!isClosed) emit(false);
    return switch (answer) {
      Ok() => null,
      Err(:final failure) => failure,
    };
  }
}
