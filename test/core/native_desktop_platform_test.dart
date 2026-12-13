import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/platform/native_desktop_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('clearview/usage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('reads idle seconds from the runner channel', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'systemIdleTime');
      return 12.5;
    });

    final idle = await const NativeDesktopPlatform().systemIdleTime();
    expect(idle, const Duration(milliseconds: 12500));
  });

  test('an absent or null runner answer is unknown, never zero', () async {
    expect(await const NativeDesktopPlatform().systemIdleTime(), isNull);

    messenger.setMockMethodCallHandler(channel, (call) async => null);
    expect(await const NativeDesktopPlatform().systemIdleTime(), isNull);
  });
}
