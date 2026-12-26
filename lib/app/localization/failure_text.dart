import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/error/failure.dart';

extension FailureText on AppLocalizations {
  /// What to tell the person. Technical details stay in the logs.
  String failure(Failure failure) => switch (failure) {
    NetworkFailure() => errorNetwork,
    PermissionFailure() => errorPermission,
    ValidationFailure() => errorInvalid,
    StorageFailure() => errorStorage,
    UnexpectedFailure() => errorUnexpected,
    AuthFailure(:final reason) => switch (reason) {
      AuthFailureReason.invalidCredentials => errorCredentials,
      AuthFailureReason.emailNotConfirmed => errorEmailNotConfirmed,
      AuthFailureReason.emailAlreadyUsed => errorEmailUsed,
      AuthFailureReason.weakPassword => errorWeakPassword,
      AuthFailureReason.tooManyAttempts => errorTooMany,
      AuthFailureReason.sessionExpired => errorSession,
      AuthFailureReason.other => errorUnexpected,
    },
  };
}
