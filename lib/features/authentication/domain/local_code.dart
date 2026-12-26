import 'package:equatable/equatable.dart';

/// Rules of the code that opens the application on this device. It is not the
/// account password.
abstract final class LocalCodeRules {
  static const length = 6;

  /// After this many mistakes only the account password opens the application.
  static const maxFailures = 10;
  static const _freeFailures = 3;

  /// Minutes away from the application that lock it.
  static const lockChoices = [1, 5, 15];

  static bool isValid(String code) =>
      RegExp('^[0-9]{$length}\$').hasMatch(code) && !_isTrivial(code);

  /// 111111, 123456 or 654321.
  static bool _isTrivial(String code) {
    final steps = {
      for (var i = 1; i < code.length; i++)
        code.codeUnitAt(i) - code.codeUnitAt(i - 1),
    };
    return steps.length == 1 && steps.single.abs() <= 1;
  }

  /// Waiting time after [failures] mistakes: none for the first ones, then
  /// 30 s, 1 min, 2 min and so on.
  static Duration delayAfter(int failures) => failures < _freeFailures
      ? Duration.zero
      : Duration(seconds: 30 << (failures - _freeFailures));
}

sealed class UnlockResult extends Equatable {
  const UnlockResult();

  @override
  List<Object?> get props => [];
}

final class Unlocked extends UnlockResult {
  const Unlocked();
}

final class WrongCode extends UnlockResult {
  const WrongCode({required this.attemptsLeft});

  final int attemptsLeft;

  @override
  List<Object?> get props => [attemptsLeft];
}

/// Too early. The code was not checked.
final class UnlockDelayed extends UnlockResult {
  const UnlockDelayed(this.until);

  final DateTime until;

  @override
  List<Object?> get props => [until];
}

/// The code was removed after too many mistakes.
final class CodeRevoked extends UnlockResult {
  const CodeRevoked();
}

abstract interface class LocalCodeRepository {
  Future<bool> isSet(String accountId);

  Future<void> save(String accountId, String code);

  Future<UnlockResult> unlock(String accountId, String code);

  /// Forgets the fingerprint or the face as well.
  Future<void> remove(String accountId);

  /// Whether a fingerprint or a face replaces the code. Never without a code.
  Future<bool> usesBiometrics(String accountId);

  Future<void> useBiometrics(String accountId, {required bool value});
}

/// The fingerprint or face reader of the device.
abstract interface class Biometrics {
  /// The device has a reader, and someone is registered on it.
  Future<bool> isAvailable();

  /// False when the person was not recognized, or cancelled.
  Future<bool> recognize(String reason);
}
