import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models.dart';
import 'seed.dart';

/// SQLite access layer. All data lives in campus_energy.db on the device.
class EnergyDatabase {
  final Database db;
  EnergyDatabase._(this.db);

  static const _version = 1;

  static Future<EnergyDatabase> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'campus_energy.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await createSchema(db);
          await insertSeed(db);
        },
      ),
    );
    return EnergyDatabase._(db);
  }

  static Future<void> createSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE meters(
        meter_id TEXT PRIMARY KEY,
        building TEXT NOT NULL,
        floor    INTEGER NOT NULL,
        room     TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE readings(
        id       INTEGER PRIMARY KEY AUTOINCREMENT,
        meter_id TEXT NOT NULL REFERENCES meters(meter_id) ON DELETE CASCADE,
        ts       TEXT NOT NULL,
        kwh      REAL NOT NULL CHECK (kwh >= 0)
      )''');
    await db.execute('CREATE INDEX idx_readings_meter_ts ON readings(meter_id, ts)');
    await db.execute('''
      CREATE TABLE thresholds(
        room_key  TEXT PRIMARY KEY,
        daily_kwh REAL NOT NULL CHECK (daily_kwh > 0)
      )''');
    await db.execute('''
      CREATE TABLE notes(
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        target_type TEXT NOT NULL,
        target_key  TEXT NOT NULL,
        note        TEXT NOT NULL,
        updated_at  TEXT NOT NULL,
        UNIQUE(target_type, target_key)
      )''');
  }

  static Future<void> insertSeed(DatabaseExecutor db) async {
    final batch = db.batch();
    for (final m in seedMeters()) {
      batch.insert('meters', m.toMap());
    }
    for (final r in seedReadings()) {
      batch.insert('readings', r.toMap());
    }
    await batch.commit(noResult: true);
  }

  // ---------- Meters ----------
  Future<List<Meter>> meters() async =>
      (await db.query('meters', orderBy: 'building, floor, room, meter_id')).map(Meter.fromMap).toList();

  Future<void> insertMeter(Meter m) =>
      db.insert('meters', m.toMap(), conflictAlgorithm: ConflictAlgorithm.abort);

  // ---------- Readings ----------
  Future<List<Reading>> readings() async =>
      (await db.query('readings', orderBy: 'meter_id, ts, id')).map(Reading.fromMap).toList();

  Future<int> insertReading(Reading r) => db.insert('readings', r.toMap());

  Future<void> deleteReading(int id) => db.delete('readings', where: 'id = ?', whereArgs: [id]);

  // ---------- Thresholds ----------
  Future<Map<String, double>> thresholds() async => {
        for (final row in await db.query('thresholds'))
          row['room_key'] as String: (row['daily_kwh'] as num).toDouble(),
      };

  Future<void> setThreshold(String roomKey, double? kwh) async {
    if (kwh == null) {
      await db.delete('thresholds', where: 'room_key = ?', whereArgs: [roomKey]);
    } else {
      await db.insert('thresholds', {'room_key': roomKey, 'daily_kwh': kwh},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ---------- Review notes ----------
  /// target_type = 'day'  -> target_key = 'roomKey@yyyy-MM-dd'
  /// target_type = 'reading' -> target_key = id of the flagged reading
  Future<Map<String, String>> notes() async => {
        for (final row in await db.query('notes'))
          '${row['target_type']}:${row['target_key']}': row['note'] as String,
      };

  Future<void> setNote(String type, String key, String? note) async {
    if (note == null || note.trim().isEmpty) {
      await db.delete('notes', where: 'target_type = ? AND target_key = ?', whereArgs: [type, key]);
    } else {
      await db.insert(
        'notes',
        {
          'target_type': type,
          'target_key': key,
          'note': note.trim(),
          'updated_at': tsToDb(DateTime.now()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }
}
