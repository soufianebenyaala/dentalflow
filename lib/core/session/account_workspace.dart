import 'dart:async';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/database_opener.dart';
import 'package:dentalflow/core/session/workspace.dart';
import 'package:dentalflow/core/sync/sync_coordinator.dart';
import 'package:dentalflow/core/sync/sync_engine.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/core/sync/sync_store.dart';

/// What exists only while an account is open.
class AccountServices {
  const AccountServices({
    required this.accountId,
    required this.database,
    required this.store,
    required this.engine,
    required this.coordinator,
  });

  final String accountId;
  final AppDatabase database;
  final SyncStore store;
  final SyncEngine engine;
  final SyncCoordinator coordinator;
}

/// Opens and closes the database and the synchronization together, so that one
/// account can never use the data of another.
class AccountWorkspace implements Workspace {
  AccountWorkspace({
    required this._opener,
    required this._remote,
    required this._connectivity,
    required this._newId,
    required this._now,
  });

  final DatabaseOpener _opener;
  final SyncRemote _remote;
  final Stream<bool> Function() _connectivity;
  final String Function() _newId;
  final DateTime Function() _now;

  final _statuses = StreamController<SyncStatus>.broadcast();
  StreamSubscription<SyncStatus>? _subscription;
  AccountServices? _services;
  bool _started = false;

  AccountServices get services =>
      _services ?? (throw StateError('no account is open'));

  /// Follows the current account, across sign-outs.
  Stream<SyncStatus> get syncStatuses => _statuses.stream;

  @override
  Future<void> open(String accountId) async {
    if (_services?.accountId == accountId) return;
    await close();
    final database = await _opener.open(accountId);
    final store = SyncStore(database, newId: _newId, now: _now);
    final engine = SyncEngine(
      store: store,
      remote: _remote,
      access: LocalAccess(database, accountId),
    );
    final coordinator = SyncCoordinator(
      engine: engine,
      store: store,
      connectivity: _connectivity(),
    );
    _subscription = coordinator.statuses.listen(_statuses.add);
    _services = AccountServices(
      accountId: accountId,
      database: database,
      store: store,
      engine: engine,
      coordinator: coordinator,
    );
  }

  @override
  Future<void> close() async {
    final services = _services;
    if (services == null) return;
    _services = null;
    _started = false;
    await services.coordinator.stop();
    await _subscription?.cancel();
    await services.database.close();
    _statuses.add(const SyncStatus());
  }

  @override
  Future<void> erase(String accountId) async {
    if (_services?.accountId == accountId) await close();
    await _opener.erase(accountId);
  }

  @override
  Future<int> waitingChanges() async =>
      await _services?.store.countWaiting() ?? 0;

  @override
  Future<void> synchronize() async {
    if (_started) return services.coordinator.sessionRenewed();
    _started = true;
    await services.coordinator.start();
  }
}
