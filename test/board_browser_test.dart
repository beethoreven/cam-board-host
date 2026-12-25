import 'dart:async';

import 'package:cam_board_host/services/board_browser.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('開始與停止', () {
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    const channel = MethodChannel('fr.skyost.bonsoir');

    /// 套件收到的指令，照順序。
    late List<String> calls;

    /// 指令要等它完成才會有回應，用來停在開到一半的地方。
    late Map<String, Completer<void>> holds;

    setUp(() {
      calls = [];
      holds = {};
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'discovery.initialize') {
          final id = (call.arguments as Map)['id'];
          messenger.setMockStreamHandler(
            EventChannel('fr.skyost.bonsoir.discovery.$id'),
            MockStreamHandler.inline(onListen: (_, _) {}),
          );
        }
        await holds[call.method]?.future;
        return true;
      });
    });

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('還在開的時候叫停：等開好了再停，不會留下沒人停的搜尋', () async {
      final hold = holds['discovery.initialize'] = Completer<void>();
      final browser = BonsoirBoardBrowser();
      final started = browser.start();
      await pumpEventQueue();
      expect(calls, ['discovery.initialize']);

      var stopped = false;
      final stopping = browser.stop().then((_) => stopped = true);
      await pumpEventQueue();
      expect(stopped, isFalse);

      hold.complete();
      await started;
      await stopping;
      expect(calls, [
        'discovery.initialize',
        'discovery.start',
        'discovery.stop',
      ]);
    });

    test('停掉之後可以再開始', () async {
      final browser = BonsoirBoardBrowser();
      await browser.start();
      await browser.stop();
      await browser.start();
      expect(calls.last, 'discovery.start');
      await browser.stop();
    });

    test('關閉之後再叫它開始，也不會再開', () async {
      final browser = BonsoirBoardBrowser();
      await browser.start();
      await browser.close();
      calls.clear();
      await browser.start();
      expect(calls, isEmpty);
    });

    test('開始失敗：叫它開始的人知道，之後仍然停得了', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'x'),
      );
      final browser = BonsoirBoardBrowser();
      await expectLater(browser.start(), throwsA(isA<PlatformException>()));
      await browser.stop();
    });
  });

  group('pickHost', () {
    test('沒有位址時回傳 null', () {
      expect(pickHost([]), isNull);
    });

    test('同時有 IPv4 和 IPv6 時用 IPv4，不管順序', () {
      expect(pickHost(['fe80::1', '192.168.1.10']), '192.168.1.10');
      expect(pickHost(['192.168.1.10', 'fe80::1']), '192.168.1.10');
    });

    test('有好幾個 IPv4 時用區域網路上的那一個', () {
      expect(pickHost(['100.64.3.4', '192.168.1.10']), '192.168.1.10');
    });

    test('只有 IPv6 時就用它', () {
      expect(pickHost(['fe80::1']), 'fe80::1');
    });
  });
}
