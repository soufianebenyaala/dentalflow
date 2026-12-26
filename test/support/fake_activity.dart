import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/dashboard/domain/activity.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';

/// The activity of the design, on Monday 11 January 2027.
final designActivity = [
  Activity(
    id: 'xray',
    kind: ActivityKind.document,
    patientId: 'hedi',
    patientName: 'Hedi Chaabane',
    at: DateTime.utc(2027, 1, 11, 8, 50),
    document: DocumentKind.xray,
  ),
  Activity(
    id: 'rx',
    kind: ActivityKind.prescription,
    patientId: 'rim',
    patientName: 'Rim Ayari',
    at: DateTime.utc(2027, 1, 11, 8, 42),
  ),
  Activity(
    id: 'pay',
    kind: ActivityKind.payment,
    patientId: 'amira',
    patientName: 'Amira Ben Salah',
    at: DateTime.utc(2027, 1, 11, 8, 12),
    amount: const Money(100000),
  ),
];

class FakeActivity implements ActivityRepository {
  FakeActivity([this.all = const []]);

  final List<Activity> all;

  @override
  Stream<List<Activity>> watchLatest(
    String practiceId, {
    required Set<ActivityKind> kinds,
    int limit = 3,
  }) => Stream.multi(
    (listener) => listener.add([
      for (final activity in all)
        if (kinds.contains(activity.kind)) activity,
    ]),
  );
}
