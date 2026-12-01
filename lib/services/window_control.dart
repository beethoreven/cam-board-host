import 'dart:io';

import 'package:cam_board_core/cam_board_core.dart';
import 'package:flutter/widgets.dart' show Widget;
import 'package:nativeapi/nativeapi.dart' as native;
import 'package:window_manager/window_manager.dart' show DragToMoveArea;

import 'own_window_windows.dart';

/// 螢幕上的一塊區域：位置加大小。
typedef ScreenArea = ({double left, double top, Dimensions size});

/// 控制鄉民端的視窗。
///
/// 用介面隔開，畫面測試才能換成假的，不需要真的視窗。
abstract interface class WindowControl {
  /// 視窗所在的螢幕上，扣掉選單列和 Dock 之後可以用的區域。
  ScreenArea workArea();

  /// 視窗目前的位置和大小。
  WindowFrame currentFrame();

  /// 切換成觀看用的視窗：沒有邊框，位置和大小照 [frame]，
  /// 使用者拉動邊緣調整大小時維持同樣的長寬比。
  void showVideo(WindowFrame frame);

  /// 切換回看板清單用的一般視窗，回到觀看之前的位置和大小。
  void showList();

  /// 把 [child] 包成「按住就能拖動視窗」的區域。觀看時視窗沒有標題列，
  /// 要靠這個才能移動。
  Widget dragArea({required Widget child});
}

/// 用 window_manager 0.6.0 底層的 nativeapi 實作。
///
/// 取得螢幕可用範圍原本該用 screen_retriever，但它的最新版要求 Flutter 3.50，
/// 而且和 window_manager 0.6.0 依賴的 nativeapi 版本衝突，所以直接用 nativeapi。
class NativeWindowControl implements WindowControl {
  /// 鄉民端自己的視窗。
  ///
  /// macOS 上套件的「目前的視窗」一定拿得到（沒有主視窗時它會退回第一個視窗）。
  /// Windows 上它只認作用中的視窗，視窗被隱藏時是空的；看板端按「不給看了」的時候
  /// 鄉民端不一定在使用者面前，所以 Windows 上第一次拿到之後記住它的編號，之後一律
  /// 用編號找，一開始就拿不到時改成自己去找（見 [findOwnWindowOnWindows]）。
  native.Window get _window {
    final manager = native.WindowManager.instance;
    if (!Platform.isWindows) return manager.getCurrent()!;
    final id = _windowId;
    final known = id == null ? null : manager.get(id);
    if (known != null) return known;
    final found = manager.getCurrent() ?? findOwnWindowOnWindows();
    if (found == null) throw StateError('找不到鄉民端自己的視窗');
    _windowId = found.id;
    return found;
  }

  /// Windows 上記住的視窗編號，見 [_window]。
  int? _windowId;

  /// 進入觀看之前的視窗位置和大小，回到清單時還原。
  native.Rectangle? _listBounds;

  @override
  ScreenArea workArea() {
    final bounds = _window.bounds;
    final centerX = bounds.x + bounds.width / 2;
    final centerY = bounds.y + bounds.height / 2;
    final displays = native.DisplayManager.instance.getAll();
    try {
      // 視窗中心點落在哪個螢幕，就用那個螢幕。接投影機時通常有兩個以上。
      final display = displays.firstWhere((d) {
        final position = d.position;
        final size = d.size;
        return centerX >= position.x &&
            centerX < position.x + size.width &&
            centerY >= position.y &&
            centerY < position.y + size.height;
      }, orElse: () => displays.first);
      final area = display.workArea;
      return (
        left: area.x,
        top: area.y,
        size: Dimensions(area.width, area.height),
      );
    } finally {
      for (final display in displays) {
        display.dispose();
      }
    }
  }

  @override
  WindowFrame currentFrame() {
    final bounds = _window.bounds;
    return WindowFrame(
      left: bounds.x,
      top: bounds.y,
      size: Dimensions(bounds.width, bounds.height),
    );
  }

  @override
  void showVideo(WindowFrame frame) {
    final window = _window;
    if (_listBounds == null) {
      _listBounds = window.bounds;
      window.setFrameless(true);
    }
    // 先解除比例限制再設定大小，否則舊的比例會把新的大小擋回去。
    window.aspectRatio = 0;
    window.bounds = native.Rectangle(
      x: frame.left,
      y: frame.top,
      width: frame.size.width,
      height: frame.size.height,
    );
    window.aspectRatio = frame.size.aspectRatio;
  }

  @override
  void showList() {
    final saved = _listBounds;
    if (saved == null) return;
    _listBounds = null;
    final window = _window;
    // Windows 上縮到最小的視窗設了位置和大小也不會留下來，還原之後仍是觀看時的大小。
    // 觀看被結束是使用者該知道的事，所以先把視窗叫回來再還原。
    // macOS 上沒有驗過會不會這樣，先不動它的行為。
    if (Platform.isWindows && window.isMinimized) window.restore();
    window.aspectRatio = 0;
    window.setFrameless(false);
    window.bounds = saved;
  }

  @override
  Widget dragArea({required Widget child}) => DragToMoveArea(child: child);
}
