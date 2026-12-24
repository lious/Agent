import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';
import 'workbench_session.dart';

/// Archive export mode (mirrors store ArchiveExportMode without depending on
/// studio_store, which is not a runtime dependency of studio_editor_ui).
enum WorkbenchArchiveUiMode { originals, proxies, linked }

/// Cooperative cancellation signal shared between the panel and the host port.
final class WorkbenchArchiveCancelSignal {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

final class WorkbenchArchiveUiProgress {
  const WorkbenchArchiveUiProgress({
    required this.phase,
    required this.entriesCompleted,
    required this.entriesTotal,
    this.bytesProcessed = 0,
    this.bytesTotal = 0,
  });

  final String phase;
  final int entriesCompleted;
  final int entriesTotal;
  final int bytesProcessed;
  final int bytesTotal;

  double? get fraction =>
      entriesTotal <= 0 ? null : (entriesCompleted / entriesTotal).clamp(0, 1);
}

final class WorkbenchArchiveUiOutcome {
  const WorkbenchArchiveUiOutcome({
    required this.ok,
    this.outputPath,
    this.missingExternalRefs = const [],
    this.errorCode,
    this.errorDetail,
    this.deduplicatedCount = 0,
    this.projectJson,
  });

  final bool ok;
  final String? outputPath;
  final List<String> missingExternalRefs;
  final String? errorCode;
  final String? errorDetail;
  final int deduplicatedCount;

  /// Unpacked workbench project JSON (unpack only).
  final Map<String, dynamic>? projectJson;
}

/// Host-injected real archive service (e.g. backed by StreamingProjectArchive).
abstract interface class WorkbenchArchivePort {
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  });

  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  });
}

enum _ArchiveUiPhase { idle, running, cancelling, done, failed, cancelled }

/// In-page streaming archive panel (CapCut / 剪映 style): real pack / unpack
/// with inline progress, cancel, explicit missing / external asset list and a
/// fail-closed checksum mismatch message. Never opens a dialog and never
/// reports a partial archive as complete.
class StreamingArchivePanel extends StatefulWidget {
  const StreamingArchivePanel({
    super.key,
    required this.session,
    this.port,
    this.defaultArchivePath,
    this.defaultUnpackDirectory,
    this.onUnpacked,
  });

  final DesktopWorkbenchSession session;
  final WorkbenchArchivePort? port;
  final String? defaultArchivePath;
  final String? defaultUnpackDirectory;
  final void Function(WorkbenchArchiveUiOutcome outcome)? onUnpacked;

  @override
  State<StreamingArchivePanel> createState() => _StreamingArchivePanelState();
}

class _StreamingArchivePanelState extends State<StreamingArchivePanel> {
  late final TextEditingController _archivePath = TextEditingController(
    text: widget.defaultArchivePath ?? '',
  );
  late final TextEditingController _unpackDir = TextEditingController(
    text: widget.defaultUnpackDirectory ?? '',
  );
  WorkbenchArchiveUiMode _mode = WorkbenchArchiveUiMode.originals;
  _ArchiveUiPhase _phase = _ArchiveUiPhase.idle;
  WorkbenchArchiveUiProgress? _progress;
  WorkbenchArchiveUiOutcome? _outcome;
  WorkbenchArchiveCancelSignal? _signal;
  bool _unpacking = false;
  bool _expanded = false;

  @override
  void dispose() {
    _signal?.cancel();
    _archivePath.dispose();
    _unpackDir.dispose();
    super.dispose();
  }

  Future<void> _run({required bool unpack}) async {
    final port = widget.port;
    if (port == null || _phase == _ArchiveUiPhase.running) return;
    final signal = WorkbenchArchiveCancelSignal();
    setState(() {
      _signal = signal;
      _unpacking = unpack;
      _phase = _ArchiveUiPhase.running;
      _progress = null;
      _outcome = null;
    });
    void onProgress(WorkbenchArchiveUiProgress p) {
      if (!mounted || !identical(_signal, signal)) return;
      setState(() => _progress = p);
    }

    WorkbenchArchiveUiOutcome outcome;
    try {
      outcome = unpack
          ? await port.unpack(
              archivePath: _archivePath.text.trim(),
              destinationDirectory: _unpackDir.text.trim(),
              cancelSignal: signal,
              onProgress: onProgress,
            )
          : await port.pack(
              projectJson: widget.session.toProjectJson(),
              destinationPath: _archivePath.text.trim(),
              mode: _mode,
              cancelSignal: signal,
              onProgress: onProgress,
            );
    } catch (e) {
      outcome = WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: 'ARCHIVE_FAILED',
        errorDetail: '$e',
      );
    }
    if (!mounted) return;
    setState(() {
      _outcome = outcome;
      if (signal.isCancelled || outcome.errorCode == 'ARCHIVE_CANCELLED') {
        _phase = _ArchiveUiPhase.cancelled;
      } else {
        _phase = outcome.ok ? _ArchiveUiPhase.done : _ArchiveUiPhase.failed;
      }
    });
    if (unpack && outcome.ok && _phase == _ArchiveUiPhase.done) {
      widget.onUnpacked?.call(outcome);
    }
  }

  void _cancel() {
    final signal = _signal;
    if (signal == null || _phase != _ArchiveUiPhase.running) return;
    signal.cancel();
    setState(() => _phase = _ArchiveUiPhase.cancelling);
  }

  String _modeLabel(WorkbenchArchiveUiMode m) => switch (m) {
    WorkbenchArchiveUiMode.originals => '完整原件',
    WorkbenchArchiveUiMode.proxies => '代理',
    WorkbenchArchiveUiMode.linked => '仅链接',
  };

  String _failureText(WorkbenchArchiveUiOutcome o) {
    final code = o.errorCode ?? 'ARCHIVE_FAILED';
    final detail = o.errorDetail;
    final suffix = detail == null || detail.isEmpty ? '' : '（$detail）';
    return switch (code) {
      'ARCHIVE_CHECKSUM_MISMATCH' =>
        '归档校验失败：ARCHIVE_CHECKSUM_MISMATCH。包内文件已被篡改或损坏，已拒绝解包，未写入目标目录。',
      'ARCHIVE_MISSING_SOURCE' =>
        '归档失败：ARCHIVE_MISSING_SOURCE。存在缺失的源素材，未生成不完整的归档包。$suffix',
      'ARCHIVE_PATH_SYNC_FAILED' =>
        '归档失败：ARCHIVE_PATH_SYNC_FAILED。时间线路径未能同步为包内相对路径，已整体失败。',
      'ARCHIVE_PATH_TRAVERSAL' || 'ARCHIVE_UNSAFE_ENTRY' =>
        '归档失败：$code。检测到不安全的包内路径，已拒绝。',
      _ => '归档失败：$code$suffix',
    };
  }

  ButtonStyle get _touch => TextButton.styleFrom(
    minimumSize: const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final port = widget.port;
    final running =
        _phase == _ArchiveUiPhase.running ||
        _phase == _ArchiveUiPhase.cancelling;
    final outcome = _outcome;
    final progress = _progress;
    final offline = [
      for (final e in widget.session.media)
        if (e.offline) e.name,
      for (final c in widget.session.captionSidecars)
        if (c.offline) c.id,
    ];
    return Container(
      key: const Key('streaming-archive-panel'),
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('streaming-archive-toggle'),
              style: _touch,
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(
                _expanded ? Icons.expand_less : Icons.inventory_2_outlined,
                size: EditingBayTokens.iconSize,
              ),
              label: const Text('工程归档 / 解包'),
            ),
          ),
          if (_expanded) ...[
            if (port == null)
              const Text(
                '此平台未配置归档服务；不生成演示归档',
                key: Key('streaming-archive-unavailable'),
              ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final m in WorkbenchArchiveUiMode.values)
                  ChoiceChip(
                    key: Key('streaming-archive-mode-${m.name}'),
                    label: Text(_modeLabel(m)),
                    selected: _mode == m,
                    onSelected: running
                        ? null
                        : (_) => setState(() => _mode = m),
                  ),
              ],
            ),
            TextField(
              key: const Key('streaming-archive-path-field'),
              controller: _archivePath,
              enabled: !running,
              decoration: const InputDecoration(labelText: '归档包路径 (.zip)'),
            ),
            TextField(
              key: const Key('streaming-archive-unpack-dir-field'),
              controller: _unpackDir,
              enabled: !running,
              decoration: const InputDecoration(labelText: '解包到目录（新目录）'),
            ),
            if (offline.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '当前离线素材 ${offline.length} 个：${offline.join('、')}。完整原件模式将拒绝打包；仅链接模式会列入外部引用清单。',
                  key: const Key('streaming-archive-offline-warning'),
                  style: const TextStyle(
                    color: Color(EditingBayTokens.statusWarn),
                  ),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilledButton(
                  key: const Key('streaming-archive-pack'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                  ),
                  onPressed: port == null || running
                      ? null
                      : () => unawaited(_run(unpack: false)),
                  child: const Text('一键归档'),
                ),
                OutlinedButton(
                  key: const Key('streaming-archive-unpack'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                  ),
                  onPressed: port == null || running
                      ? null
                      : () => unawaited(_run(unpack: true)),
                  child: const Text('解包归档'),
                ),
                if (running)
                  TextButton(
                    key: const Key('streaming-archive-cancel'),
                    style: _touch,
                    onPressed: _phase == _ArchiveUiPhase.cancelling
                        ? null
                        : _cancel,
                    child: const Text('取消'),
                  ),
              ],
            ),
            if (running) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                key: const Key('streaming-archive-progress'),
                value: progress?.fraction,
              ),
              Text(
                _phase == _ArchiveUiPhase.cancelling
                    ? '正在取消并清理暂存…'
                    : '${_unpacking ? '解包中' : '打包中'}${progress == null ? '' : ' · ${progress.phase} ${progress.entriesCompleted}/${progress.entriesTotal}'}',
                key: const Key('streaming-archive-progress-text'),
              ),
            ],
            if (_phase == _ArchiveUiPhase.cancelled)
              const Text(
                '已取消归档；未生成半成品，暂存文件已清理。',
                key: Key('streaming-archive-cancelled'),
              ),
            if (_phase == _ArchiveUiPhase.failed && outcome != null)
              Text(
                _failureText(outcome),
                key: const Key('streaming-archive-error'),
                style: const TextStyle(
                  color: Color(EditingBayTokens.statusError),
                ),
              ),
            if (_phase == _ArchiveUiPhase.done && outcome != null) ...[
              Text(
                '${_unpacking ? '解包完成' : '归档完成'}：${outcome.outputPath ?? ''}'
                '${outcome.deduplicatedCount > 0 ? ' · 去重 ${outcome.deduplicatedCount} 项' : ''}',
                key: const Key('streaming-archive-result'),
                style: const TextStyle(
                  color: Color(EditingBayTokens.statusOk),
                ),
              ),
            ],
            if (outcome != null &&
                outcome.missingExternalRefs.isNotEmpty &&
                _phase != _ArchiveUiPhase.cancelled)
              Column(
                key: const Key('streaming-archive-missing-list'),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '缺件 / 外部引用清单（$outcome.missingExternalRefs.length）',
                    style: const TextStyle(
                      color: Color(EditingBayTokens.statusWarn),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final ref in outcome.missingExternalRefs)
                    Text('· $ref', key: Key('streaming-archive-missing-$ref')),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
