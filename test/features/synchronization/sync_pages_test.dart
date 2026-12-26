import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/core/sync/sync_store.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app.dart';

final at = DateTime.utc(2026, 12, 26, 10, 5);

final conflict = SyncConflict(
  seq: 7,
  subject: SyncSubject.patient,
  detail: 'Amira Ben Salah',
  mineAt: at,
  otherName: 'Ines Gharbi',
  otherAt: DateTime.utc(2026, 12, 26, 10, 3),
  fields: const [
    ConflictField(
      name: 'phone',
      kind: FieldKind.text,
      mine: '+216 20 000 118',
      theirs: '+216 20 000 119',
    ),
    ConflictField(
      name: 'address',
      kind: FieldKind.text,
      mine: 'El Menzah 6',
      theirs: null,
    ),
  ],
);

SyncItem item(
  String id,
  SyncSubject subject,
  SyncAction action, [
  SyncItemState state = SyncItemState.waiting,
]) => SyncItem(
  id: id,
  subject: subject,
  action: action,
  state: state,
  at: at,
  detail: 'Amira Ben Salah',
);

final waiting = SyncOverview(
  items: [
    item('1', SyncSubject.patient, SyncAction.changed),
    item('2', SyncSubject.payment, SyncAction.created),
    item('3', SyncSubject.document, SyncAction.created),
  ],
);

final inConflict = SyncOverview(
  conflicts: [conflict],
  items: [
    item('1', SyncSubject.patient, SyncAction.changed, SyncItemState.conflict),
    ...waiting.items.skip(1),
  ],
);

final refused = SyncOverview(
  refusals: [
    SyncRefusal(
      seq: 9,
      subject: SyncSubject.invoice,
      action: SyncAction.created,
      reason: RefusalReason.billing,
      at: at,
      detail: 'Amira Ben Salah',
    ),
  ],
);

const conflictStatus = SyncStatus(queue: QueueSummary(conflicts: 1));

Future<TestApp> open(
  WidgetTester tester,
  SyncOverview overview,
  SyncStatus status, {
  Size size = const Size(390, 1200),
  String location = Routes.sync,
  AppLanguage language = AppLanguage.french,
}) async {
  final app = TestApp(settings: DeviceSettings(language: language));
  app.syncOverview.overview = overview;
  await app.pump(tester, size: size, location: location);
  app.statuses.add(status);
  await tester.pumpAndSettle();
  return app;
}

void main() {
  setUpAll(loadFonts);

  Future<void> press(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('says that all is well, and when', (tester) async {
    final app = await open(
      tester,
      const SyncOverview(),
      SyncStatus(lastSuccess: DateTime(2026, 12, 26, 8, 58)),
    );
    expect(find.text('Tout est enregistré et synchronisé.'), findsOneWidget);
    expect(find.textContaining('08:58'), findsOneWidget);
    expect(find.text('Rien en attente'), findsOneWidget);
    final before = app.workspace.events.length;
    await press(tester, 'Synchroniser maintenant');
    expect(app.workspace.events.skip(before), ['synchronize']);
  });

  testWidgets('lists what waits', (tester) async {
    await open(
      tester,
      waiting,
      const SyncStatus(queue: QueueSummary(pending: 3)),
    );
    expect(
      find.text('3 modifications partiront automatiquement.'),
      findsOneWidget,
    );
    expect(find.textContaining('Paiement'), findsOneWidget);
  });

  testWidgets('a conflict is solved on its own page on a phone', (
    tester,
  ) async {
    final app = await open(tester, inConflict, conflictStatus);
    await press(tester, 'Examiner le conflit');
    expect(find.textContaining('+216 20 000 119'), findsOneWidget);
    expect(find.text('Vide'), findsOneWidget);
    await press(tester, 'L’autre version');
    await press(tester, 'Garder cette version');
    expect(app.syncOverview.kept, [(7, false)]);
    expect(find.text('Ce conflit est déjà résolu'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('and in place on a computer', (tester) async {
    final app = await open(tester, inConflict, conflictStatus, size: laptop);
    expect(find.text('Examiner le conflit'), findsNothing);
    await press(tester, 'Garder cette version');
    expect(app.syncOverview.kept, [(7, true)]);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('a refusal is tried again, or given up after a question', (
    tester,
  ) async {
    final app = await open(
      tester,
      refused,
      const SyncStatus(queue: QueueSummary(rejected: 1)),
    );
    expect(
      find.text('La facture ou son solde ne le permet pas.'),
      findsOneWidget,
    );
    await press(tester, 'Réessayer');
    expect(app.syncOverview.retried, [9]);
    await press(tester, 'Abandonner');
    await press(tester, 'Annuler');
    expect(app.syncOverview.discarded, isEmpty);
    await press(tester, 'Abandonner');
    await press(tester, 'Abandonner');
    expect(app.syncOverview.discarded, [9]);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('the badge opens the page', (tester) async {
    await open(tester, waiting, const SyncStatus(), location: Routes.patients);
    await tester.tap(find.byTooltip('Synchronisation'));
    await tester.pumpAndSettle();
    expect(find.text('Opérations en attente'), findsOneWidget);
  });

  testWidgets('fits in Arabic with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (overview, location) in [
      (refused, Routes.sync),
      (inConflict, Routes.sync),
      (inConflict, Routes.syncConflict(7)),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        overview,
        conflictStatus,
        location: location,
        language: AppLanguage.arabic,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
