import 'package:dentalflow/features/odontogram/data/local_odontogram_repository.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalOdontogramRepository odontogram;

  setUp(() async {
    account = await OfflineAccount.open();
    odontogram = LocalOdontogramRepository(
      account.workspace,
      newId: () => 'note',
      now: () => DateTime.utc(2027, 1, 11, 9),
    );
  });
  tearDown(() => account.close());

  const tooth = Tooth(16);
  final day = DateTime.utc(2027, 1, 11);
  ToothFinding caries(String id, ToothSurface surface) => ToothFinding(
    id: id,
    tooth: tooth,
    condition: ToothCondition.caries,
    surfaces: {surface},
    notedAt: day,
  );
  Future<DentalChart> chart() => odontogram.watch(practiceId, 'p1').first;

  test('the same condition grows instead of being repeated', () async {
    await odontogram.add(practiceId, 'p1', caries('f1', ToothSurface.mesial));
    await odontogram.add(practiceId, 'p1', caries('f2', ToothSurface.occlusal));
    final finding = (await chart()).findings.single;
    expect(finding.surfaces, {ToothSurface.occlusal, ToothSurface.mesial});
    expect(finding.notedAt, day);
    expect(await account.workspace.waitingChanges(), 2);
  });

  test('treated stays in the history, a mistake does not', () async {
    await odontogram.add(practiceId, 'p1', caries('f1', ToothSurface.mesial));
    await odontogram.resolve('f1', day);
    expect((await chart()).activeOf(tooth), isEmpty);
    expect((await chart()).history, hasLength(2));
    // It came back: a new finding.
    await odontogram.add(practiceId, 'p1', caries('f2', ToothSurface.mesial));
    expect((await chart()).activeOf(tooth).single.id, 'f2');
    await odontogram.remove('f2');
    expect((await chart()).findings.single.id, 'f1');
  });

  test('one note by tooth', () async {
    await odontogram.saveNote(practiceId, 'p1', tooth, '  ');
    expect(await account.workspace.waitingChanges(), 0);
    await odontogram.saveNote(practiceId, 'p1', tooth, 'Sensible');
    await odontogram.saveNote(practiceId, 'p1', tooth, 'Sensible au froid ');
    expect((await chart()).notes, {tooth: 'Sensible au froid'});
    expect(await account.workspace.waitingChanges(), 1);
    await odontogram.saveNote(practiceId, 'p1', tooth, '');
    expect((await chart()).notes, isEmpty);
  });
}
