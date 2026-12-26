import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_consultations.dart';

void main() {
  const diagnosis = ConsultationField.diagnosis;
  const notes = ConsultationField.notes;

  test('a diagnosis is needed to finalize', () {
    expect(amiraDraft.canFinalize, isTrue);
    expect(amiraDraft.withText(diagnosis, '  ').canFinalize, isFalse);
    expect(
      amiraDraft.withText(diagnosis, '').texts,
      isNot(contains(diagnosis)),
    );
    expect(amiraCrown.canFinalize, isFalse);
  });

  test('changes made on two sides since the same version are joined', () {
    final mine = amiraDraft.withText(diagnosis, 'le mien');
    final theirs = amiraDraft
        .withText(diagnosis, 'le leur')
        .withText(notes, 'note reçue')
        .copyWith(nextVisit: NextVisit.sixMonths);
    final merged = mine.rebased(base: amiraDraft, onto: theirs);
    expect(merged.text(diagnosis), 'le mien');
    expect(merged.text(notes), 'note reçue');
    expect(merged.nextVisit, NextVisit.sixMonths);
  });

  test('a text erased here stays erased', () {
    final mine = amiraDraft.withText(diagnosis, '');
    final merged = mine.rebased(base: amiraDraft, onto: amiraDraft);
    expect(merged.text(diagnosis), '');
  });

  test('a correction is a new draft that points at the original', () {
    final correction = amiraCrown.amendment('c9');
    expect(correction.isFinalized, isFalse);
    expect(correction.amendsId, 'c2');
    expect(correction.texts, amiraCrown.texts);
    expect(correction.savedAt, isNull);
  });

  test('the changes of one person within minutes are one', () {
    ConsultationChange change(
      int minute,
      String author,
      Set<ConsultationField> fields, [
      ChangeKind kind = ChangeKind.edited,
    ]) => ConsultationChange(
      kind: kind,
      at: DateTime.utc(2027, 1, 11, 10, minute),
      author: author,
      fields: fields,
    );
    final grouped = ConsultationChange.grouped([
      change(41, 'A', {diagnosis}),
      change(38, 'A', {ConsultationField.examination}),
      change(20, 'A', {notes}),
      change(19, 'B', {notes}),
      change(18, 'B', {}, ChangeKind.opened),
    ]);
    expect(grouped, hasLength(4));
    expect(grouped.first.at.minute, 41);
    expect(grouped.first.fields, {diagnosis, ConsultationField.examination});
    expect(grouped.last.kind, ChangeKind.opened);
  });
}
