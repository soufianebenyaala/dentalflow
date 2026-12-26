import 'dart:convert';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/error/supabase_failures.dart';
import 'package:dentalflow/features/authentication/domain/account.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(
    this._auth,
    this._storage, {
    required this._redirectUrl,
  });

  static const _accountKey = 'account';

  final GoTrueClient _auth;
  final FlutterSecureStorage _storage;
  final String _redirectUrl;

  @override
  Future<Account?> rememberedAccount() async {
    final stored = await _storage.read(key: _accountKey);
    if (stored == null) return null;
    final json = jsonDecode(stored) as Map<String, Object?>;
    return Account(
      id: json['id']! as String,
      email: json['email']! as String,
      fullName: json['full_name'] as String?,
    );
  }

  /// Written by us and not read from the Supabase session, which the package
  /// deletes when the server refuses to renew it. Offline work must survive
  /// that, see docs/offline_first.md.
  Future<Account> _remember(User user) async {
    final account = Account(
      id: user.id,
      email: user.email ?? '',
      fullName: user.userMetadata?['full_name'] as String?,
    );
    await _storage.write(
      key: _accountKey,
      value: jsonEncode({
        'id': account.id,
        'email': account.email,
        'full_name': account.fullName,
      }),
    );
    return account;
  }

  @override
  Stream<void> get recoveryRequests => _auth.onAuthStateChange
      .where((state) => state.event == AuthChangeEvent.passwordRecovery)
      .handleError((Object _) {
        // An invalid or expired link. The person asks for another one.
      });

  @override
  Future<Result<Account>> signIn(String email, String password) =>
      guardSupabase(() async {
        final answer = await _auth.signInWithPassword(
          email: email.trim(),
          password: password,
        );
        return _remember(answer.user!);
      });

  @override
  Future<Result<Account?>> register(Registration registration) =>
      guardSupabase(() async {
        final phone = registration.phone?.trim() ?? '';
        final answer = await _auth.signUp(
          email: registration.email.trim(),
          password: registration.password,
          emailRedirectTo: _redirectUrl,
          data: {
            'full_name': registration.fullName.trim(),
            'locale': registration.languageCode,
            if (phone.isNotEmpty) 'phone': phone,
          },
        );
        return answer.session == null ? null : _remember(answer.user!);
      });

  @override
  Future<Result<void>> sendPasswordReset(String email) => guardSupabase(
    () => _auth.resetPasswordForEmail(email.trim(), redirectTo: _redirectUrl),
  );

  @override
  Future<Result<Account>> saveNewPassword(String password) => guardSupabase(
    () async {
      final answer = await _auth.updateUser(UserAttributes(password: password));
      return _remember(answer.user!);
    },
  );

  @override
  Future<Result<void>> signOutElsewhere() =>
      guardSupabase(() => _auth.signOut(scope: SignOutScope.others));

  @override
  Future<void> signOut() async {
    await _storage.delete(key: _accountKey);
    // This device only. Without a network the session is still removed here.
    await guardSupabase(() => _auth.signOut(scope: SignOutScope.local));
  }
}
