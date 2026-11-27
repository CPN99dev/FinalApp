/// Data types shared across the app.
library;

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// Timestamp format stored in SQLite: yyyy-MM-ddTHH:mm (local time).
String tsToDb(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${_two(t.month)}-${_two(t.day)}'
    'T${_two(t.hour)}:${_two(t.minute)}';

DateTime tsFromDb(String s) => DateTime.parse(s);

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

String fmtDay(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';
String fmtDayShort(DateTime d) => '${_two(d.day)}/${_two(d.month)}';
String fmtTs(DateTime t) => '${fmtDay(t)} ${_two(t.hour)}:${_two(t.minute)}';
String fmtKwh(double v) => '${v.toStringAsFixed(1)} kWh';

String _two(int v) => v.toString().padLeft(2, '0');

class Meter {
  final String meterId;
  final String building;
  final int floor;
  final String room;

  const Meter({
    required this.meterId,
    required this.building,
    required this.floor,
    required this.room,
  });

  String get roomKey => '$building|$floor|$room';
  String get floorKey => '$building|$floor';
  String get roomLabel => '$building-$room';

  Map<String, Object?> toMap() =>
      {'meter_id': meterId, 'building': building, 'floor': floor, 'room': room};

  factory Meter.fromMap(Map<String, Object?> m) => Meter(
        meterId: m['meter_id'] as String,
        building: m['building'] as String,
        floor: m['floor'] as int,
        room: m['room'] as String,
      );
}

class Reading {
  final int? id;
  final String meterId;
  final DateTime ts;
  final double kwh;

  const Reading({this.id, required this.meterId, required this.ts, required this.kwh});

  Map<String, Object?> toMap() =>
      {if (id != null) 'id': id, 'meter_id': meterId, 'ts': tsToDb(ts), 'kwh': kwh};

  factory Reading.fromMap(Map<String, Object?> m) => Reading(
        id: m['id'] as int?,
        meterId: m['meter_id'] as String,
        ts: tsFromDb(m['ts'] as String),
        kwh: (m['kwh'] as num).toDouble(),
      );
}

/// Room location: one room can have several meters.
class RoomRef {
  final String building;
  final int floor;
  final String room;
  const RoomRef(this.building, this.floor, this.room);

  String get key => '$building|$floor|$room';
  String get label => '$building-$room';
  String get floorKey => '$building|$floor';

  static RoomRef parse(String key) {
    final p = key.split('|');
    return RoomRef(p[0], int.parse(p[1]), p[2]);
  }

  @override
  bool operator ==(Object other) => other is RoomRef && other.key == key;
  @override
  int get hashCode => key.hashCode;
}

/// Day range [start, end], both ends inclusive.
class DayRange {
  final DateTime start;
  final DateTime end;
  DayRange(DateTime s, DateTime e)
      : start = dateOnly(s),
        end = dateOnly(e);

  int get days => end.difference(start).inDays + 1;
  bool contains(DateTime d) {
    final x = dateOnly(d);
    return !x.isBefore(start) && !x.isAfter(end);
  }

  Iterable<DateTime> get eachDay sync* {
    for (var i = 0; i < days; i++) {
      yield DateTime(start.year, start.month, start.day + i);
    }
  }

  String get label => days == 1 ? fmtDay(start) : '${fmtDay(start)} – ${fmtDay(end)}';
}
