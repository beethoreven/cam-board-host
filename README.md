# 中文

## cam-board-host — 鄉民端（macOS app「看板的鄉民」）

接投影機的那台電腦上跑的 app：找到區域網路上的看板，把它的畫面顯示出來。這份文件分成兩個獨立的部分，請依需求閱讀:

- **[專案報告](#專案報告)**：這個 app 做什麼、幾個關鍵設計為什麼長這樣。
- **[架設 SOP](#架設-sop)**：怎麼從零建置並執行。

這兩部分刻意分開，不要交叉閱讀；報告是背景知識，SOP 是操作手冊。

---

## 專案報告

### 這是什麼

開啟後會列出區域網路上註冊中的看板，點一個就開始看。可以旋轉、左右反轉、放到最大；按「我要抄錄」之後，看板端每拍一張，就存一張沒有經過視訊壓縮的圖到使用者選的資料夾。

### 系統架構

```
cam-board/                 ← meta-repo，本身不部署
├── cam-board-core/        ← 兩端共用的規則
├── cam-board-client/      ← 看板端（Android）
├── cam-board-host/        ← 本 repo：鄉民端（macOS）
└── cam-board-web/         ← 網站
```

`lib/board_list_controller.dart`（看板清單）和 `lib/viewer_controller.dart`（觀看）把 core 的規則接上 `lib/services/` 裡的服務。每個服務都先定義介面，測試時換成假的。

### 為什麼視窗永遠等於畫面的大小

投影的時候黑邊會佔掉畫面。所以視窗沒有邊框，大小和比例永遠跟著畫面走；「放到最大」是在螢幕內維持比例放大並置中，不用系統的全螢幕（它會把空白處塗黑）。

### 卡住時由這一端發起救援

連線是這一端去連看板端，所以救援也由這一端發起：一陣子沒有回應就換一條新的連線接回原本那一次觀看；連續幾秒沒有新畫面就把視訊連線整條重建。視窗、抄錄都不中斷。連續幾次救不回來才回到清單並說明原因。

### 照片在這一端轉成圖檔

看板端送來的是還沒壓縮的原始畫面，轉成 PNG、轉正、套用這一端的旋轉與反轉都在電腦上做。手機做同一件事慢得多，會讓拍照卡住。代價是存不進去時只有這一端自己知道，所以由這一端顯示原因。

### 手動加入的看板要自己重新確認

有些熱點會擋自動搜尋，所以可以手動輸入看板端畫面上的位址。自動搜尋到的看板會自己更新，手動的不會，因此每隔一陣子重新問一次名稱：變了就更新，連不上就標示出來但不移除。

### 檔案結構

| 位置 | 內容 |
|---|---|
| `lib/main.dart` | 進入點，把真的服務接上 |
| `lib/board_list_controller.dart`、`lib/viewer_controller.dart` | 看板清單、觀看的流程 |
| `lib/screens/` | 看板清單與觀看的畫面 |
| `lib/services/board_browser.dart`、`board_probe.dart` | 自動搜尋看板、確認某個位址上是不是看板 |
| `lib/services/board_signal.dart`、`board_socket.dart` | 對看板端的訊息連線（含自動換連線） |
| `lib/services/board_link.dart` | 視訊連線（含自動重建） |
| `lib/services/shot_store.dart` | 把抄錄的照片存成 PNG |
| `lib/services/window_control.dart` | 視窗的大小與位置 |
| `test/` | 單元測試與畫面測試，`fakes.dart` 是假的服務 |
| `integration_test/` | 在真的 macOS 程式裡跑的測試，以及連到實機的測試；每個檔案開頭寫了用法 |

### 已知限制

- 不驗證看板的身分：同一個區域網路上有人假裝成看板的話分辨不出來。
- 沒有經過 Apple 的公證，別台 Mac 第一次打開會被系統擋下來，要到「系統設定 → 隱私權與安全性」按「強制打開」。
- 一次只看一個看板。
- 只有 macOS 版。

---

# 架設 SOP / Setup Guide

## Part A. 拿到程式碼與工具

### 1. 從 meta-repo 拿程式碼

這個 app 用相對路徑引用 `cam-board-core`，單獨 clone 建不起來：

```bash
git clone --recurse-submodules https://github.com/beethoreven/cam-board.git
```

### 2. 安裝工具

需要 Xcode 和 FVM。FVM 是管理 Flutter 版本的工具，版本寫在 meta-repo 根目錄的 `.fvmrc`。

```bash
dart pub global activate fvm
```

```bash
fvm install
```

## Part B. 測試、執行、建置

以下都在 `cam-board-host` 資料夾裡執行。

### 1. 測試

```bash
fvm flutter analyze && fvm flutter test
```

### 2. 執行

```bash
fvm flutter run -d macos
```

第一次搜尋看板時，系統會問要不要允許尋找區域網路上的裝置，要選允許，否則清單會是空的。

### 3. 建置正式版

```bash
fvm flutter build macos --release
```

成品在 `build/macos/Build/Products/Release/看板的鄉民.app`，可以直接打開或拖到「應用程式」。

## Part C. 環境變數總覽

這個 app 不使用任何環境變數。

---

# English

## cam-board-host — viewer side (macOS app "看板的鄉民")

The app that runs on the computer connected to the projector: it finds boards on the local network and shows their picture. This document has two independent parts; read whichever you need:

- **[Project Report](#project-report)**: what the app does and why a few key designs look the way they do.
- **[Setup Guide](#setup-guide)**: how to build and run it from scratch.

The two parts are deliberately separate; do not read them interleaved. The report is background, the guide is an operating manual.

---

## Project Report

### What This Is

On launch it lists the boards registered on the local network; click one to start watching. The picture can be rotated, mirrored and maximised; after "我要抄錄" (start recording) is pressed, each photo the board takes is saved, without video compression, into a folder the user chose.

### System Architecture

```
cam-board/                 ← meta-repo, not deployed itself
├── cam-board-core/        ← rules shared by both sides
├── cam-board-client/      ← board side (Android)
├── cam-board-host/        ← this repo: viewer side (macOS)
└── cam-board-web/         ← website
```

`lib/board_list_controller.dart` (the board list) and `lib/viewer_controller.dart` (watching) wire the rules from core to the services in `lib/services/`. Every service is defined as an interface first and replaced by a fake in tests.

### Why the window always matches the picture

Black bars waste projected area. So the window has no border and always follows the picture's size and aspect ratio; "maximise" scales it up within the screen, centred and in proportion, instead of using the system's full screen (which paints the empty area black).

### This side starts the recovery when things get stuck

This side is the one that connects to the board, so it also starts the recovery: after a while with no reply it opens a new connection and resumes the same viewing; after several seconds with no new frame it rebuilds the whole video connection. The window and the recording are not interrupted. Only after several failed attempts in a row does it return to the list and say why.

### Photos are turned into image files on this side

The board sends the raw, uncompressed frame; converting it to PNG, turning it upright and applying this side's rotation and mirroring all happen on the computer. A phone does the same work far more slowly and would stall shooting. The cost is that only this side knows when saving fails, so this side shows the reason.

### Manually added boards have to be re-checked

Some hotspots block automatic discovery, so the address shown on the board's screen can be typed in by hand. Discovered boards update themselves; manual ones do not, so their name is asked again every so often: a changed name is updated, and an unreachable board is marked but not removed.

### File Structure

| Location | Contents |
|---|---|
| `lib/main.dart` | Entry point; wires in the real services |
| `lib/board_list_controller.dart`, `lib/viewer_controller.dart` | The flows for the board list and for watching |
| `lib/screens/` | The board list screen and the viewing screen |
| `lib/services/board_browser.dart`, `board_probe.dart` | Discovering boards; checking whether an address is a board |
| `lib/services/board_signal.dart`, `board_socket.dart` | The message connection to a board (including automatic reconnection) |
| `lib/services/board_link.dart` | The video connection (including automatic rebuilding) |
| `lib/services/shot_store.dart` | Saving recorded photos as PNG |
| `lib/services/window_control.dart` | Window size and position |
| `test/` | Unit and widget tests; `fakes.dart` holds the fake services |
| `integration_test/` | Tests that run inside the real macOS app, and tests against a real phone; usage is at the top of each file |

### Known Limitations

- The board's identity is not verified: someone impersonating a board on the same local network cannot be told apart.
- The app is not notarised by Apple, so another Mac blocks it on first launch; go to "System Settings → Privacy & Security" and choose "Open Anyway".
- Only one board is watched at a time.
- macOS only.

---

# Setup Guide

## Part A. Get the code and the tools

### 1. Get the code from the meta-repo

The app references `cam-board-core` by a relative path and will not build when cloned alone:

```bash
git clone --recurse-submodules https://github.com/beethoreven/cam-board.git
```

### 2. Install the tools

You need Xcode and FVM. FVM is a Flutter version manager; the version is in `.fvmrc` at the root of the meta-repo.

```bash
dart pub global activate fvm
```

```bash
fvm install
```

## Part B. Test, run, build

Run everything below inside the `cam-board-host` folder.

### 1. Test

```bash
fvm flutter analyze && fvm flutter test
```

### 2. Run

```bash
fvm flutter run -d macos
```

The first time it searches for boards, the system asks whether to allow finding devices on the local network; choose Allow, otherwise the list stays empty.

### 3. Build the release version

```bash
fvm flutter build macos --release
```

The output is `build/macos/Build/Products/Release/看板的鄉民.app`; open it directly or drag it into Applications.

## Part C. Environment variables

This app uses no environment variables.
