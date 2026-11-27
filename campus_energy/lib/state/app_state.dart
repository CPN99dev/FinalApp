import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/database.dart';
import '../logic/consumption.dart';
import '../models.dart';

enum GroupBy { room, floor }

/// Data scope used by the comparison and detail screens.
/// Encoded as a string: ALL | B:A1 | F:A1|2 | R:A1|2|201
class Scope {
  final String code;
  const Scope(this.code);
  static const all = Scope('ALL');

  bool matches(Meter m) {
    if (code == 'ALL') return true;
    final kind = code.substring(0, 1);
    final v = code.substring(2);
    return switch (kind) {
      'B' => m.building == v,
      'F' => m.floorKey == v,
      'R' => m.roomKey == v,
      _ => false,
    };
  }

  String get label {
    if (code == 'ALL') return 'Whole campus';
    final v = code.substring(2).split('|');
    return switch (code[0]) {
      'B' => 'Building ${v[0]}',
      'F' => 'Building ${v[0]} · Floor ${v[1]}',
      'R' => 'Room ${v[0]}-${v[2]}',
      _ => code,
    };
  }
}

class AppState extends ChangeNotifier {
  final EnergyDatabase db;
  final SharedPreferences prefs;
  AppState(this.db, this.prefs);

  List<Meter> meters = [];
  List<Reading> readings = [];
  Map<String, MeterAnalysis> analyses = {};
  Map<String, double> thresholds = {};
  Map<String, String> notes = {};

  // ---------- persisted UI state ----------
  int tab = 0;
  String building = 'ALL';
  GroupBy groupBy = GroupBy.room;
  late DayRange period;
  String? openRoomKey;
  String? openFloorKey;

  String compareScope = 'ALL';
  int compareDays = 7;
  late DateTime baseStart;
  late DateTime currentStart;

  late DateTime modelDayA;
  late DateTime modelDayB;
  int modelMode = 0; // 0 = day A, 1 = day B, 2 = difference
  double modelYaw = 0.6;

  Future<void> load() async {
    await reloadData();
    final range = dataRange;
    DateTime? day(String k) {
      final s = prefs.getString(k);
      if (s == null) return null;
      final d = DateTime.tryParse(s);
      return d == null ? null : _clamp(d);
    }

    tab = prefs.getInt('ui.tab') ?? 0;
    building = prefs.getString('ui.building') ?? 'ALL';
    groupBy = GroupBy.values[prefs.getInt('ui.groupBy') ?? 0];
    final ps = day('ui.periodStart');
    final pe = day('ui.periodEnd');
    period = (ps != null && pe != null && !pe.isBefore(ps))
        ? DayRange(ps, pe)
        : DayRange(range.end.subtract(const Duration(days: 6)), range.end);
    openRoomKey = prefs.getString('ui.openRoom');
    openFloorKey = prefs.getString('ui.openFloor');

    compareScope = prefs.getString('cmp.scope') ?? 'ALL';
    compareDays = prefs.getInt('cmp.days') ?? 7;
    baseStart = day('cmp.baseStart') ?? range.start;
    currentStart = day('cmp.currentStart') ?? range.start.add(Duration(days: compareDays));

    modelDayA = day('m3d.dayA') ?? range.start.add(const Duration(days: 2));
    modelDayB = day('m3d.dayB') ?? range.start.add(const Duration(days: 9));
    modelMode = prefs.getInt('m3d.mode') ?? 0;
    modelYaw = prefs.getDouble('m3d.yaw') ?? 0.6;
  }

  Future<void> reloadData() async {
    meters = await db.meters();
    readings = await db.readings();
    thresholds = await db.thresholds();
    notes = await db.notes();
    analyses = {for (final m in meters) m.meterId: analyzeMeter(m.meterId, readings)};
    notifyListeners();
  }

  DateTime _clamp(DateTime d) {
    final r = dataRange;
    final x = dateOnly(d);
    if (x.isBefore(r.start)) return r.start;
    if (x.isAfter(r.end)) return r.end;
    return x;
  }

  /// Days that can have consumption: from the day of the first reading up to the day before the last one.
  DayRange get dataRange {
    if (readings.isEmpty) {
      final t = dateOnly(DateTime.now());
      return DayRange(t, t);
    }
    var lo = readings.first.ts, hi = readings.first.ts;
    for (final r in readings) {
      if (r.ts.isBefore(lo)) lo = r.ts;
      if (r.ts.isAfter(hi)) hi = r.ts;
    }
    var end = dateOnly(hi);
    if (hi == end && end.isAfter(dateOnly(lo))) end = end.subtract(const Duration(days: 1));
    return DayRange(lo, end);
  }

  // ---------- derived queries ----------
  List<String> get buildings => {for (final m in meters) m.building}.toList()..sort();

  List<RoomRef> get rooms {
    final seen = <String, RoomRef>{};
    for (final m in meters) {
      seen[m.roomKey] = RoomRef(m.building, m.floor, m.room);
    }
    return seen.values.toList();
  }

  List<Meter> metersWhere(bool Function(Meter) test) => meters.where(test).toList();

  Iterable<EnergyInterval> intervalsWhere(bool Function(Meter) test) sync* {
    for (final m in meters) {
      if (test(m)) yield* analyses[m.meterId]?.intervals ?? const [];
    }
  }

  Iterable<EnergyInterval> intervalsForScope(String scope) => intervalsWhere(Scope(scope).matches);
  Iterable<EnergyInterval> intervalsForRoom(String roomKey) => intervalsWhere((m) => m.roomKey == roomKey);

  Map<DateTime, double> dailyForRoom(String roomKey) => dailyTotals(intervalsForRoom(roomKey));

  List<FlaggedReading> get allFlags => [for (final a in analyses.values) ...a.flags]
    ..sort((a, b) => compareReadings(a.reading, b.reading));

  List<FlaggedReading> flagsWhere(bool Function(Meter) test, {DayRange? range}) => [
        for (final m in meters)
          if (test(m))
            for (final f in analyses[m.meterId]?.flags ?? const <FlaggedReading>[])
              if (range == null || range.contains(f.reading.ts)) f,
      ];

  Meter? meterById(String id) {
    for (final m in meters) {
      if (m.meterId == id) return m;
    }
    return null;
  }

  /// (day, total) pairs over the threshold for one room across all data.
  List<DateTime> aboveDays(String roomKey, {DayRange? range}) {
    final t = thresholds[roomKey];
    if (t == null) return const [];
    return daysAbove(dailyForRoom(roomKey), t, range ?? dataRange);
  }

  static String dayNoteKey(String roomKey, DateTime day) => '$roomKey@${dayKey(day)}';
  String? dayNote(String roomKey, DateTime day) => notes['day:${dayNoteKey(roomKey, day)}'];
  String? readingNote(int id) => notes['reading:$id'];

  // ---------- data changes ----------
  Future<void> addMeter(Meter m) async {
    await db.insertMeter(m);
    await reloadData();
  }

  Future<void> addReading(Reading r) async {
    await db.insertReading(r);
    await reloadData();
  }

  Future<void> deleteReading(int id) async {
    await db.deleteReading(id);
    await db.setNote('reading', '$id', null);
    await reloadData();
  }

  Future<void> setThreshold(String roomKey, double? kwh) async {
    await db.setThreshold(roomKey, kwh);
    thresholds = await db.thresholds();
    notifyListeners();
  }

  Future<void> setDayNote(String roomKey, DateTime day, String? note) async {
    await db.setNote('day', dayNoteKey(roomKey, day), note);
    notes = await db.notes();
    notifyListeners();
  }

  Future<void> setReadingNote(int id, String? note) async {
    await db.setNote('reading', '$id', note);
    notes = await db.notes();
    notifyListeners();
  }

  // ---------- UI state changes (saved to SharedPreferences immediately) ----------
  void setTab(int i) {
    tab = i;
    prefs.setInt('ui.tab', i);
    notifyListeners();
  }

  void setBuilding(String b) {
    building = b;
    prefs.setString('ui.building', b);
    notifyListeners();
  }

  void setGroupBy(GroupBy g) {
    groupBy = g;
    prefs.setInt('ui.groupBy', g.index);
    notifyListeners();
  }

  void setPeriod(DayRange r) {
    period = r;
    prefs.setString('ui.periodStart', dayKey(r.start));
    prefs.setString('ui.periodEnd', dayKey(r.end));
    notifyListeners();
  }

  void setOpenRoom(String? key) {
    openRoomKey = key;
    key == null ? prefs.remove('ui.openRoom') : prefs.setString('ui.openRoom', key);
  }

  void setOpenFloor(String? key) {
    openFloorKey = key;
    key == null ? prefs.remove('ui.openFloor') : prefs.setString('ui.openFloor', key);
  }

  void setCompare({String? scope, int? days, DateTime? base, DateTime? current}) {
    if (scope != null) compareScope = scope;
    if (days != null) compareDays = days;
    if (base != null) baseStart = dateOnly(base);
    if (current != null) currentStart = dateOnly(current);
    prefs.setString('cmp.scope', compareScope);
    prefs.setInt('cmp.days', compareDays);
    prefs.setString('cmp.baseStart', dayKey(baseStart));
    prefs.setString('cmp.currentStart', dayKey(currentStart));
    notifyListeners();
  }

  void setModel({DateTime? dayA, DateTime? dayB, int? mode, double? yaw}) {
    if (dayA != null) modelDayA = dateOnly(dayA);
    if (dayB != null) modelDayB = dateOnly(dayB);
    if (mode != null) modelMode = mode;
    if (yaw != null) modelYaw = yaw;
    prefs.setString('m3d.dayA', dayKey(modelDayA));
    prefs.setString('m3d.dayB', dayKey(modelDayB));
    prefs.setInt('m3d.mode', modelMode);
    prefs.setDouble('m3d.yaw', modelYaw);
    notifyListeners();
  }
}
