import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/usage_event.dart';

abstract interface class UsageEventStore {
  Future<void> record(UsageEventType type, Duration duration);
  Future<List<UsageEvent>> listSince(DateTime start);
  Future<void> deleteAll();
  Future<int> pruneBefore(DateTime cutoff);
  Future<void> close();
}

class SqliteUsageEventStore implements UsageEventStore {
  SqliteUsageEventStore._(this._database);

  final Database _database;

  static Future<SqliteUsageEventStore> open() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final directory = await getApplicationSupportDirectory();
    final databasePath = path.join(directory.path, 'clearview', 'usage.sqlite3');
    await Directory(path.dirname(databasePath)).create(recursive: true);
    final database = await databaseFactory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE usage_events (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              type TEXT NOT NULL,
              completed_at INTEGER NOT NULL,
              duration_seconds INTEGER NOT NULL CHECK(duration_seconds > 0)
            )
          ''');
          await db.execute(
            'CREATE INDEX usage_events_completed_at_idx ON usage_events(completed_at)',
          );
        },
      ),
    );
    return SqliteUsageEventStore._(database);
  }

  static Future<SqliteUsageEventStore> openInMemoryForTesting() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final database = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE usage_events (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              type TEXT NOT NULL,
              completed_at INTEGER NOT NULL,
              duration_seconds INTEGER NOT NULL CHECK(duration_seconds > 0)
            )
          ''');
          await db.execute(
            'CREATE INDEX usage_events_completed_at_idx ON usage_events(completed_at)',
          );
        },
      ),
    );
    return SqliteUsageEventStore._(database);
  }

  @override
  Future<void> record(UsageEventType type, Duration duration) async {
    if (duration <= Duration.zero) {
      throw ArgumentError.value(duration, 'duration', 'Must be positive.');
    }
    await _database.insert('usage_events', {
      'type': type.name,
      'completed_at': DateTime.now().millisecondsSinceEpoch,
      'duration_seconds': duration.inSeconds,
    });
  }

  @override
  Future<List<UsageEvent>> listSince(DateTime start) async {
    final rows = await _database.query(
      'usage_events',
      where: 'completed_at >= ?',
      whereArgs: [start.millisecondsSinceEpoch],
      orderBy: 'completed_at DESC',
    );
    return rows.map(UsageEvent.fromDatabaseMap).toList(growable: false);
  }

  @override
  Future<void> deleteAll() async {
    await _database.delete('usage_events');
  }

  @override
  Future<int> pruneBefore(DateTime cutoff) => _database.delete(
        'usage_events',
        where: 'completed_at < ?',
        whereArgs: [cutoff.millisecondsSinceEpoch],
      );

  @override
  Future<void> close() => _database.close();
}
