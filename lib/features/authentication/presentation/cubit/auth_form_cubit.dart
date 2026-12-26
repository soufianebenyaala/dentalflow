import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/authentication/domain/account.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AuthFormStep { editing, sending, done }

class AuthFormState extends Equatable {
  const AuthFormState({
    this.step = AuthFormStep.editing,
    this.tried = false,
    this.failure,
    this.account,
  });

  final AuthFormStep step;

  /// Field errors appear only after a first attempt, as in the design.
  final bool tried;
  final Failure? failure;

  /// Set when the form ended with a signed-in person.
  final Account? account;

  bool get isSending => step == AuthFormStep.sending;

  @override
  List<Object?> get props => [step, tried, failure, account];
}

/// Shared by the sign-in, registration and password forms: one request, its
/// progress and its failure.
class AuthFormCubit extends Cubit<AuthFormState> {
  AuthFormCubit(this._auth) : super(const AuthFormState());

  final AuthRepository _auth;

  /// The form has errors. They are shown and nothing is sent.
  void refuse() => emit(const AuthFormState(tried: true));

  Future<void> signIn(String email, String password) =>
      _send(() => _auth.signIn(email, password), account: (a) => a);

  Future<void> register(Registration registration) =>
      _send(() => _auth.register(registration), account: (a) => a);

  Future<void> sendPasswordReset(String email) =>
      _send(() => _auth.sendPasswordReset(email));

  Future<void> saveNewPassword(String password) =>
      _send(() => _auth.saveNewPassword(password), account: (a) => a);

  Future<void> _send<T>(
    Future<Result<T>> Function() request, {
    Account? Function(T value)? account,
  }) async {
    if (state.isSending) return;
    emit(const AuthFormState(step: AuthFormStep.sending, tried: true));
    final result = await request();
    if (isClosed) return;
    emit(switch (result) {
      Ok(:final value) => AuthFormState(
        step: AuthFormStep.done,
        tried: true,
        account: account?.call(value),
      ),
      Err(:final failure) => AuthFormState(tried: true, failure: failure),
    });
  }
}
