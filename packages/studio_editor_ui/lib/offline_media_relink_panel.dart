import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'workbench_editing_bay_theme.dart';
import 'workbench_session.dart';

/// Lists files inside a directory (host injected; UI stays free of dart:io).
typedef DirectoryFileLister = Future<List<String>> Function(String directory);

/// In-page offline media panel (CapCut / 剪映 style): marks offline media,
/// offers single 重新链接, 批量同目录重链 and 替换素材, all inline (no dialogs).
class OfflineMediaRelinkPanel extends StatefulWidget {
  const OfflineMediaRelinkPanel({
    super.key,
    required this.session,
    this.probe,
    this.listDirectoryFiles,
  });

  final DesktopWorkbenchSession session;
  final MediaProbe? probe;
  final DirectoryFileLister? listDirectoryFiles;

  @override
  State<OfflineMediaRelinkPanel> createState() =>
      _OfflineMediaRelinkPanelState();
}

enum _PathAction { relink, replace, batchDirectory }

class _OfflineMediaRelinkPanelState extends State<OfflineMediaRelinkPanel> {
  final _input = TextEditingController();
  _PathAction? _action;
  String? _targetId;
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _open(_PathAction action, [String? id]) {
    setState(() {
      _action = action;
      _targetId = id;
      _message = null;
      _input.clear();
    });
  }

  void _cancel() {
    setState(() {
      _action = null;
      _targetId = null;
    });
  }

  String _describe(Object e) {
    final text = e.toString();
    if (text.contains('RELINK_IDENTITY_MISMATCH')) {
      return '重新链接失败：所选文件与原素材不一致（哈希 / 类型 / 时长），素材仍为离线。';
    }
    if (text.contains('REPLACE_TYPE_MISMATCH')) {
      return '替换失败：素材类型不一致，时间线未改动。';
    }
    if (text.contains('REPLACE_SOURCE_TOO_SHORT')) {
      return '替换失败：新素材时长不足，会破坏时间线上的片段，时间线未改动。';
    }
    if (text.contains('REPLACE_SOURCE_OFFLINE')) {
      return '替换失败：所选文件不可用。';
    }
    return '操作失败：$text';
  }

  Future<void> _confirm() async {
    final action = _action;
    final value = _input.text.trim();
    final probe = widget.probe;
    if (action == null || value.isEmpty || probe == null || _busy) return;
    final session = widget.session;
    final draft = session.boundDraftId;
    setState(() => _busy = true);
    String message = '';
    try {
      switch (action) {
        case _PathAction.relink:
          final old = session.media.firstWhere((e) => e.id == _targetId);
          final candidate = await probe(value);
          if (session.boundDraftId != draft) {
            message = '草稿已切换，本次操作已取消';
            return;
          }
          session.relinkMedia(old.id, candidate);
          message = '已重新链接 ${old.name}';
        case _PathAction.replace:
          final old = session.media.firstWhere((e) => e.id == _targetId);
          final candidate = await probe(value);
          if (session.boundDraftId != draft) {
            message = '草稿已切换，本次操作已取消';
            return;
          }
          session.replaceMedia(old.id, candidate);
          message = '已替换 ${old.name}，时间线片段位置与结构保持不变';
        case _PathAction.batchDirectory:
          final lister = widget.listDirectoryFiles;
          if (lister == null) {
            message = '此平台未配置目录浏览适配器；无法批量重链';
            break;
          }
          final files = await lister(value);
          if (session.boundDraftId != draft) {
            message = '草稿已切换，本次操作已取消';
            return;
          }
          final report = await session.batchRelinkOfflineMedia(
            candidatePaths: files,
            probe: probe,
          );
          message =
              '批量重链完成：成功 ${report.relinkedIds.length} 个，仍离线 ${report.unresolvedIds.length} 个';
      }
      _action = null;
      _targetId = null;
    } catch (e) {
      message = _describe(e);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = message;
        });
      }
    }
  }

  ButtonStyle get _touch => TextButton.styleFrom(
    minimumSize: const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) {
      final offline = [
        for (final e in widget.session.media)
          if (e.offline) e,
      ];
      final offlineCaptions = [
        for (final c in widget.session.captionSidecars)
          if (c.offline) c,
      ];
      if (offline.isEmpty && offlineCaptions.isEmpty) {
        return const SizedBox.shrink();
      }
      final action = _action;
      final targetName = _targetId == null
          ? ''
          : widget.session.media
                .where((e) => e.id == _targetId)
                .map((e) => e.name)
                .join();
      return Container(
        key: const Key('offline-relink-panel'),
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(EditingBayTokens.surfaceRaised),
          border: Border.all(color: const Color(EditingBayTokens.statusError)),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '离线素材 ${offline.length + offlineCaptions.length} 个 · 请重新链接或替换',
              key: const Key('offline-relink-title'),
              style: const TextStyle(
                color: Color(EditingBayTokens.statusError),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (widget.probe == null)
              const Text('此平台未配置媒体文件适配器；不伪造重连'),
            for (final e in offline)
              Wrap(
                key: Key('offline-relink-row-${e.id}'),
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  const Icon(
                    Icons.link_off,
                    size: 16,
                    color: Color(EditingBayTokens.statusError),
                  ),
                  Text(
                    '离线 · ${e.name}',
                    style: const TextStyle(
                      color: Color(EditingBayTokens.statusError),
                    ),
                  ),
                  TextButton(
                    key: Key('offline-relink-${e.id}'),
                    style: _touch,
                    onPressed: _busy || widget.probe == null
                        ? null
                        : () => _open(_PathAction.relink, e.id),
                    child: const Text('重新链接'),
                  ),
                  TextButton(
                    key: Key('offline-replace-${e.id}'),
                    style: _touch,
                    onPressed: _busy || widget.probe == null
                        ? null
                        : () => _open(_PathAction.replace, e.id),
                    child: const Text('替换素材'),
                  ),
                ],
              ),
            for (final c in offlineCaptions)
              Text(
                '离线字幕 · ${c.id}',
                key: Key('offline-caption-${c.id}'),
                style: const TextStyle(
                  color: Color(EditingBayTokens.statusError),
                ),
              ),
            if (offline.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('offline-batch-relink'),
                  style: _touch,
                  onPressed:
                      _busy ||
                          widget.probe == null ||
                          widget.listDirectoryFiles == null
                      ? null
                      : () => _open(_PathAction.batchDirectory),
                  child: const Text('批量同目录重链'),
                ),
              ),
            if (action != null)
              Container(
                key: const Key('offline-relink-inline-input'),
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(switch (action) {
                      _PathAction.relink => '重新链接 $targetName',
                      _PathAction.replace => '替换素材 $targetName',
                      _PathAction.batchDirectory => '批量同目录重链：输入素材所在目录',
                    }),
                    TextField(
                      key: const Key('offline-relink-path-field'),
                      controller: _input,
                      decoration: InputDecoration(
                        labelText: action == _PathAction.batchDirectory
                            ? '目录路径'
                            : '本地文件路径 / 适配器 URI',
                      ),
                      onSubmitted: (_) => _confirm(),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      children: [
                        TextButton(
                          key: const Key('offline-relink-cancel'),
                          style: _touch,
                          onPressed: _busy ? null : _cancel,
                          child: const Text('取消'),
                        ),
                        FilledButton(
                          key: const Key('offline-relink-confirm'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                          ),
                          onPressed: _busy ? null : _confirm,
                          child: const Text('确认'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            if (_message != null)
              Text(
                _message!,
                key: const Key('offline-relink-message'),
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
          ],
        ),
      );
    },
  );
}
