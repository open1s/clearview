import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

class DesktopRuntime {
  DesktopRuntime._();

  static final DesktopRuntime instance = DesktopRuntime._();

  static const _trayIconBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAAAgUlEQVR42u2XwQ0AIQgEKeqKszBbujr0baJynMLuAxK+zuhDWBFjPeWtuxaP0qBuMouDm9J3RH6AtyIn8HbYNonLcJuEE/ybhDNclwiADxKI269fIRA+fwWoAAA+SqRACqQAXCB/QophBB/HFAsJfCWjWEop1nKKYEIRzSjCaUQ878SW574lKFPbAAAAAElFTkSuQmCC';

  TrayIcon? _trayIcon;
  bool _initialized = false;
  bool _allowClose = false;

  /// When true (the default), a window close request hides to tray; when
  /// false, the close request proceeds and the app quits.
  bool closeToTray = true;

  /// Set by the shell: starts the floating 20-second micro-break from the
  /// tray menu, surfacing the window first so the card is visible.
  void Function()? onStartMicroBreak;

  Future<void> initialize() async {
    if (_initialized) return;
    final window = WindowManager.instance.getCurrent();
    if (window == null) return;

    final tray = TrayIcon.create();
    final menu = Menu.create();
    if (tray == null || menu == null) return;

    tray.icon = Image.fromBase64(_trayIconBase64);
    tray.setTooltip('ClearView');

    final showItem = MenuItem.createWithLabelAndType(
      'Open ClearView',
      MenuItemType.normal,
    );
    final microItem = MenuItem.createWithLabelAndType(
      '开始 20 秒微休息',
      MenuItemType.normal,
    );
    final exitItem = MenuItem.createWithLabelAndType(
      'Quit',
      MenuItemType.normal,
    );
    if (showItem == null || microItem == null || exitItem == null) return;

    microItem.addListener((event) {
      if (event is MenuItemClickedEvent) {
        window.show();
        onStartMicroBreak?.call();
      }
    });

    showItem.addListener((event) {
      if (event is MenuItemClickedEvent) window.show();
    });
    exitItem.addListener((event) {
      if (event is MenuItemClickedEvent) {
        _allowClose = true;
        window.close();
      }
    });

    menu.addItem(showItem);
    menu.addItem(microItem);
    menu.addSeparator();
    menu.addItem(exitItem);
    tray.setContextMenu(menu);
    tray.setContextMenuTrigger(ContextMenuTrigger.rightClicked);
    tray.addListener((event) {
      if (event is TrayIconClickedEvent) window.show();
    });

    window.addListener((event) {
      if (event is WindowCloseRequestedEvent && !_allowClose && closeToTray) {
        event.request.cancel();
        window.hide();
      }
    });

    tray.setVisible(true);
    _trayIcon = tray;
    _initialized = true;
  }

  Future<void> setTrayVisible(bool visible) async {
    _trayIcon?.setVisible(visible);
  }

  Future<void> dispose() async {
    _trayIcon?.dispose();
    _trayIcon = null;
    _initialized = false;
  }
}
