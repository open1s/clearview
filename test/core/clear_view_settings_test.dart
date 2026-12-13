import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/models/clear_view_settings.dart';

void main() {
  test('defaults follow product constraints', () {
    const settings = ClearViewSettings();
    expect(settings.blinkRatePerMinute, 8);
    expect(settings.breakIntervalMinutes, 10);
    expect(settings.pauseDuringFullscreen, isTrue);
  });

  test('copyWith preserves unrelated values', () {
    const settings = ClearViewSettings();
    final changed = settings.copyWith(breakIntervalMinutes: 15);
    expect(changed.breakIntervalMinutes, 15);
    expect(changed.blinkRatePerMinute, 8);
  });
}
