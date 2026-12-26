import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/authentication/domain/account.dart';

class Registration {
  const Registration({
    required this.fullName,
    required this.email,
    required this.password,
    required this.languageCode,
    this.phone,
  });

  final String fullName;
  final String email;
  final String password;
  final String languageCode;
  final String? phone;
}

abstract interface class AuthRepository {
  /// The account that last signed in on this device and did not sign out. It
  /// is read locally: it exists even without a network or with an expired
  /// session.
  Future<Account?> rememberedAccount();

  /// Emits when the person opened a password recovery link.
  Stream<void> get recoveryRequests;

  Future<Result<Account>> signIn(String email, String password);

  /// Null when the e-mail must be confirmed before signing in.
  Future<Result<Account?>> register(Registration registration);

  Future<Result<void>> sendPasswordReset(String email);

  Future<Result<Account>> saveNewPassword(String password);

  /// Closes the session of this account on every other device.
  Future<Result<void>> signOutElsewhere();

  /// Always forgets the account on this device, even without a network.
  Future<void> signOut();
}
