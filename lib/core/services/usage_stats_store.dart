import 'package:shared_preferences/shared_preferences.dart';

/// Persists per-day active computer-use totals so the day's figure survives
/// a restart. Keys are local day keys (`yyyy-MM-dd`); values are seconds.
abstract interface class UsageStatsStore {
  Future<int> loadActiveSeconds(String dayKey);
  Future<void> saveActiveSeconds(String dayKey, int seconds);
}

class SharedPreferencesUsageStatsStore implements UsageStatsStore {
  static const _prefix = 'clearview.usage.active.';

  @override
  Future<int> loadActiveSeconds(String dayKey) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('$_prefix$dayKey') ?? 0;
  }

  @override
  Future<void> saveActiveSeconds(String dayKey, int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_prefix$dayKey', seconds);
  }
}
