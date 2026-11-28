import 'dart:io';

/// 連到看板端的訊息連線。
///
/// 看板端用的是它自己簽的憑證（每次註冊都換），所以走加密連線（`wss`）時不檢查
/// 憑證是誰的。這樣擋得住在同一個網路上監聽的人；擋不住有人假裝成看板端，
/// 那是另一件事（使用者決定不做）。`ws` 開頭的位址照一般方式連，測試會用到。
Future<WebSocket> connectBoardSocket(Uri uri) {
  if (uri.scheme != 'wss') return WebSocket.connect(uri.toString());
  final client = HttpClient()..badCertificateCallback = (_, _, _) => true;
  return WebSocket.connect(uri.toString(), customClient: client);
}
