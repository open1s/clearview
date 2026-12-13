import 'package:shared_preferences/shared_preferences.dart';

/// Whether the first-launch flow has already been seen.
///
/// The flag lives outside [ClearViewSettings] on purpose: it is application
/// state, not a user preference, so resetting preferences must never re-open
/// the welcome flow (ux-guide §4.6).
abstract interface class OnboardingRepository {
  Future<bool> isCompleted();

  Future<void> markCompleted();
}

class SharedPreferencesOnboardingRepository implements OnboardingRepository {
  static const _key = 'clearview.onboarding.completed.v1';

  @override
  Future<bool> isCompleted() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_key) ?? false;
  }

  @override
  Future<void> markCompleted() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(_key, true);
    if (!saved) throw StateError('Unable to persist the onboarding state.');
  }
}

class MemoryOnboardingRepository implements OnboardingRepository {
  MemoryOnboardingRepository([this.completed = false]);

  bool completed;

  @override
  Future<bool> isCompleted() async => completed;

  @override
  Future<void> markCompleted() async => completed = true;
}
