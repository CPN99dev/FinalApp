import 'dart:io';

import 'package:campus_energy/data/database.dart';
import 'package:campus_energy/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;
  late String path;

  setUp(() async {
    path = '${Directory.systemTemp.createTempSync('energy').path}/test.db';
  });

  test('first open loads the seed data', () async {
    final db = await EnergyDatabase.open(factory: factory, path: path);
    expect((await db.meters()).length, 12);
    expect((await db.readings()).length, 12 * 43 + 1);
    await db.db.close();
  });

  test('thresholds, notes and new readings survive close and reopen', () async {
    var db = await EnergyDatabase.open(factory: factory, path: path);
    await db.setThreshold('A1|2|201', 40);
    await db.setNote('day', 'A1|2|201@2026-11-10', 'Mock exam in the computer lab');
    await db.insertReading(Reading(meterId: 'M-A1-101', ts: DateTime(2026, 11, 15, 8), kwh: 99999));
    await db.db.close();

    db = await EnergyDatabase.open(factory: factory, path: path);
    expect((await db.thresholds())['A1|2|201'], 40);
    expect((await db.notes())['day:A1|2|201@2026-11-10'], 'Mock exam in the computer lab');
    expect((await db.readings()).length, 12 * 43 + 2);
    await db.db.close();
  });

  test('the database rejects negative readings', () async {
    final db = await EnergyDatabase.open(factory: factory, path: path);
    expect(
      () => db.insertReading(Reading(meterId: 'M-A1-101', ts: DateTime(2026, 11, 16), kwh: -1)),
      throwsA(isA<DatabaseException>()),
    );
    await db.db.close();
  });
}
