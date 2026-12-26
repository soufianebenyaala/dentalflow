/// Checks shared by forms. Each returns true when the text is acceptable.
abstract final class Validators {
  static final _email = RegExp(r'^\S+@\S+\.\S+$');

  /// Matches the minimum set on the server.
  static const minPasswordLength = 8;

  static bool notBlank(String value) => value.trim().isNotEmpty;

  static bool email(String value) => _email.hasMatch(value.trim());

  static bool password(String value) => value.length >= minPasswordLength;
}
