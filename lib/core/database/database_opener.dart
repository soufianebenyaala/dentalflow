import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Where the key of each local database is kept.
abstract interface class DatabaseKeyStore {
  Future<String?> read(String accountId);

  Future<void> write(String accountId, String key);

  Future<void> delete(String accountId);
}

class SecureDatabaseKeyStore implements DatabaseKeyStore {
  const SecureDatabaseKeyStore(this._storage);

  final FlutterSecureStorage _storage;

  static String _name(String accountId) => 'database_key.$accountId';

  @override
  Future<String?> read(String accountId) =>
      _storage.read(key: _name(accountId));

  @override
  Future<void> write(String accountId, String key) =>
      _storage.write(key: _name(accountId), value: key);

  @override
  Future<void> delete(String accountId) =>
      _storage.delete(key: _name(accountId));
}

/// Opens the encrypted database of an account. Each account has its own file
/// and its own random key.
class DatabaseOpener {
  DatabaseOpener({
    required this._directory,
    required this._keys,
    required this._now,
  });

  final Directory _directory;
  final DatabaseKeyStore _keys;
  final DateTime Function() _now;

  File _file(String accountId) =>
      File(p.join(_directory.path, 'account_$accountId.db'));

  Future<AppDatabase> open(String accountId) async {
    final file = _file(accountId);
    var key = await _keys.read(accountId);
    if (await file.exists() && (key == null || !_opens(file, key))) {
      // The key was lost, for example after the system erased its key store.
      // The file is set aside, never deleted: it may hold unsent changes.
      await _setAside(file);
      key = null;
    }
    if (key == null) {
      key = _newKey();
      await _keys.write(accountId, key);
    }
    await file.parent.create(recursive: true);
    final secret = key;
    return AppDatabase(
      NativeDatabase.createInBackground(
        file,
        setup: (database) => _unlock(database, secret),
      ),
    );
  }

  /// Deletes the local data of an account. Only after an explicit choice, and
  /// once its database is closed.
  Future<void> erase(String accountId) async {
    for (final file in _withCompanions(_file(accountId))) {
      if (await file.exists()) await file.delete();
    }
    await _keys.delete(accountId);
  }

  Future<void> _setAside(File file) async {
    final suffix = _now().toUtc().millisecondsSinceEpoch;
    for (final part in _withCompanions(file)) {
      if (await part.exists()) await part.rename('${part.path}.$suffix.locked');
    }
  }

  static List<File> _withCompanions(File file) => [
    file,
    File('${file.path}-wal'),
    File('${file.path}-shm'),
  ];

  /// Only a wrong key makes this false. Other errors, such as a full disk, are
  /// thrown: they must not set a good file aside.
  static bool _opens(File file, String key) {
    final database = sqlite3.open(file.path);
    try {
      _unlock(database, key);
      return true;
    } on SqliteException catch (error) {
      const notADatabase = 26;
      if (error.resultCode == notADatabase) return false;
      rethrow;
    } finally {
      database.close();
    }
  }

  static void _unlock(Database database, String key) {
    if (database.select('PRAGMA cipher').isEmpty) {
      throw StateError('this build of SQLite cannot encrypt');
    }
    database
      ..execute("PRAGMA key = '$key'")
      ..execute('SELECT count(*) FROM sqlite_master')
      ..execute('PRAGMA journal_mode = WAL')
      ..execute('PRAGMA busy_timeout = 5000');
  }

  static String _newKey() {
    final random = Random.secure();
    return base64Url.encode(List.generate(32, (_) => random.nextInt(256)));
  }
}
