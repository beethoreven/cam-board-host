import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cam_board_core/cam_board_core.dart';
import 'package:crypto/crypto.dart';

/// 一則文字訊息最多幾個 bytes。最大的是連線資訊，通常幾千個字。
const int maxBoardTextBytes = 256 * 1024;

/// 一筆二進位資料（照片）最多幾個 bytes：[RawFrame] 收得下的最大畫面。
final int maxBoardPhotoBytes = RawFrame.byteLength(
  RawFrame.maxSide,
  RawFrame.maxSide,
);

/// 連到看板端的訊息連線。
///
/// 看板端用的是它自己簽的憑證（每次註冊都換），所以走加密連線（`wss`）時不檢查
/// 憑證是誰的。這樣擋得住在同一個網路上監聽的人；擋不住有人假裝成看板端，
/// 看板的身分在這裡不檢查。`ws` 開頭的位址不加密，測試會用到。
///
/// 不管位址是搜尋到的還是手動輸入的，都要在區域網路上才連，否則丟
/// [SocketException]：看板只會在區域網路上，搜尋到的位址卻是對方自己報的，
/// 不檢查就會連到外面去、報上鄉民名稱，並顯示對方給的畫面。
///
/// 不用 dart:io 的 [WebSocket.connect]，自己送出升級的要求：它會跟著轉址走
/// （上面的檢查就沒有用了），而且沒辦法限制對方送來的大小。
Future<WebSocket> connectBoardSocket(Uri uri) async {
  if (!isLanPeer(uri.host)) {
    throw const SocketException('不是區域網路上的位址');
  }
  final client = HttpClient()..badCertificateCallback = (_, _, _) => true;
  try {
    final request = await client.openUrl(
      'GET',
      uri.replace(scheme: uri.scheme == 'wss' ? 'https' : 'http'),
    );
    final key = base64.encode([
      for (var i = 0; i < 16; i++) _random.nextInt(256),
    ]);
    request
      ..followRedirects = false
      ..headers.set(HttpHeaders.connectionHeader, 'Upgrade')
      ..headers.set(HttpHeaders.upgradeHeader, 'websocket')
      ..headers.set('Sec-WebSocket-Key', key)
      ..headers.set('Sec-WebSocket-Version', '13')
      ..headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    final response = await request.close();
    final upgraded =
        response.statusCode == HttpStatus.switchingProtocols &&
        response.headers.value(HttpHeaders.upgradeHeader)?.toLowerCase() ==
            'websocket' &&
        response.headers.value('Sec-WebSocket-Accept') == _accept(key);
    final socket = await response.detachSocket();
    if (!upgraded) {
      socket.destroy();
      throw const WebSocketException('對方不是看板，或不收這條連線');
    }
    return WebSocket.fromUpgradedSocket(
      _SizeGuardedSocket(
        socket,
        MessageSizeGuard(maxBoardTextBytes, maxBinaryBytes: maxBoardPhotoBytes),
      ),
      serverSide: false,
      // 壓縮過的資料可以很小、解開卻很大，會讓大小的限制失去意義。
      // 照片本來就在同一個區域網路上傳，不需要壓縮。
      compression: CompressionOptions.compressionOff,
      maxPayloadLength: maxBoardPhotoBytes,
    );
  } finally {
    client.close();
  }
}

final _random = Random.secure();

/// 對方回覆升級時該給的確認值（RFC 6455 第 4.2.2 節）。
String _accept(String key) => base64.encode(
  sha1.convert('${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11'.codeUnits).bytes,
);

/// 一條連線，讀進來的資料先看每個資料框的開頭，某一則訊息會超過大小就直接斷線，
/// 不會先收進記憶體；拆成很多個小資料框送也一樣。寫出去的原封不動。
class _SizeGuardedSocket extends Stream<Uint8List> implements Socket {
  _SizeGuardedSocket(this._socket, this._guard);

  final Socket _socket;
  final MessageSizeGuard _guard;

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _socket
      .transform(
        StreamTransformer<Uint8List, Uint8List>.fromHandlers(
          handleData: (chunk, sink) {
            if (_guard.exceeded) return;
            if (_guard.add(chunk)) {
              sink.add(chunk);
            } else {
              // 切斷之後這一條串流會自己結束，不用再關一次。
              _socket.destroy();
            }
          },
        ),
      )
      .listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  Encoding get encoding => _socket.encoding;

  @override
  set encoding(Encoding value) => _socket.encoding = value;

  @override
  void add(List<int> data) => _socket.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _socket.addError(error, stackTrace);

  @override
  Future<void> addStream(Stream<List<int>> stream) => _socket.addStream(stream);

  @override
  Future<void> flush() => _socket.flush();

  @override
  Future<void> close() => _socket.close();

  @override
  Future<void> get done => _socket.done;

  @override
  void destroy() => _socket.destroy();

  @override
  void write(Object? object) => _socket.write(object);

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      _socket.writeAll(objects, separator);

  @override
  void writeCharCode(int charCode) => _socket.writeCharCode(charCode);

  @override
  void writeln([Object? object = '']) => _socket.writeln(object);

  @override
  InternetAddress get address => _socket.address;

  @override
  InternetAddress get remoteAddress => _socket.remoteAddress;

  @override
  int get port => _socket.port;

  @override
  int get remotePort => _socket.remotePort;

  @override
  bool setOption(SocketOption option, bool enabled) =>
      _socket.setOption(option, enabled);

  @override
  Uint8List getRawOption(RawSocketOption option) =>
      _socket.getRawOption(option);

  @override
  void setRawOption(RawSocketOption option) => _socket.setRawOption(option);
}
