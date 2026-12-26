import 'package:dentalflow/features/authentication/data/secure_local_code_repository.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const storage = FlutterSecureStorage();
  late DateTime now;
  late SecureLocalCodeRepository codes;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    now = DateTime(2026, 12, 26, 9);
    codes = SecureLocalCodeRepository(
      storage,
      now: () => now,
      hash: (code, salt) async => [...salt, ...code.codeUnits],
    );
    await codes.save('a', '204815');
  });

  test('refuses trivial codes', () {
    for (final code in ['111111', '123456', '654321', '12345', '12345a']) {
      expect(LocalCodeRules.isValid(code), isFalse, reason: code);
    }
    expect(LocalCodeRules.isValid('204815'), isTrue);
  });

  test('waits longer after each mistake, even for the right code', () async {
    expect(await codes.unlock('a', '1'), const WrongCode(attemptsLeft: 9));
    expect(await codes.unlock('a', '1'), const WrongCode(attemptsLeft: 8));
    expect(await codes.unlock('a', '1'), const WrongCode(attemptsLeft: 7));
    expect(
      await codes.unlock('a', '204815'),
      UnlockDelayed(now.add(const Duration(seconds: 30))),
    );
    now = now.add(const Duration(seconds: 30));
    expect(await codes.unlock('a', '1'), const WrongCode(attemptsLeft: 6));
    now = now.add(const Duration(seconds: 59));
    expect(await codes.unlock('a', '204815'), isA<UnlockDelayed>());
    now = now.add(const Duration(seconds: 1));
    expect(await codes.unlock('a', '204815'), const Unlocked());
    // The count starts again.
    expect(await codes.unlock('a', '1'), const WrongCode(attemptsLeft: 9));
  });

  test('ten mistakes remove the code', () async {
    late UnlockResult last;
    for (var i = 0; i < LocalCodeRules.maxFailures; i++) {
      last = await codes.unlock('a', '1');
      now = now.add(const Duration(days: 1));
    }
    expect(last, const CodeRevoked());
    expect(await codes.isSet('a'), isFalse);
    expect(await codes.unlock('a', '204815'), const CodeRevoked());
  });

  test('the code is not stored, and the real hash works', () async {
    final real = SecureLocalCodeRepository(storage, now: () => now);
    await real.save('a', '204815');
    final stored = await storage.readAll();
    expect(stored.values.join(), isNot(contains('204815')));
    expect(await real.unlock('a', '204816'), isA<WrongCode>());
    expect(await real.unlock('a', '204815'), const Unlocked());
  });
}
