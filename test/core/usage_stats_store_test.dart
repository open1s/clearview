import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clearview/core/services/usage_stats_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('round-trips a day total and defaults to zero', () async {
    final store = SharedPreferencesUsageStatsStore();
    expect(await store.loadActiveSeconds('2025-03-04'), 0);

    await store.saveActiveSeconds('2025-03-04', 1830);
    expect(await store.loadActiveSeconds('2025-03-04'), 1830);
    expect(await store.loadActiveSeconds('2025-03-05'), 0);
  });
}
