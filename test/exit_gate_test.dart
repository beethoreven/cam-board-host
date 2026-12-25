import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:cam_board_host/services/exit_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('收好了才放行', () async {
    final cleaned = Completer<void>();
    AppExitResponse? answer;
    final gate = ExitGate(() => cleaned.future);
    unawaited(gate.onExitRequested().then((value) => answer = value));

    await pumpEventQueue();
    expect(answer, isNull);

    cleaned.complete();
    await pumpEventQueue();
    expect(answer, AppExitResponse.exit);
  });

  test('等待期間再要求一次，不會重複收，兩次都放行', () async {
    var count = 0;
    final cleaned = Completer<void>();
    final gate = ExitGate(() {
      count++;
      return cleaned.future;
    });
    final answers = Future.wait([
      gate.onExitRequested(),
      gate.onExitRequested(),
    ]);
    cleaned.complete();

    expect(await answers, [AppExitResponse.exit, AppExitResponse.exit]);
    expect(count, 1);
  });

  test('一直收不完：時間到了照樣放行', () async {
    final gate = ExitGate(
      () => Completer<void>().future,
      timeout: const Duration(milliseconds: 20),
    );
    expect(await gate.onExitRequested(), AppExitResponse.exit);
  });

  test('收的時候出錯：照樣放行', () async {
    expect(
      await ExitGate(() async => throw StateError('壞了')).onExitRequested(),
      AppExitResponse.exit,
    );
    expect(
      await ExitGate(() => throw StateError('壞了')).onExitRequested(),
      AppExitResponse.exit,
    );
  });
}
