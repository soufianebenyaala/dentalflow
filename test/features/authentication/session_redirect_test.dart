import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/router/session_redirect.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

void main() {
  const ready = SessionReady(
    account: doctor,
    memberships: [tunis],
    current: tunis,
  );

  String? go(SessionState session, String location, {bool desktop = false}) =>
      sessionRedirect(session, Uri.parse(location), desktop: desktop);

  test('each session state leads to its page', () {
    for (final (session, page) in [
      (const SessionStarting(), Routes.splash),
      (const SessionUnavailable(doctor, NetworkFailure()), Routes.splash),
      (const SessionSignedOut(), Routes.welcome),
      (const SessionRecovering(), Routes.resetPassword),
      (const SessionLocked(doctor), Routes.unlock),
      (const SessionNeedsPractice(doctor), Routes.setup),
    ]) {
      expect(Uri.parse(go(session, Routes.home)!).path, page);
      expect(go(session, page), isNull, reason: 'no loop on $page');
    }
    expect(go(ready, Routes.home), isNull);
    expect(go(ready, Routes.setup), isNull);
    expect(go(ready, Routes.login), Routes.home);
  });

  test('a computer starts with the sign-in page', () {
    final target = go(const SessionSignedOut(), Routes.home, desktop: true)!;
    expect(Uri.parse(target).path, Routes.login);
  });

  test('the page asked for opens after unlocking', () {
    final splash = go(const SessionStarting(), '/patients?q=ben')!;
    final unlock = go(const SessionLocked(doctor), splash)!;
    expect(Uri.parse(unlock).path, Routes.unlock);
    expect(go(ready, unlock), '/patients?q=ben');
  });

  test('never leaves for an outside address', () {
    for (final from in ['https://evil.example', '//evil.example']) {
      expect(
        go(ready, '${Routes.login}?from=${Uri.encodeComponent(from)}'),
        Routes.home,
      );
    }
  });
}
