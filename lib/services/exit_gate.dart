import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';

/// 程式要關閉時，先把該收的收掉再放行。
///
/// 只會讓關閉晚一點點，不會擋住關閉：收不掉、或等超過 [timeout]，都照樣放行。
class ExitGate {
  ExitGate(this._cleanUp, {this.timeout = const Duration(seconds: 1)});

  final Future<void> Function() _cleanUp;

  /// 最多等多久。
  final Duration timeout;

  Future<AppExitResponse>? _answer;

  /// 給 `AppLifecycleListener.onExitRequested` 用。
  ///
  /// 還在等的時候使用者可能再按一次關閉，那時共用同一次，不會重複收。
  Future<AppExitResponse> onExitRequested() => _answer ??= _cleanUpThenExit();

  Future<AppExitResponse> _cleanUpThenExit() async {
    debugPrint('關閉：收到要求');
    final watch = Stopwatch()..start();
    try {
      await _cleanUp().timeout(timeout);
      debugPrint('關閉：收好了，花了 ${watch.elapsedMilliseconds} 毫秒');
    } catch (e) {
      debugPrint('關閉：沒收好就放行（$e）');
    }
    return AppExitResponse.exit;
  }
}
