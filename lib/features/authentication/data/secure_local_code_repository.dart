import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/helpers.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef CodeHasher = Future<List<int>> Function(String code, List<int> salt);

/// Argon2id with the parameters recommended by OWASP (19 MiB, 2 passes), away
/// from the interface.
Future<List<int>> argon2Hash(String code, List<int> salt) => Isolate.run(
  () async => (await Argon2id(
    memory: 19456,
    iterations: 2,
    parallelism: 1,
    hashLength: 32,
  ).deriveKeyFromPassword(password: code, nonce: salt)).extractBytes(),
);

/// Keeps the hash and the count of mistakes in the system key store. The count
/// is written before the check, so stopping the application does not give a
/// free attempt.
class SecureLocalCodeRepository implements LocalCodeRepository {
  SecureLocalCodeRepository(
    this._storage, {
    required this._now,
    this._hash = argon2Hash,
  });

  final FlutterSecureStorage _storage;
  final DateTime Function() _now;
  final CodeHasher _hash;

  static String _key(String accountId) => 'local_code.$accountId';

  @override
  Future<bool> isSet(String accountId) =>
      _storage.containsKey(key: _key(accountId));

  @override
  Future<void> remove(String accountId) =>
      _storage.delete(key: _key(accountId));

  @override
  Future<void> save(String accountId, String code) async {
    if (!LocalCodeRules.isValid(code)) throw ArgumentError('invalid code');
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    await _write(accountId, {
      'salt': base64Encode(salt),
      'hash': base64Encode(await _hash(code, salt)),
      'failures': 0,
      'until': 0,
    });
  }

  @override
  Future<UnlockResult> unlock(String accountId, String code) async {
    final record = await _read(accountId);
    if (record == null) return const CodeRevoked();
    final until = DateTime.fromMillisecondsSinceEpoch(record['until']! as int);
    if (_now().isBefore(until)) return UnlockDelayed(until);

    final failures = (record['failures']! as int) + 1;
    final next = _now().add(LocalCodeRules.delayAfter(failures));
    await _write(accountId, {
      ...record,
      'failures': failures,
      'until': next.millisecondsSinceEpoch,
    });
    final hash = await _hash(code, base64Decode(record['salt']! as String));
    if (constantTimeBytesEquality.equals(
      hash,
      base64Decode(record['hash']! as String),
    )) {
      await _write(accountId, {...record, 'failures': 0, 'until': 0});
      return const Unlocked();
    }
    if (failures >= LocalCodeRules.maxFailures) {
      await remove(accountId);
      return const CodeRevoked();
    }
    return WrongCode(attemptsLeft: LocalCodeRules.maxFailures - failures);
  }

  @override
  Future<bool> usesBiometrics(String accountId) async =>
      (await _read(accountId))?['biometrics'] == true;

  @override
  Future<void> useBiometrics(String accountId, {required bool value}) async {
    if (await _read(accountId) case final record?) {
      await _write(accountId, {...record, 'biometrics': value});
    }
  }

  Future<Map<String, Object?>?> _read(String accountId) async =>
      switch (await _storage.read(key: _key(accountId))) {
        null => null,
        final stored => jsonDecode(stored) as Map<String, Object?>,
      };

  Future<void> _write(String accountId, Map<String, Object?> record) =>
      _storage.write(key: _key(accountId), value: jsonEncode(record));
}
