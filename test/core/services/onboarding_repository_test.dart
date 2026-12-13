import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:clearview/core/services/onboarding_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults to not completed on a fresh install', () async {
    final repository = SharedPreferencesOnboardingRepository();
    expect(await repository.isCompleted(), isFalse);
  });

  test('markCompleted persists across instances', () async {
    final repository = SharedPreferencesOnboardingRepository();
    await repository.markCompleted();

    expect(await repository.isCompleted(), isTrue);
    expect(await SharedPreferencesOnboardingRepository().isCompleted(), isTrue);
  });

  test('memory repository starts from its seed and updates in place', () async {
    final repository = MemoryOnboardingRepository();
    expect(await repository.isCompleted(), isFalse);

    await repository.markCompleted();
    expect(await repository.isCompleted(), isTrue);
  });
}
