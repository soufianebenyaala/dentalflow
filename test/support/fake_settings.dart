import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/settings/domain/local_storage.dart';
import 'package:dentalflow/features/settings/domain/practice_settings.dart';

/// The practice of the design.
class FakePracticeSettings implements PracticeSettingsRepository {
  PracticeSettings practice = PracticeSettings(
    name: 'Cabinet dentaire El Menzah',
    phone: '+216 71 000 010',
    address: '12 rue des Orangers, El Menzah',
    region: 'Tunis',
    hours: OpeningHours.fromJson({
      for (final day in ['mon', 'tue', 'wed', 'thu', 'fri'])
        day: [
          ['08:30', '12:00'],
          ['14:00', '17:30'],
        ],
      'sat': [
        ['08:30', '13:00'],
      ],
    }),
  );
  OwnProfile profile = const OwnProfile(
    memberId: 'm1',
    name: 'Dr Leïla Mansouri',
    isDentist: true,
    licenseNumber: '1234',
  );
  Result<void> answer = const Ok(null);
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = () async => unawaited(changes.cancel());
  });

  @override
  Stream<PracticeSettings?> watchPractice(String practiceId) =>
      _watch(() => practice);

  @override
  Stream<OwnProfile?> watchProfile(String practiceId) => _watch(() => profile);

  @override
  Future<Result<void>> savePractice(
    String practiceId,
    PracticeSettings settings,
  ) async {
    if (answer is Ok) practice = settings;
    _changes.add(null);
    return answer;
  }

  @override
  Future<Result<void>> saveProfile(OwnProfile profile) async {
    if (answer is Ok) this.profile = profile;
    _changes.add(null);
    return answer;
  }
}

class FakeStorage implements LocalStorageRepository {
  static const _mega = 1024 * 1024;

  LocalStorage storage = const LocalStorage(
    records: 210 * _mega,
    xrays: 780 * _mega,
    photos: 190 * _mega,
    pdfs: 48 * _mega,
    free: 900 * _mega,
  );

  @override
  Future<Result<LocalStorage>> measure() async => Ok(storage);

  @override
  Future<Result<void>> freeSentFiles() async {
    storage = const LocalStorage(records: 210 * _mega, xrays: 118 * _mega);
    return const Ok(null);
  }
}
