import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';

const _signedOutPages = {
  Routes.welcome,
  Routes.login,
  Routes.register,
  Routes.forgotPassword,
};

const _entryPages = {
  ..._signedOutPages,
  Routes.splash,
  Routes.unlock,
  Routes.resetPassword,
};

/// Where the session allows to be. Null means stay. The page asked for is kept
/// in `from`, so that a link opens after signing in or unlocking.
String? sessionRedirect(
  SessionState session,
  Uri location, {
  required bool desktop,
}) {
  final path = location.path;
  final from = location.queryParameters['from'];

  String withOrigin(String target) {
    final origin = from ?? (_entryPages.contains(path) ? null : '$location');
    return origin == null || origin == '/' || path == Routes.setup
        ? target
        : Uri(path: target, queryParameters: {'from': origin}).toString();
  }

  String? only(String page) => path == page ? null : withOrigin(page);

  return switch (session) {
    SessionStarting() || SessionUnavailable() => only(Routes.splash),
    SessionSignedOut() =>
      _signedOutPages.contains(path)
          ? null
          : withOrigin(desktop ? Routes.login : Routes.welcome),
    SessionRecovering() =>
      path == Routes.resetPassword ? null : Routes.resetPassword,
    SessionLocked() => only(Routes.unlock),
    SessionNeedsPractice() => path == Routes.setup ? null : Routes.setup,
    // The setup page stays open to invite the team, once the practice exists.
    SessionReady() => _entryPages.contains(path) ? originOf(location) : null,
  };
}

/// Only a page of the application, never an address from outside.
String originOf(Uri location) {
  final from = location.queryParameters['from'];
  return from != null && from.startsWith('/') && !from.startsWith('//')
      ? from
      : Routes.home;
}
