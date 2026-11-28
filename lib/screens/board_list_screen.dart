import 'package:cam_board_core/cam_board_core.dart';
import 'package:flutter/material.dart';

import '../board_list_controller.dart';

/// 鄉民端的看板清單。
class BoardListScreen extends StatefulWidget {
  const BoardListScreen({
    super.key,
    required this.controller,
    required this.onWatch,
    required this.viewerName,
    required this.onViewerNameChanged,
    this.notice,
    this.pairingBoard,
    this.onPairingCode,
    this.onPairingCancel,
  });

  /// 剛才點的看板要求配對碼：顯示輸入框。沒有時是 null。
  final BoardInfo? pairingBoard;

  /// 使用者輸入了配對碼。
  final void Function(String code)? onPairingCode;

  /// 使用者不輸入了。
  final VoidCallback? onPairingCancel;

  final BoardListController controller;

  /// 點了清單上的一個看板。
  final void Function(BoardInfo board) onWatch;

  /// 名稱欄位一開始的內容。
  final String viewerName;

  /// 使用者改了名稱。
  final void Function(String name) onViewerNameChanged;

  /// 上一次觀看被迫結束的原因，例如「看板端不給看了」。沒有時是 null。
  final String? notice;

  @override
  State<BoardListScreen> createState() => _BoardListScreenState();
}

class _BoardListScreenState extends State<BoardListScreen> {
  final _address = TextEditingController();
  late final _name = TextEditingController(text: widget.viewerName);
  final _code = TextEditingController();

  void _submitCode() {
    final code = _code.text;
    _code.clear();
    widget.onPairingCode?.call(code);
  }

  @override
  void initState() {
    super.initState();
    widget.controller.start();
  }

  @override
  void dispose() {
    _address.dispose();
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _addManual() async {
    if (await widget.controller.addManual(_address.text)) _address.clear();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      appBar: AppBar(title: const Text('看板清單')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: TextField(
                key: const Key('viewerName'),
                controller: _name,
                decoration: const InputDecoration(
                  labelText: '名稱',
                  hintText: '抄錄時，看板端會看到這個名稱',
                  border: OutlineInputBorder(),
                ),
                onChanged: widget.onViewerNameChanged,
              ),
            ),
            if (widget.notice case final notice?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(notice),
              ),
            if (widget.pairingBoard case final board?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('pairingCode'),
                        controller: _code,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: '配對碼',
                          hintText: '「${board.name}」畫面上顯示的配對碼',
                          border: const OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _submitCode(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: _submitCode,
                      child: const Text('送出'),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: widget.onPairingCancel,
                      child: const Text('取消'),
                    ),
                  ],
                ),
              ),
            if (controller.searchError case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: controller.boards.isEmpty
                  ? const Center(child: Text('還沒有看板註冊'))
                  : ListView(
                      children: [
                        for (final board in controller.boards)
                          ListTile(
                            leading: const Icon(Icons.videocam_outlined),
                            title: Text(board.name),
                            subtitle: Text(
                              controller.isUnreachable(board)
                                  ? '${board.address}（連不上）'
                                  : board.address,
                            ),
                            // 手動加入的不會自己消失，要能移除。
                            trailing: controller.isManual(board)
                                ? IconButton(
                                    icon: const Icon(Icons.close),
                                    tooltip: '移除',
                                    onPressed: () =>
                                        controller.removeManual(board),
                                  )
                                : null,
                            onTap: () => widget.onWatch(board),
                          ),
                      ],
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('address'),
                      controller: _address,
                      enabled: !controller.probing,
                      decoration: InputDecoration(
                        labelText: '手動輸入位址',
                        hintText: '看板端畫面上顯示的位址',
                        border: const OutlineInputBorder(),
                        errorText: controller.manualError,
                        errorMaxLines: 2,
                      ),
                      onSubmitted: (_) => _addManual(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FilledButton(
                      onPressed: controller.probing ? null : _addManual,
                      child: const Text('加入'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
