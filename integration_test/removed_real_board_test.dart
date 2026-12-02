import 'dart:async';

import 'package:cam_board_core/cam_board_core.dart';
import 'package:cam_board_host/services/board_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// 連到一個真的看板，等看板端把這一位「請出去」，確認：
/// 收到的原因是被請出去；之後從同一台電腦再加入也不收。
///
/// 需要一支和這台電腦在同一個網路、已經在看板端按了「註冊」的手機。
/// 用 `--dart-define=BOARD=<看板端畫面上顯示的位址>` 指定位址；沒指定時跳過。
/// 印出「請在看板端按請出去」後，要在 [_waitSeconds] 秒內按「整合測試」旁邊的「請出去」。
/// 跑完之後這台電腦在這次註冊期間都進不去，要在看板端撤銷註冊再註冊一次。
const _boardAddress = String.fromEnvironment('BOARD');
const _waitSeconds = int.fromEnvironment('REMOVE_WAIT', defaultValue: 30);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final skip = _boardAddress.isEmpty ? '沒有用 --dart-define=BOARD=… 指定看板' : null;

  testWidgets('被請出去之後收到原因，再加入也不收', skip: skip != null, (tester) async {
    final board = BoardInfo.parseAddress(_boardAddress);

    /// 連一次。回傳有沒有收到過畫面，以及被結束時的說明（[seconds] 秒內沒被結束是 null）。
    Future<({bool sawVideo, String? ended})> watch({
      required int seconds,
      required bool announce,
    }) async {
      final link = WebRtcBoardLink();
      var sawVideo = false;
      final ended = Completer<String>();
      final events = link.events.listen((event) {
        switch (event) {
          case VideoSizeChanged():
            if (!sawVideo && announce) {
              // ignore: avoid_print
              print('請在看板端按請出去');
            }
            sawVideo = true;
          case LinkEnded(:final message):
            if (!ended.isCompleted) ended.complete(message);
          case ConnectAdvanced() || ShotReceived():
            break;
        }
      });
      await tester.runAsync(() => link.connect(board, viewerName: '整合測試'));
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: link.buildView())),
      );
      try {
        for (var i = 0; i < seconds * 4 && !ended.isCompleted; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 250)),
          );
          await tester.pump();
        }
        return (
          sawVideo: sawVideo,
          ended: ended.isCompleted ? await ended.future : null,
        );
      } finally {
        await events.cancel();
        await tester.runAsync(link.close);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }

    final first = await watch(seconds: _waitSeconds + 10, announce: true);
    expect(first.sawVideo, isTrue, reason: '一開始要看得到畫面，才談得上被請出去');
    // ignore: avoid_print
    print('第一次觀看結束：${first.ended}');
    expect(first.ended, describeByeReason(ByeReason.removed));

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );

    final again = await watch(seconds: 10, announce: false);
    // ignore: avoid_print
    print('再加入一次：${again.ended}，有沒有畫面：${again.sawVideo}');
    expect(again.sawVideo, isFalse, reason: '被請出去之後不該再看得到畫面');
    expect(again.ended, describeByeReason(ByeReason.removed));
  });
}
