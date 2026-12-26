import 'package:timezone/data/latest_10y.dart' as data;
import 'package:timezone/timezone.dart' as tz;

/// The clock on the wall of the practice, whatever the zone of the device.
///
/// A wall time is a [DateTime] in UTC whose fields are what the clock shows. It
/// is never an instant: it goes through [toInstant] before being saved.
class PracticeTime {
  PracticeTime(this.zone) : _location = _find(zone);

  final String zone;

  static const defaultZone = 'Africa/Tunis';
  static bool _loaded = false;

  final tz.Location _location;

  static tz.Location _find(String zone) {
    if (!_loaded) {
      data.initializeTimeZones();
      _loaded = true;
    }
    return tz.timeZoneDatabase.locations[zone] ?? tz.getLocation(defaultZone);
  }

  DateTime toWall(DateTime instant) {
    final t = tz.TZDateTime.from(instant, _location);
    return DateTime.utc(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }

  DateTime toInstant(DateTime wall) => DateTime.fromMicrosecondsSinceEpoch(
    tz.TZDateTime(
      _location,
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
    ).microsecondsSinceEpoch,
    isUtc: true,
  );
}
