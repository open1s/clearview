import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/services/usage_event_store.dart';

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

  test('rejects zero-length events', () async {
    final store = await SqliteUsageEventStore.openInMemoryForTesting();
    expect(
      () => store.record(UsageEventType.breakCompleted, Duration.zero),
      throwsArgumentError,
    );
    await store.close();
  });
}
