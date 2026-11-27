/// Sample data: 2 buildings, 12 rooms, one meter per room,
/// cumulative readings at 00:00, 08:00 and 16:00 from 01/11/2026 to 00:00 on 15/11/2026.
///
/// The data comes from a pseudo-random generator with a fixed seed, so it is the same every time.
/// Two faulty readings are planted to exercise the review feature:
///  - M-A1-102 at 06/11/2026 08:00 is entered 100 kWh too low (a decrease);
///  - M-A2-101 at 09/11/2026 16:00 has an extra record with the same timestamp.
library;

import 'dart:math';

import '../models.dart';

final seedStart = DateTime(2026, 11, 1);
const seedDays = 14;

class _RoomProfile {
  final String building;
  final int floor;
  final String room;
  final double weekdayKwh;
  const _RoomProfile(this.building, this.floor, this.room, this.weekdayKwh);
}

const _profiles = [
  _RoomProfile('A1', 1, '101', 18),
  _RoomProfile('A1', 1, '102', 16),
  _RoomProfile('A1', 2, '201', 34),
  _RoomProfile('A1', 2, '202', 12),
  _RoomProfile('A1', 3, '301', 22),
  _RoomProfile('A1', 3, '302', 15),
  _RoomProfile('A2', 1, '101', 28),
  _RoomProfile('A2', 1, '102', 20),
  _RoomProfile('A2', 2, '201', 14),
  _RoomProfile('A2', 2, '202', 13),
  _RoomProfile('A2', 3, '301', 17),
  _RoomProfile('A2', 3, '302', 9),
];

/// Share of daily use in the three slots 00-08, 08-16 and 16-24.
const _slotShare = [0.12, 0.58, 0.30];

List<Meter> seedMeters() => [
      for (final p in _profiles)
        Meter(meterId: 'M-${p.building}-${p.room}', building: p.building, floor: p.floor, room: p.room),
    ];

List<Reading> seedReadings() {
  final rnd = Random(19);
  final out = <Reading>[];
  for (final p in _profiles) {
    final meterId = 'M-${p.building}-${p.room}';
    // Work in integer units of 0.1 kWh to avoid floating-point error.
    var tenths = (1000 + rnd.nextInt(5000)) * 10;
    for (var d = 0; d <= seedDays; d++) {
      final day = DateTime(seedStart.year, seedStart.month, seedStart.day + d);
      for (var s = 0; s < 3; s++) {
        final ts = DateTime(day.year, day.month, day.day, s * 8);
        if (d == seedDays && s > 0) break; // last reading: 00:00 on 15/11
        var value = tenths / 10;
        if (meterId == 'M-A1-102' && d == 5 && s == 1) value -= 100; // entry error
        out.add(Reading(meterId: meterId, ts: ts, kwh: value));
        if (meterId == 'M-A2-101' && d == 8 && s == 2) {
          out.add(Reading(meterId: meterId, ts: ts, kwh: value + 5)); // duplicate record
        }
        if (d == seedDays) break;
        tenths += (_dailyKwh(p, day) * _slotShare[s] * (0.9 + rnd.nextDouble() * 0.2) * 10).round();
      }
    }
  }
  return out;
}

double _dailyKwh(_RoomProfile p, DateTime day) {
  final weekend = day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
  var kwh = p.weekdayKwh * (weekend ? 0.35 : 1.0);
  // The new storeroom A2-302 is unused in the first week.
  if (p.building == 'A2' && p.room == '302' && day.day <= 7) kwh = 0;
  // Computer lab A1-201 hosts a mock exam on 10/11, so its use spikes.
  if (p.building == 'A1' && p.room == '201' && day.day == 10) kwh *= 1.6;
  return kwh;
}
