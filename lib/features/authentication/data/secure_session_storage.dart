import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps the Supabase session in the system key store. By default the package
/// writes it in clear in the preferences.
class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage(this._storage);

  static const _key = 'supabase.session';

  final FlutterSecureStorage _storage;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _key);

  @override
  Future<String?> accessToken() => _storage.read(key: _key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

/// The verifier of the sign-in links, kept the same way.
class SecurePkceStorage extends GotrueAsyncStorage {
  const SecurePkceStorage(this._storage);

  final FlutterSecureStorage _storage;

  static String _name(String key) => 'supabase.pkce.$key';

  @override
  Future<String?> getItem({required String key}) =>
      _storage.read(key: _name(key));

  @override
  Future<void> setItem({required String key, required String value}) =>
      _storage.write(key: _name(key), value: value);

  @override
  Future<void> removeItem({required String key}) =>
      _storage.delete(key: _name(key));
}
