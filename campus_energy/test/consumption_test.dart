import 'package:campus_energy/data/seed.dart';
import 'package:campus_energy/logic/consumption.dart';
import 'package:campus_energy/models.dart';
import 'package:flutter_test/flutter_test.dart';

Reading r(int id, String ts, double kwh, {String meter = 'M1'}) =>
    Reading(id: id, meterId: meter, ts: DateTime.parse(ts), kwh: kwh);

void main() {
  group('analyzeMeter', () {
    test('sorts by timestamp, then subtracts consecutive readings', () {
      final a = analyzeMeter('M1', [
        r(3, '2026-11-02T00:00', 130),
        r(1, '2026-11-01T00:00', 100),
        r(2, '2026-11-01T08:00', 104.5),
      ]);
      expect(a.sorted.map((e) => e.id), [1, 2, 3]);
      expect(a.intervals.map((i) => round1(i.kwh)), [4.5, 25.5]);
      expect(a.flags, isEmpty);
    });

    test('a decrease is flagged and skipped; the next interval starts from the last valid reading', () {
      final a = analyzeMeter('M1', [
        r(1, '2026-11-01T00:00', 100),
        r(2, '2026-11-01T08:00', 90),
        r(3, '2026-11-01T16:00', 112),
      ]);
      expect(a.flags.single.type, FlagType.decrease);
      expect(a.flags.single.reading.id, 2);
      expect(a.flags.single.reference.id, 1);
      expect(a.intervals.single.kwh, 12);
    });

    test('duplicate timestamp: the record entered later is flagged', () {
      final a = analyzeMeter('M1', [
        r(1, '2026-11-01T00:00', 100),
        r(2, '2026-11-01T08:00', 105),
        r(3, '2026-11-01T08:00', 110),
        r(4, '2026-11-01T16:00', 115),
      ]);
      expect(a.flags.single.type, FlagType.duplicateTimestamp);
      expect(a.flags.single.reading.id, 3);
      expect(a.intervals.map((i) => i.kwh), [5, 10]);
    });

    test('an interval crossing midnight belongs to its start day', () {
      final a = analyzeMeter('M1', [r(1, '2026-11-01T16:00', 10), r(2, '2026-11-02T00:00', 13)]);
      expect(a.intervals.single.day, DateTime(2026, 11, 1));
    });
  });

  group('aggregation', () {
    final a = analyzeMeter('M1', [
      r(1, '2026-11-01T00:00', 0),
      r(2, '2026-11-02T00:00', 10),
      r(3, '2026-11-03T00:00', 25),
      r(4, '2026-11-04T00:00', 25),
    ]);

    test('daily and period totals', () {
      final d = dailyTotals(a.intervals);
      expect(d[DateTime(2026, 11, 1)], 10);
      expect(d[DateTime(2026, 11, 2)], 15);
      expect(totalIn(a.intervals, DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 2))), 25);
    });

    test('over-threshold uses strict greater-than (equal is not over)', () {
      final d = dailyTotals(a.intervals);
      final range = DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 3));
      expect(daysAbove(d, 10, range), [DateTime(2026, 11, 2)]);
    });

    test('period comparison and the zero-baseline case', () {
      final c = comparePeriods(a.intervals, DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 1)),
          DayRange(DateTime(2026, 11, 2), DateTime(2026, 11, 2)));
      expect(c.absoluteChange, 5);
      expect(c.percentChange, 50);

      final z = comparePeriods(a.intervals, DayRange(DateTime(2026, 11, 3), DateTime(2026, 11, 3)),
          DayRange(DateTime(2026, 11, 2), DateTime(2026, 11, 2)));
      expect(z.baselineIsZero, isTrue);
      expect(z.percentChange, isNull);
      expect(z.absoluteChange, 15);
    });

    test('periods of different length throw', () {
      expect(
        () => comparePeriods(a.intervals, DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 2)),
            DayRange(DateTime(2026, 11, 3), DateTime(2026, 11, 3))),
        throwsArgumentError,
      );
    });
  });

  group('seed data', () {
    final readings = seedReadings();
    final meters = seedMeters();

    test('12 meters, 43 readings each, plus 1 duplicate record', () {
      expect(meters.length, 12);
      expect(readings.length, 12 * 43 + 1);
    });

    test('exactly the 2 planted readings are flagged', () {
      final flags = [for (final m in meters) ...analyzeMeter(m.meterId, readings).flags];
      expect(flags.length, 2);
      final dec = flags.firstWhere((f) => f.type == FlagType.decrease);
      expect(dec.reading.meterId, 'M-A1-102');
      expect(dec.reading.ts, DateTime(2026, 11, 6, 8));
      final dup = flags.firstWhere((f) => f.type == FlagType.duplicateTimestamp);
      expect(dup.reading.meterId, 'M-A2-101');
      expect(dup.reading.ts, DateTime(2026, 11, 9, 16));
    });

    test('a day total = next day 00:00 reading - that day 00:00 reading', () {
      final list = readings.where((e) => e.meterId == 'M-A1-201').toList();
      double at(DateTime t) => list.firstWhere((e) => e.ts == t).kwh;
      final a = analyzeMeter('M-A1-201', readings);
      final d = dailyTotals(a.intervals);
      final day = DateTime(2026, 11, 10);
      expect(round1(d[day]!), round1(at(DateTime(2026, 11, 11)) - at(day)));
    });

    test('storeroom A2-302 uses nothing in the first week', () {
      final a = analyzeMeter('M-A2-302', readings);
      final first = totalIn(a.intervals, DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 7)));
      final second = totalIn(a.intervals, DayRange(DateTime(2026, 11, 8), DateTime(2026, 11, 14)));
      expect(first, 0);
      expect(second, greaterThan(0));
    });
  });
}
