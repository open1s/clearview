import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/services/usage_event_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('records, queries and deletes usage events', () async {
    final store = await SqliteUsageEventStore.openInMemoryForTesting();
    final since = DateTime.now().subtract(const Duration(minutes: 1));

    await store.record(UsageEventType.breakCompleted, const Duration(seconds: 20));
    await store.record(UsageEventType.blinkTrainingCompleted, const Duration(seconds: 120));

    final events = await store.listSince(since);
    expect(events, hasLength(2));
    expect(events.map((event) => event.type), contains(UsageEventType.breakCompleted));
    expect(events.map((event) => event.type), contains(UsageEventType.blinkTrainingCompleted));

    await store.deleteAll();
    expect(await store.listSince(DateTime(2000)), isEmpty);
    await store.close();
  });

  test('rejects zero-length completion events', () async {
    final store = await SqliteUsageEventStore.openInMemoryForTesting();
    expect(
      () => store.record(UsageEventType.breakCompleted, Duration.zero),
      throwsArgumentError,
    );
    await store.close();
  });

  test('guidance signal events may carry zero duration', () async {
    final store = await SqliteUsageEventStore.openInMemoryForTesting();
    for (final type in [
      UsageEventType.offered,
      UsageEventType.accepted,
      UsageEventType.deferred,
      UsageEventType.skipped,
      UsageEventType.interrupted,
    ]) {
      await store.record(type, Duration.zero);
    }
    final events = await store.listSince(DateTime(2000));
    expect(events, hasLength(5));
    expect(events.every((event) => event.durationSeconds == 0), isTrue);
    await store.close();
  });

  test('v1→v2 migration preserves existing rows and accepts new events', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = await Directory.systemTemp.createTemp('clearview-migration');
    addTearDown(() => tempDir.delete(recursive: true));
    final databasePath = '${tempDir.path}/usage.sqlite3';

    // Build a v1 database by hand: the old schema with its positive-duration
    // CHECK and two recorded completions.
    final v1 = await databaseFactory.openDatabase(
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
    final oldTimestamp = DateTime(2025, 1, 1).millisecondsSinceEpoch;
    await v1.insert('usage_events', {
      'type': 'breakCompleted',
      'completed_at': oldTimestamp,
      'duration_seconds': 45,
    });
    await v1.insert('usage_events', {
      'type': 'blinkTrainingCompleted',
      'completed_at': oldTimestamp + 1000,
      'duration_seconds': 120,
    });
    await v1.close();

    // Opening through the store runs the v1→v2 migration.
    final store = await SqliteUsageEventStore.openAtPath(databasePath);
    final migrated = await store.listSince(DateTime(2000));
    expect(migrated, hasLength(2));
    expect(migrated.map((event) => event.type),
        unorderedEquals([UsageEventType.breakCompleted, UsageEventType.blinkTrainingCompleted]));
    expect(migrated.map((event) => event.durationSeconds), unorderedEquals([45, 120]));

    // The migrated schema accepts the new taxonomy, including zero-duration
    // signals, and old completions stay positive-validated.
    await store.record(UsageEventType.offered, Duration.zero);
    await store.record(UsageEventType.breakCompleted, const Duration(seconds: 30));
    expect(
      () => store.record(UsageEventType.breakCompleted, Duration.zero),
      throwsArgumentError,
    );
    final all = await store.listSince(DateTime(2000));
    expect(all, hasLength(4));
    await store.close();
  });

  test('aggregates reconcile: deferred signals never count as completions', () async {
    final store = await SqliteUsageEventStore.openInMemoryForTesting();
    await store.record(UsageEventType.offered, Duration.zero);
    await store.record(UsageEventType.accepted, Duration.zero);
    await store.record(UsageEventType.deferred, Duration.zero);
    await store.record(UsageEventType.skipped, const Duration(seconds: 7));
    await store.record(UsageEventType.interrupted, const Duration(seconds: 5));
    await store.record(UsageEventType.breakCompleted, const Duration(seconds: 60));
    await store.record(UsageEventType.blinkTrainingCompleted, const Duration(seconds: 120));

    final events = await store.listSince(DateTime(2000));
    final completions =
        events.where((event) => event.type.isRoutineCompletion).toList();
    expect(completions, hasLength(2));
    expect(
      completions.every((event) => event.durationSeconds > 0),
      isTrue,
      reason: 'completions must carry real routine time',
    );
    // The statistics aggregate counts only these two types; offered, deferred
    // and dismissed reminders can never inflate the completed counts.
    final breaks = events.where((e) => e.type == UsageEventType.breakCompleted).length;
    final trainings =
        events.where((e) => e.type == UsageEventType.blinkTrainingCompleted).length;
    expect(breaks + trainings, completions.length);
    await store.close();
  });

  test('rows with unknown type names are skipped, not fatal', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = await Directory.systemTemp.createTemp('clearview-unknown');
    addTearDown(() => tempDir.delete(recursive: true));
    final databasePath = '${tempDir.path}/usage.sqlite3';

    final store = await SqliteUsageEventStore.openAtPath(databasePath);
    await store.record(UsageEventType.breakCompleted, const Duration(seconds: 30));
    await store.close();

    final raw = await databaseFactory.openDatabase(databasePath);
    await raw.insert('usage_events', {
      'type': 'somethingFromTheFuture',
      'completed_at': DateTime.now().millisecondsSinceEpoch,
      'duration_seconds': 1,
    });
    await raw.close();

    final reopened = await SqliteUsageEventStore.openAtPath(databasePath);
    final events = await reopened.listSince(DateTime(2000));
    expect(events, hasLength(1));
    expect(events.single.type, UsageEventType.breakCompleted);
    await reopened.close();
  });

  test('unknown type names fail fast at the model boundary', () {
    expect(UsageEventType.tryParse('breakCompleted'), UsageEventType.breakCompleted);
    expect(UsageEventType.tryParse('noSuchType'), isNull);
  });
}
