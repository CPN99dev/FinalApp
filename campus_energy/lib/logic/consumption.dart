/// Rules for computing energy use from cumulative meter readings.
///
/// 1. Sort each meter's readings by timestamp (ties broken by insert id).
/// 2. Walk through them, comparing each reading with the last valid reading before it:
///    - same timestamp       -> flag [FlagType.duplicateTimestamp], skip;
///    - lower than previous  -> flag [FlagType.decrease], skip;
///    - otherwise -> create an interval = later reading - earlier reading.
/// 3. Each interval is assigned to the day on which it starts.
library;

import '../models.dart';

enum FlagType { decrease, duplicateTimestamp }

extension FlagTypeText on FlagType {
  String get label => switch (this) {
        FlagType.decrease => 'Reading decreased',
        FlagType.duplicateTimestamp => 'Duplicate timestamp',
      };
}

class FlaggedReading {
  final Reading reading;
  final FlagType type;

  /// The previous valid reading, used to explain why this one was flagged.
  final Reading reference;
  const FlaggedReading(this.reading, this.type, this.reference);

  String get key => 'reading:${reading.id}';
}

class EnergyInterval {
  final Reading from;
  final Reading to;
  const EnergyInterval(this.from, this.to);

  double get kwh => to.kwh - from.kwh;
  DateTime get day => dateOnly(from.ts);
}

class MeterAnalysis {
  final String meterId;
  final List<Reading> sorted;
  final List<EnergyInterval> intervals;
  final List<FlaggedReading> flags;
  const MeterAnalysis(this.meterId, this.sorted, this.intervals, this.flags);

  FlaggedReading? flagFor(Reading r) {
    for (final f in flags) {
      if (identical(f.reading, r) || (r.id != null && f.reading.id == r.id)) return f;
    }
    return null;
  }
}

int compareReadings(Reading a, Reading b) {
  final c = a.ts.compareTo(b.ts);
  if (c != 0) return c;
  return (a.id ?? 1 << 30).compareTo(b.id ?? 1 << 30);
}

MeterAnalysis analyzeMeter(String meterId, Iterable<Reading> readings) {
  final sorted = readings.where((r) => r.meterId == meterId).toList()..sort(compareReadings);
  final intervals = <EnergyInterval>[];
  final flags = <FlaggedReading>[];
  Reading? last;
  for (final r in sorted) {
    if (last == null) {
      last = r;
      continue;
    }
    if (r.ts.isAtSameMomentAs(last.ts)) {
      flags.add(FlaggedReading(r, FlagType.duplicateTimestamp, last));
      continue;
    }
    if (r.kwh < last.kwh) {
      flags.add(FlaggedReading(r, FlagType.decrease, last));
      continue;
    }
    intervals.add(EnergyInterval(last, r));
    last = r;
  }
  return MeterAnalysis(meterId, sorted, intervals, flags);
}

/// Daily totals from a list of intervals.
Map<DateTime, double> dailyTotals(Iterable<EnergyInterval> intervals) {
  final out = <DateTime, double>{};
  for (final i in intervals) {
    out[i.day] = (out[i.day] ?? 0) + i.kwh;
  }
  return out;
}

double totalIn(Iterable<EnergyInterval> intervals, DayRange range) {
  var sum = 0.0;
  for (final i in intervals) {
    if (range.contains(i.day)) sum += i.kwh;
  }
  return sum;
}

/// Days in [range] whose total is greater than [threshold].
List<DateTime> daysAbove(Map<DateTime, double> daily, double threshold, DayRange range) =>
    range.eachDay.where((d) => (daily[d] ?? 0) > threshold).toList();

class PeriodComparison {
  final DayRange baselineRange;
  final DayRange currentRange;
  final double baseline;
  final double current;
  const PeriodComparison(this.baselineRange, this.currentRange, this.baseline, this.current);

  double get absoluteChange => current - baseline;

  /// null when the baseline is 0: division is impossible, so the UI must say why.
  double? get percentChange => baseline == 0 ? null : (current - baseline) / baseline * 100;

  bool get baselineIsZero => baseline == 0;
}

PeriodComparison comparePeriods(
    Iterable<EnergyInterval> intervals, DayRange baseline, DayRange current) {
  if (baseline.days != current.days) {
    throw ArgumentError('Both periods must have the same number of days '
        '(${baseline.days} and ${current.days}).');
  }
  return PeriodComparison(
      baseline, current, totalIn(intervals, baseline), totalIn(intervals, current));
}

/// Rounding used for display and in test comparisons.
double round1(double v) => (v * 10).roundToDouble() / 10;
