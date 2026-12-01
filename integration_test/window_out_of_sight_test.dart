import 'dart:io';

import 'package:cam_board_core/cam_board_core.dart';
import 'package:cam_board_host/services/window_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nativeapi/nativeapi.dart' as native;

/// 鄉民端的視窗不在使用者面前時（被隱藏、縮到最小），視窗控制照樣要能用。
///
/// 看板端按「不給看了」的時候，鄉民端不一定在使用者面前。Windows 上 1.4.0 在這種時候
/// 回到清單會出錯：觀看用的無邊框視窗被隱藏時，底層套件拿不到「目前的視窗」，畫面就
/// 停在全黑、沒有邊框的觀看視窗、關不掉；縮到最小時設定的大小不會留下來，還原後仍是
/// 觀看的大小。
///
/// 套件什麼時候拿不到視窗，試出來的是：無邊框的視窗縮到最小、還原、再隱藏之後。
/// 只隱藏、或有邊框時都還拿得到，所以測試照這個順序做（見 [loseCurrentWindow]）。
///
/// 只在 Windows 上跑。會實際隱藏、縮小、移動視窗。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final skip = !Platform.isWindows;

  const video = Dimensions(270, 480);

  /// 讓視窗有時間真的變過去。
  Future<void> settle(WidgetTester tester) => tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 1200)),
  );

  /// 把無邊框的 [own] 弄成套件拿不到「目前的視窗」的狀態（視窗這時是隱藏的）。
  ///
  /// 測試的視窗要在最前面才做得出來：跑的時候同時在用別的視窗，這裡會失敗，
  /// 訊息是「這個測試要測的就是…」那一句，不是程式的問題，重跑一次。
  Future<void> loseCurrentWindow(WidgetTester tester, native.Window own) async {
    own.focus();
    await settle(tester);
    own.minimize();
    await settle(tester);
    own.restore();
    await settle(tester);
    own.hide();
    await settle(tester);
    expect(
      native.WindowManager.instance.getCurrent(),
      isNull,
      reason: '這個測試要測的就是套件拿不到目前視窗的情況（測試的視窗要在最前面，重跑一次）',
    );
  }

  /// 回到清單之後，視窗要回到 [before] 的位置和大小，而且有邊框。
  void expectBackToList(
    WindowControl control,
    native.Window own,
    WindowFrame before,
  ) {
    final now = control.currentFrame();
    expect(now.left, closeTo(before.left, 2));
    expect(now.top, closeTo(before.top, 2));
    expect(now.size.width, closeTo(before.size.width, 2));
    expect(now.size.height, closeTo(before.size.height, 2));
    expect(own.isFrameless, isFalse);
  }

  testWidgets('視窗被隱藏時：照樣切到觀看、再回到清單', skip: skip, (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pump(const Duration(milliseconds: 500));
    final own = native.WindowManager.instance.getCurrent()!;
    final control = NativeWindowControl();
    final before = control.currentFrame();
    final area = control.workArea();

    control.showVideo(
      WindowFrame(left: area.left + 40, top: area.top + 40, size: video),
    );
    await settle(tester);
    try {
      await loseCurrentWindow(tester, own);
      // 觀看途中畫面轉向：換一個大小。
      control.showVideo(
        WindowFrame(
          left: area.left + 40,
          top: area.top + 40,
          size: Dimensions(video.height, video.width),
        ),
      );
      expect(control.currentFrame().size.width, closeTo(video.height, 2));
      control.showList();
    } finally {
      own.show();
      await settle(tester);
    }
    expectBackToList(control, own, before);
  });

  testWidgets('一開始就拿不到目前的視窗：自己找得到', skip: skip, (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pump(const Duration(milliseconds: 500));
    final own = native.WindowManager.instance.getCurrent()!;
    final expected = own.bounds;

    own.setFrameless(true);
    await settle(tester);
    try {
      await loseCurrentWindow(tester, own);
      // 新的控制物件，還沒記住過視窗。
      final frame = NativeWindowControl().currentFrame();
      expect(frame.size.width, closeTo(expected.width, 2));
      expect(frame.size.height, closeTo(expected.height, 2));
    } finally {
      own.show();
      own.setFrameless(false);
      await settle(tester);
    }
  });

  testWidgets('視窗縮到最小時回到清單：視窗回來，而且是清單的大小', skip: skip, (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pump(const Duration(milliseconds: 500));
    final own = native.WindowManager.instance.getCurrent()!;
    final control = NativeWindowControl();
    final before = control.currentFrame();
    final area = control.workArea();

    control.showVideo(
      WindowFrame(left: area.left + 40, top: area.top + 40, size: video),
    );
    await settle(tester);
    own.minimize();
    await settle(tester);

    control.showList();
    await settle(tester);
    expect(own.isMinimized, isFalse);
    expectBackToList(control, own, before);
  });
}
