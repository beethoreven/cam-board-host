import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:nativeapi/nativeapi.dart' as native;

/// Windows 上找出鄉民端自己的視窗，不管它現在是不是作用中、看不看得到。
///
/// 底層套件的「目前的視窗」在 Windows 上問的是系統「這條執行緒作用中的視窗」，
/// 視窗被隱藏時（可能還有別的情況）拿到的是空的。這裡改成直接列出最上層的視窗，
/// 找出屬於這個程式、而且是 Flutter 主視窗的那一個。找不到時回傳 null。
native.Window? findOwnWindowOnWindows() {
  if (!Platform.isWindows) return null;
  final user32 = DynamicLibrary.open('user32.dll');
  final findWindowEx = user32
      .lookupFunction<
        IntPtr Function(IntPtr, IntPtr, Pointer<Utf16>, Pointer<Utf16>),
        int Function(int, int, Pointer<Utf16>, Pointer<Utf16>)
      >('FindWindowExW');
  final getWindowThreadProcessId = user32
      .lookupFunction<
        Uint32 Function(IntPtr, Pointer<Uint32>),
        int Function(int, Pointer<Uint32>)
      >('GetWindowThreadProcessId');

  // Flutter 產生的 Windows 外殼給主視窗的類別名稱（windows/runner/win32_window.cpp）。
  final className = 'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16();
  final owner = calloc<Uint32>();
  try {
    var hwnd = 0;
    while (true) {
      hwnd = findWindowEx(0, hwnd, className, nullptr);
      if (hwnd == 0) return null;
      getWindowThreadProcessId(hwnd, owner);
      // 別的 Flutter 程式（或另一個鄉民端）的視窗也是這個類別，要比對是不是自己的。
      if (owner.value == pid) {
        return native.Window.createWithNativeWindow(
          Pointer<Void>.fromAddress(hwnd),
        );
      }
    }
  } finally {
    calloc.free(className);
    calloc.free(owner);
  }
}
