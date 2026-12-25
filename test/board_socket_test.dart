import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cam_board_host/services/board_signal.dart';
import 'package:cam_board_host/services/board_socket.dart';
import 'package:flutter_test/flutter_test.dart';

/// 用真的連線測鄉民端怎麼連到看板端：只連區域網路，對方送太大的東西就斷線。
void main() {
  /// 架一個伺服器，每個要求交給 [onRequest]。
  Future<Uri> serve(FutureOr<void> Function(HttpRequest) onRequest) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen(onRequest);
    return Uri.parse('ws://127.0.0.1:${server.port}');
  }

  test('不是區域網路上的位址不連', () async {
    for (final host in ['8.8.8.8', '100.64.0.1', 'example.com', '[::1]']) {
      await expectLater(
        connectBoardSocket(Uri.parse('wss://$host:47800')),
        throwsA(isA<SocketException>()),
        reason: host,
      );
    }
  });

  test('搜尋到的看板位址在外面：跟連不上一樣結束，不會送出鄉民名稱', () async {
    final signal = BoardSignal(
      uri: Uri.parse('wss://8.8.8.8:47800'),
      viewerName: '阿明',
    );
    await signal.connect();
    expect((await signal.ended).message, '連不上看板端，它可能已經撤銷註冊');
  });

  test('對方叫我們轉到別的地方：不跟過去', () async {
    var visited = false;
    final elsewhere = await serve((request) {
      visited = true;
      request.response.close();
    });
    final board = await serve((request) {
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set('Location', elsewhere.replace(scheme: 'http').toString())
        ..close();
    });

    await expectLater(
      connectBoardSocket(board),
      throwsA(isA<WebSocketException>()),
    );
    expect(visited, isFalse);
  });

  test('升級的回覆對不上：不當成連上了', () async {
    final board = await serve((request) async {
      final response = request.response
        ..statusCode = HttpStatus.switchingProtocols
        ..headers.set(HttpHeaders.connectionHeader, 'Upgrade')
        ..headers.set(HttpHeaders.upgradeHeader, 'websocket')
        ..headers.set('Sec-WebSocket-Accept', 'xxxx')
        ..headers.contentLength = 0;
      (await response.detachSocket()).destroy();
    });
    await expectLater(
      connectBoardSocket(board),
      throwsA(isA<WebSocketException>()),
    );
  });

  test('不要求壓縮', () async {
    String? extensions;
    final board = await serve((request) async {
      extensions = request.headers.value('Sec-WebSocket-Extensions');
      await WebSocketTransformer.upgrade(request);
    });
    final socket = await connectBoardSocket(board);
    expect(extensions, isNull);
    await socket.close();
  });

  group('對方送來的大小', () {
    /// 看板端連上後送出 [data]。回傳鄉民端收到的東西，以及連線有沒有被斷掉。
    Future<(List<Object?>, bool cut)> receive(Object data) async {
      final board = await serve((request) async {
        final socket = await WebSocketTransformer.upgrade(request);
        socket.done.ignore();
        socket.add(data);
      });
      final socket = await connectBoardSocket(board);
      final received = <Object?>[];
      final ended = Completer<bool>();
      socket.listen(
        (message) {
          received.add(message);
          if (!ended.isCompleted) ended.complete(false);
        },
        onDone: () {
          if (!ended.isCompleted) ended.complete(true);
        },
        onError: (Object _) {},
      );
      final cut = await ended.future.timeout(const Duration(seconds: 10));
      unawaited(socket.close());
      return (received, cut);
    }

    test('最大的照片收得下', () async {
      final (received, cut) = await receive(Uint8List(maxBoardPhotoBytes));
      expect(maxBoardPhotoBytes, 25165824);
      expect((received.single! as List<int>).length, maxBoardPhotoBytes);
      expect(cut, isFalse);
    });

    test('比最大的照片還大：斷線，不交出來', () async {
      final (received, cut) = await receive(Uint8List(maxBoardPhotoBytes + 1));
      expect(received, isEmpty);
      expect(cut, isTrue);
    });

    test('文字訊息的上限小得多', () async {
      final (ok, _) = await receive('x' * maxBoardTextBytes);
      expect(ok, hasLength(1));
      final (received, cut) = await receive('x' * (maxBoardTextBytes + 1));
      expect(received, isEmpty);
      expect(cut, isTrue);
    });
  });
}
