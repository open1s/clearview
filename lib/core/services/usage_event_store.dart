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

  /// v2 widens the taxonomy (offered/accepted/deferred/skipped/interrupted)
  /// and allows zero-duration signal events; completions stay positive.
  static const int _schemaVersion = 2;

  static Future<SqliteUsageEventStore> open() async {
    final directory = await getApplicationSupportDirectory();
    final databasePath = path.join(directory.path, 'clearview', 'usage.sqlite3');
    await Directory(path.dirname(databasePath)).create(recursive: true);
    return openAtPath(databasePath);
  }

  /// Public so tests can run the v1→v2 migration against a real file.
  static Future<SqliteUsageEventStore> openAtPath(String databasePath) async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final database = await databaseFactory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: _schemaVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return SqliteUsageEventStore._(database);
  }

  static Future<SqliteUsageEventStore> openInMemoryForTesting() =>
      openAtPath(inMemoryDatabasePath);

  static void _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE usage_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        completed_at INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL CHECK(duration_seconds >= 0)
      )
    ''');
    await db.execute(
      'CREATE INDEX usage_events_completed_at_idx ON usage_events(completed_at)',
    );
  }

  /// SQLite cannot alter a CHECK constraint, so v1→v2 rebuilds the table and
  /// copies every existing row across (FR-06: preserve user history).
  static Future<void> _onUpgrade(Database db, int from, int to) async {
    if (from >= 2) return;
    await db.execute('''
      CREATE TABLE usage_events_v2 (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        completed_at INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL CHECK(duration_seconds >= 0)
      )
    ''');
    await db.execute('''
      INSERT INTO usage_events_v2 (id, type, completed_at, duration_seconds)
      SELECT id, type, completed_at, duration_seconds FROM usage_events
    ''');
    await db.execute('DROP TABLE usage_events');
    await db.execute('ALTER TABLE usage_events_v2 RENAME TO usage_events');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS usage_events_completed_at_idx ON usage_events(completed_at)',
    );
  }

  @override
  Future<void> record(UsageEventType type, Duration duration) async {
    // Completion events must reconcile with a real routine; guidance signal
    // events (offered/deferred/...) may legitimately carry zero elapsed time.
    if (type.isRoutineCompletion && duration <= Duration.zero) {
      throw ArgumentError.value(duration, 'duration',
          'Must be positive for completion events.');
    }
    if (duration < Duration.zero) {
      throw ArgumentError.value(duration, 'duration', 'Must not be negative.');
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
    // Skip rows with unknown type names instead of crashing on older or
    // malformed data; the remaining history stays usable.
    final events = <UsageEvent>[];
    for (final row in rows) {
      final type = UsageEventType.tryParse(row['type'] as String? ?? '');
      if (type == null) continue;
      events.add(UsageEvent(
        id: row['id'] as int,
        type: type,
        completedAt:
            DateTime.fromMillisecondsSinceEpoch(row['completed_at'] as int),
        durationSeconds: row['duration_seconds'] as int,
      ));
    }
    return events;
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
