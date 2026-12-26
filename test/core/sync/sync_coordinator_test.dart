import 'dart:async';
import 'dart:math';

import 'package:dentalflow/core/sync/sync_coordinator.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/core/sync/sync_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_server.dart';
import '../../support/sync_harness.dart';

void main() {
  late FakeServer server;
  late Device device;
  late StreamController<bool> network;
  late SyncCoordinator coordinator;

  setUp(() async {
    server = FakeServer();
    device = Device(server);
    await device.join();
    network = StreamController<bool>.broadcast();
    coordinator = SyncCoordinator(
      engine: device.engine,
      store: device.store,
      connectivity: network.stream,
      debounce: const Duration(milliseconds: 20),
    );
  });

  tearDown(() async {
    await coordinator.stop();
    await network.close();
    await device.db.close();
  });

  Future<SyncStatus> until(SyncDisplay display) async =>
      coordinator.status.display == display
      ? coordinator.status
      : await coordinator.statuses
            .firstWhere((s) => s.display == display)
            .timeout(const Duration(seconds: 5));

  test('synchronizes at start and after a change', () async {
    await coordinator.start();
    await until(SyncDisplay.upToDate);
    final id = await device.addPatient('Amira');
    await until(SyncDisplay.waiting);
    final status = await until(SyncDisplay.upToDate);
    expect(status.queue.total, 0);
    expect(server.table('patients'), contains(id));
  });

  test('is offline without an answer, and resumes with the network', () async {
    server.failure = SyncProblem.unreachable;
    await coordinator.start();
    await until(SyncDisplay.offline);
    await device.addPatient('Amira');
    server.failure = null;
    network.add(true);
    final status = await until(SyncDisplay.upToDate);
    expect(status.queue.total, 0);
  });

  test('a network alone does not mean up to date', () async {
    server.failure = SyncProblem.unreachable;
    await coordinator.start();
    network.add(true);
    await until(SyncDisplay.offline);
    await pumpEventQueue();
    expect(coordinator.status.display, SyncDisplay.offline);
  });

  test('an expired session pauses until the person signs in', () async {
    server.failure = SyncProblem.sessionExpired;
    await coordinator.start();
    final status = await until(SyncDisplay.retry);
    expect(status.sessionExpired, isTrue);
    server.failure = null;
    await coordinator.sessionRenewed();
    expect(coordinator.status.display, SyncDisplay.upToDate);
  });

  test('two requests share one cycle', () async {
    await device.addPatient('Amira');
    await Future.wait([coordinator.syncNow(), coordinator.syncNow()]);
    expect(server.pushes, hasLength(1));
  });

  test('a problem comes before every other state', () {
    const status = SyncStatus(
      queue: QueueSummary(pending: 3, conflicts: 1, rejected: 1),
      offline: true,
      running: true,
    );
    expect(status.display, SyncDisplay.conflict);
    expect(const SyncStatus().display, SyncDisplay.waiting);
  });

  test('retries wait longer each time, up to about five minutes', () {
    final random = Random(1);
    for (final (attempt, seconds) in [(1, 2), (2, 4), (3, 8), (20, 300)]) {
      final delay = retryDelay(attempt, random).inMilliseconds / 1000;
      expect(delay, inInclusiveRange(seconds * 0.75, seconds * 1.25));
    }
  });
}
