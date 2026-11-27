// Prints the example numbers used in the report, computed with the app's own code.
// Run: dart run tool/report_numbers.dart
import 'package:campus_energy/data/seed.dart';
import 'package:campus_energy/logic/consumption.dart';
import 'package:campus_energy/models.dart';

void main() {
  final readings = seedReadings();
  final meters = seedMeters();
  final an = {for (final m in meters) m.meterId: analyzeMeter(m.meterId, readings)};

  void dumpMeter(String id, DateTime from, DateTime to) {
    print('--- $id ${fmtDay(from)}..${fmtDay(to)}');
    for (final r in an[id]!.sorted) {
      if (r.ts.isBefore(from) || r.ts.isAfter(to)) continue;
      final f = an[id]!.flagFor(r);
      print('  ${fmtTs(r.ts)}  ${r.kwh.toStringAsFixed(1)}${f == null ? '' : '  <-- ${f.type.label}'}');
    }
  }

  dumpMeter('M-A1-201', DateTime(2026, 11, 9), DateTime(2026, 11, 12));
  final d201 = dailyTotals(an['M-A1-201']!.intervals);
  final week2 = DayRange(DateTime(2026, 11, 8), DateTime(2026, 11, 14));
  for (final d in week2.eachDay) {
    print('  A1-201 ${fmtDay(d)}: ${d201[d]!.toStringAsFixed(1)}');
  }
  print('  A1-201 week2 total ${totalIn(an['M-A1-201']!.intervals, week2).toStringAsFixed(1)}');

  dumpMeter('M-A1-102', DateTime(2026, 11, 5, 16), DateTime(2026, 11, 7));
  final d102 = dailyTotals(an['M-A1-102']!.intervals);
  print('  A1-102 06/11: ${d102[DateTime(2026, 11, 6)]!.toStringAsFixed(1)}');
  dumpMeter('M-A2-101', DateTime(2026, 11, 9, 8), DateTime(2026, 11, 10));

  final week1 = DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 7));
  final all = [for (final a in an.values) ...a.intervals];
  final c = comparePeriods(all, week1, week2);
  print('ALL w1 ${c.baseline.toStringAsFixed(1)} w2 ${c.current.toStringAsFixed(1)} '
      'abs ${c.absoluteChange.toStringAsFixed(1)} pct ${c.percentChange?.toStringAsFixed(1)}');
  final a1 = [for (final m in meters.where((m) => m.building == 'A1')) ...an[m.meterId]!.intervals];
  final c1 = comparePeriods(a1, week1, week2);
  print('A1 w1 ${c1.baseline.toStringAsFixed(1)} w2 ${c1.current.toStringAsFixed(1)} '
      'abs ${c1.absoluteChange.toStringAsFixed(1)} pct ${c1.percentChange?.toStringAsFixed(1)}');
  final c302 = comparePeriods(an['M-A2-302']!.intervals, week1, week2);
  print('A2-302 w1 ${c302.baseline} w2 ${c302.current.toStringAsFixed(1)} pct ${c302.percentChange}');
  for (final m in meters) {
    print('${m.roomLabel} week2 ${totalIn(an[m.meterId]!.intervals, week2).toStringAsFixed(1)}');
  }
}
