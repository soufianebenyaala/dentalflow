import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

void main() {
  late FakeAuth auth;
  late FakePractices practices;
  late FakeCodes codes;
  late FakeWorkspace workspace;
  late FakeBiometrics biometrics;
  late DateTime now;
  late SessionCubit session;

  setUp(() {
    auth = FakeAuth(remembered: doctor);
    practices = FakePractices(local: const [tunis, sousse]);
    codes = FakeCodes();
    workspace = FakeWorkspace();
    biometrics = FakeBiometrics();
    now = DateTime(2026, 12, 26, 9);
    session = SessionCubit(
      auth: auth,
      workspace: workspace,
      practices: practices,
      codes: codes,
      biometrics: biometrics,
      lockAfter: () => const Duration(minutes: 5),
      now: () => now,
    );
  });

  tearDown(() => session.close());

  test('without a remembered account, asks to sign in', () async {
    auth.remembered = null;
    await session.start();
    expect(session.state, const SessionSignedOut());
    expect(workspace.events, isEmpty);
  });

  test('a known account opens while the server does not answer', () async {
    practices.answer = const Err(NetworkFailure());
    await session.start();
    await pumpEventQueue();
    expect(session.state, isA<SessionReady>());
    expect(workspace.events, ['open account-1', 'synchronize']);
  });

  test('a first opening needs the server, and can be tried again', () async {
    practices = FakePractices(server: const [tunis])
      ..answer = const Err(NetworkFailure());
    session = SessionCubit(
      auth: auth,
      workspace: workspace,
      practices: practices,
      codes: codes,
      biometrics: biometrics,
      lockAfter: () => const Duration(minutes: 5),
      now: () => now,
    );
    await session.start();
    expect(session.state, isA<SessionUnavailable>());
    practices.answer = const Ok(null);
    await session.retry();
    await pumpEventQueue();
    expect(session.state, isA<SessionReady>());
  });

  test('a person without a practice must set one up', () async {
    practices = FakePractices();
    session = SessionCubit(
      auth: auth,
      workspace: workspace,
      practices: practices,
      codes: codes,
      biometrics: biometrics,
      lockAfter: () => const Duration(minutes: 5),
      now: () => now,
    );
    await session.start();
    await pumpEventQueue();
    expect(session.state, const SessionNeedsPractice(doctor));
  });

  test('losing the current practice shows another one', () async {
    await session.start();
    await pumpEventQueue();
    session.selectPractice(sousse);
    practices.server = [tunis];
    await session.refreshPractices();
    await pumpEventQueue();
    expect((session.state as SessionReady).current, tunis);
  });

  group('local code', () {
    setUp(() => codes.code = '204815');

    test('nothing opens before the code', () async {
      await session.start();
      expect(session.state, const SessionLocked(doctor));
      expect(workspace.events, isEmpty);
      expect(await session.unlock('999999'), isA<WrongCode>());
      expect(session.state, const SessionLocked(doctor));
      expect(await session.unlock('204815'), const Unlocked());
      await pumpEventQueue();
      expect(session.state, isA<SessionReady>());
    });

    test('locks after five minutes away, not before', () async {
      await session.start();
      await session.unlock('204815');
      await pumpEventQueue();
      session.applicationHidden();
      now = now.add(const Duration(minutes: 4));
      await session.applicationShown();
      expect(session.state, isA<SessionReady>());
      session.applicationHidden();
      now = now.add(const Duration(minutes: 5));
      await session.applicationShown();
      expect(session.state, const SessionLocked(doctor));
      // Synchronization goes on, but its news must not unlock.
      await practices.refreshMemberships();
      await pumpEventQueue();
      expect(session.state, const SessionLocked(doctor));
    });
  });

  test('signing out keeps local data unless erasing is chosen', () async {
    await session.start();
    await session.signOut();
    expect(session.state, const SessionSignedOut());
    expect(workspace.events, isNot(contains('erase account-1')));
    await session.signedIn(doctor);
    await pumpEventQueue();
    await session.signOut(erase: true);
    expect(workspace.events, contains('erase account-1'));
    expect(auth.remembered, isNull);
  });

  test('a recovery link closes the account and asks a password', () async {
    await session.start();
    await pumpEventQueue();
    auth.openRecoveryLink();
    await pumpEventQueue();
    expect(session.state, const SessionRecovering());
    expect(workspace.events.last, 'close');
  });

  test('renewing the session keeps the work open', () async {
    await session.start();
    await pumpEventQueue();
    session.selectPractice(sousse);
    await session.signedIn(doctor);
    expect((session.state as SessionReady).current, sousse);
    expect(workspace.events.where((e) => e.startsWith('open')), hasLength(1));
  });

  test(
    'a recognized finger opens the application, and only when chosen',
    () async {
      codes.code = '204815';
      await session.start();
      biometrics.available = true;
      expect(await session.unlockWithBiometrics(''), isFalse);
      expect(biometrics.asked, 0);

      codes.biometrics = true;
      biometrics.recognized = false;
      expect(await session.unlockWithBiometrics(''), isFalse);
      expect(session.state, isA<SessionLocked>());

      biometrics.recognized = true;
      expect(await session.unlockWithBiometrics(''), isTrue);
      await pumpEventQueue();
      expect(session.state, isA<SessionReady>());
    },
  );

  test('biometrics are tried once before they are relied on', () async {
    codes.code = '204815';
    await session.start();
    biometrics
      ..available = true
      ..recognized = false;
    expect(await session.useBiometrics(value: true, reason: ''), isFalse);
    expect(codes.biometrics, isFalse);
    biometrics.recognized = true;
    expect(await session.useBiometrics(value: true, reason: ''), isTrue);
    expect(codes.biometrics, isTrue);
  });
}
