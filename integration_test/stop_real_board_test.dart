import 'dart:async';

import 'package:cam_board_core/cam_board_core.dart';
import 'package:cam_board_host/services/board_link.dart';
import 'package:cam_board_host/services/board_socket.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// 對一個真的看板驗證「不給看了」不會被別的鄉民端拖住：先加入一位連著卻不收資料的，
/// 再加入一位正常看的，看板端按「不給看了」之後，正常看的這一位要馬上被告知結束。
///
/// 需要一支和這台電腦在同一個網路、已經在看板端按了「註冊」的手機。
/// 用 `--dart-define=BOARD=<看板端畫面上顯示的位址>` 指定位址；沒指定時跳過。
/// 印出「請在 10 秒內…」後，在看板端連按 5 次「拍照」，接著馬上按「不給看了」。
/// 太晚按的話，看板端已經自己發現那一位沒有回應而切斷它，就測不到這件事了。
/// 同時看手機：按下去的當下預覽就要停，接著回到等候中，相機的綠點消失。
const _boardAddress = String.fromEnvironment('BOARD');
const _waitSeconds = int.fromEnvironment('STOP_WAIT', defaultValue: 20);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('有人連著卻不收資料時，不給看了照樣停得掉', skip: _boardAddress.isEmpty, (
    tester,
  ) async {
    final board = BoardInfo.parseAddress(_boardAddress);
    Future<void> wait(int milliseconds) async {
      await tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
      );
      await tester.pump();
    }

    final stuck = (await tester.runAsync(
      () => connectBoardSocket(board.signalUri),
    ))!;
    final reading = stuck.listen((_) {}, onError: (Object _) {});
    stuck.add(JoinMessage(name: '不收資料的', session: 'b' * 32).encode());
    await wait(4000);
    // 回覆連線資訊，看板端才不會因為等不到而先結束它；內容是空的，不會真的有畫面。
    stuck
      ..add(const AnswerMessage(sdp: '').encode())
      ..add(const RecordStartMessage().encode());

    final link = WebRtcBoardLink();
    var hasVideo = false;
    final ended = Completer<String>();
    final events = link.events.listen((event) {
      switch (event) {
        case VideoSizeChanged():
          hasVideo = true;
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
      for (var i = 0; i < 40 && !hasVideo; i++) {
        await wait(250);
      }
      expect(hasVideo, isTrue, reason: '一開始要看得到畫面');

      // ignore: avoid_print
      print('請在 10 秒內在看板端連按 5 次拍照，接著馬上按不給看了');
      // 從現在起不再收任何東西。
      reading.pause();
      for (var i = 0; i < _waitSeconds * 4 && !ended.isCompleted; i++) {
        await wait(250);
      }
      expect(ended.isCompleted, isTrue, reason: '看板端按了之後，這一位要被告知結束');
      expect(await ended.future, describeByeReason(ByeReason.boardStopped));
    } finally {
      await events.cancel();
      await tester.runAsync(link.close);
      await tester.runAsync(() async {
        await reading.cancel();
        unawaited(stuck.close().catchError((Object _) => null));
      });
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
