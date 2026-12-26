import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/treatments/data/local_treatment_repository.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalTreatmentRepository treatments;
  final now = DateTime.utc(2027, 1, 11, 9);

  setUp(() async {
    account = await OfflineAccount.open();
    treatments = LocalTreatmentRepository(account.workspace, now: () => now);
    await account.addPatient('p1', 'Amira Ben Salah');
  });
  tearDown(() => account.close());

  const filling = CareService(
    id: 's1',
    name: 'Obturation composite',
    durationMinutes: 45,
    price: Money(120000),
  );
  TreatmentItem item(String id, {Tooth? tooth}) => TreatmentItem(
    id: id,
    label: filling.name,
    serviceId: filling.id,
    tooth: tooth,
    surfaces: {if (tooth != null) ToothSurface.occlusal},
    price: filling.price,
  );
  Future<TreatmentPlan> plan() async =>
      (await treatments.watchPlans(practiceId, patientId: 'p1').first).single;

  test('the catalogue is created, changed and archived', () async {
    await treatments.saveService(practiceId, filling);
    expect(await treatments.watchServices(practiceId).first, [filling]);
    const dearer = CareService(id: 's1', name: 'Composite', price: Money(1));
    await treatments.saveService(practiceId, dearer);
    expect(await treatments.watchServices(practiceId).first, [dearer]);
    await treatments.archiveService('s1');
    expect(await treatments.watchServices(practiceId).first, isEmpty);
  });

  test('a plan keeps its prices when the catalogue changes', () async {
    await treatments.saveService(practiceId, filling);
    await treatments.createPlan(
      practiceId,
      id: 'plan',
      patientId: 'p1',
      title: ' Soins ',
    );
    await treatments.addItem(
      practiceId,
      'plan',
      item('i1', tooth: const Tooth(16)),
    );
    await treatments.addItem(practiceId, 'plan', item('i2'));
    await treatments.saveService(
      practiceId,
      const CareService(id: 's1', name: 'Autre', price: Money(999000)),
    );
    final read = await plan();
    expect(read.title, 'Soins');
    expect(read.patientName, 'Amira Ben Salah');
    expect(read.total, const Money(240000));
    expect([for (final item in read.items) item.id], ['i1', 'i2']);
    expect(read.items.first.tooth, const Tooth(16));
    expect(read.items.first.surfaces, {ToothSurface.occlusal});
    expect(read.items.first.label, 'Obturation composite');
  });

  test('agreement, progress and end', () async {
    await treatments.createPlan(
      practiceId,
      id: 'plan',
      patientId: 'p1',
      title: 'Soins',
    );
    await treatments.addItem(practiceId, 'plan', item('i1'));
    await treatments.addItem(practiceId, 'plan', item('i2'));
    expect((await plan()).stage, PlanStage.waiting);
    await treatments.acceptPlan('plan');
    expect((await plan()).acceptedAt, now);
    await treatments.changeItemStatus(practiceId, 'i1', ItemStatus.done);
    expect((await plan()).items.first.completedAt, now);
    expect((await plan()).stage, PlanStage.accepted);
    // What is taken out no longer counts, in the progress or in the total.
    await treatments.changeItemStatus(practiceId, 'i2', ItemStatus.cancelled);
    expect((await plan()).stage, PlanStage.completed);
    expect((await plan()).total, const Money(120000));
    await treatments.changeItemStatus(practiceId, 'i1', ItemStatus.planned);
    expect((await plan()).items.single.completedAt, isNull);
    await treatments.cancelPlan('plan');
    expect(await treatments.watchPlans(practiceId).first, isEmpty);
  });
}
