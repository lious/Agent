import 'dart:async';

import 'package:flutter/services.dart';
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

  /// Deterministic, timestamp-free archive summary for cross-device handoff
  /// and troubleshooting. Never claims partial completion, cloud sync, or
  /// six-platform verification.
  static String buildDeterministicSummaryText({
    required WorkbenchArchiveUiMode mode,
    required String archivePath,
    required String unpackDirectory,
    required int offlineCount,
    required String phase,
    WorkbenchArchiveUiOutcome? outcome,
  }) {
    final sortedMissing = outcome == null
        ? const <String>[]
        : (List<String>.of(outcome.missingExternalRefs)..sort());
    final lines = <String>[
      'Studio Streaming Archive Summary',
      'mode=${mode.name}',
      'phase=$phase',
      'archivePath=${archivePath.trim().isEmpty ? '(unset)' : archivePath.trim()}',
      'unpackDirectory=${unpackDirectory.trim().isEmpty ? '(unset)' : unpackDirectory.trim()}',
      'offlineCount=$offlineCount',
      if (outcome != null) ...[
        'ok=${outcome.ok}',
        if (outcome.outputPath != null && outcome.outputPath!.isNotEmpty)
          'outputPath=${outcome.outputPath}',
        'deduplicatedCount=${outcome.deduplicatedCount}',
        if (outcome.errorCode != null && outcome.errorCode!.isNotEmpty)
          'errorCode=${outcome.errorCode}',
        'missingExternalRefs(${sortedMissing.length}): ${sortedMissing.isEmpty ? 'none' : sortedMissing.join(', ')}',
      ],
      'honesty: partialArchiveReportedComplete=false; cloudSyncClaimed=false; sixPlatformVerified=false',
    ];
    return lines.join('\n');
  }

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
  bool _copied = false;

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
      _copied = false;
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
    setState(() {
      _phase = _ArchiveUiPhase.cancelling;
      _copied = false;
    });
  }

  Future<void> _copySummary(int offlineCount) async {
    final summary = StreamingArchivePanel.buildDeterministicSummaryText(
      mode: _mode,
      archivePath: _archivePath.text,
      unpackDirectory: _unpackDir.text,
      offlineCount: offlineCount,
      phase: _phase.name,
      outcome: _outcome,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  String _modeLabel(WorkbenchArchiveUiMode m) => switch (m) {
    WorkbenchArchiveUiMode.originals => '完整原件',
    WorkbenchArchiveUiMode.proxies => '代理',
    WorkbenchArchiveUiMode.linked => '仅链接',
  };

  String _modeHint(WorkbenchArchiveUiMode m) => switch (m) {
    WorkbenchArchiveUiMode.originals =>
      '完整原件模式：打包工程与全部本地源素材；存在离线素材时 fail-closed 拒绝打包。',
    WorkbenchArchiveUiMode.proxies =>
      '代理模式：打包工程与轻量代理素材，适合移动端或低带宽跨设备接力。',
    WorkbenchArchiveUiMode.linked =>
      '仅链接模式：仅打包工程并将外部/离线素材列入缺件清单，不复制源媒体。',
  };

  String _phaseBadgeLabel(int offlineCount) => switch (_phase) {
    _ArchiveUiPhase.idle =>
      offlineCount > 0
          ? '${_modeLabel(_mode)} · 离线 $offlineCount'
          : '${_modeLabel(_mode)} · 待命',
    _ArchiveUiPhase.running => _unpacking ? '解包中' : '打包中',
    _ArchiveUiPhase.cancelling => '正在取消',
    _ArchiveUiPhase.done => _unpacking ? '解包完成' : '归档完成',
    _ArchiveUiPhase.failed => '归档失败',
    _ArchiveUiPhase.cancelled => '已取消',
  };

  int _phaseBadgeColor(int offlineCount) => switch (_phase) {
    _ArchiveUiPhase.idle =>
      offlineCount > 0
          ? EditingBayTokens.statusWarn
          : EditingBayTokens.statusInfo,
    _ArchiveUiPhase.running || _ArchiveUiPhase.cancelling =>
      EditingBayTokens.statusInfo,
    _ArchiveUiPhase.done => EditingBayTokens.statusOk,
    _ArchiveUiPhase.failed => EditingBayTokens.statusError,
    _ArchiveUiPhase.cancelled => EditingBayTokens.textSecondary,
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

  Widget _semanticCard({
    required int borderColor,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        border: Border.all(color: Color(borderColor)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: child,
    );
  }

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
    final badgeColor = _phaseBadgeColor(offline.length);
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
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const Key('streaming-archive-toggle'),
                style: _touch,
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(
                  _expanded ? Icons.expand_less : Icons.inventory_2_outlined,
                  size: EditingBayTokens.iconSize,
                ),
                label: const Text('工程归档 / 解包'),
              ),
              Container(
                key: const Key('streaming-archive-status-badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surface),
                  border: Border.all(color: Color(badgeColor)),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Text(
                  _phaseBadgeLabel(offline.length),
                  style: TextStyle(
                    color: Color(badgeColor),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          if (_expanded) ...[
            if (port == null)
              _semanticCard(
                borderColor: EditingBayTokens.hairline,
                child: const Text(
                  '此平台未配置归档服务；不生成演示归档',
                  key: Key('streaming-archive-unavailable'),
                ),
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final m in WorkbenchArchiveUiMode.values)
                  OutlinedButton(
                    key: Key('streaming-archive-mode-${m.name}'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                      backgroundColor: _mode == m
                          ? const Color(EditingBayTokens.accent)
                          : const Color(EditingBayTokens.surface),
                      foregroundColor: _mode == m
                          ? const Color(EditingBayTokens.onAccent)
                          : const Color(EditingBayTokens.textPrimary),
                      side: BorderSide(
                        color: _mode == m
                            ? const Color(EditingBayTokens.accent)
                            : const Color(EditingBayTokens.hairline),
                      ),
                    ),
                    onPressed: running
                        ? null
                        : () => setState(() {
                            _mode = m;
                            _copied = false;
                          }),
                    child: Text(_modeLabel(m)),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _modeHint(_mode),
                key: const Key('streaming-archive-mode-hint'),
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 12,
                ),
              ),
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
              _semanticCard(
                borderColor: EditingBayTokens.statusWarn,
                child: Text(
                  '当前离线素材 ${offline.length} 个：${offline.join('、')}。完整原件模式将拒绝打包；仅链接模式会列入外部引用清单。',
                  key: const Key('streaming-archive-offline-warning'),
                  style: const TextStyle(
                    color: Color(EditingBayTokens.statusWarn),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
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
                OutlinedButton.icon(
                  key: const Key('streaming-archive-copy-summary'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                  ),
                  onPressed: () => unawaited(_copySummary(offline.length)),
                  icon: const Icon(
                    Icons.copy_all_outlined,
                    size: EditingBayTokens.iconSize,
                  ),
                  label: const Text('复制归档摘要'),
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
                if (_copied)
                  Container(
                    key: const Key('streaming-archive-copied-badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(EditingBayTokens.surface),
                      border: Border.all(
                        color: const Color(EditingBayTokens.statusOk),
                      ),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                    child: const Text(
                      '已复制归档摘要',
                      style: TextStyle(
                        color: Color(EditingBayTokens.statusOk),
                        fontSize: 12,
                      ),
                    ),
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
              _semanticCard(
                borderColor: EditingBayTokens.hairline,
                child: const Text(
                  '已取消归档；未生成半成品，暂存文件已清理。',
                  key: Key('streaming-archive-cancelled'),
                ),
              ),
            if (_phase == _ArchiveUiPhase.failed && outcome != null)
              _semanticCard(
                borderColor: EditingBayTokens.statusError,
                child: Text(
                  _failureText(outcome),
                  key: const Key('streaming-archive-error'),
                  style: const TextStyle(
                    color: Color(EditingBayTokens.statusError),
                  ),
                ),
              ),
            if (_phase == _ArchiveUiPhase.done && outcome != null)
              _semanticCard(
                borderColor: EditingBayTokens.statusOk,
                child: Text(
                  '${_unpacking ? '解包完成' : '归档完成'}：${outcome.outputPath ?? ''}'
                  '${outcome.deduplicatedCount > 0 ? ' · 去重 ${outcome.deduplicatedCount} 项' : ''}',
                  key: const Key('streaming-archive-result'),
                  style: const TextStyle(
                    color: Color(EditingBayTokens.statusOk),
                  ),
                ),
              ),
            if (outcome != null &&
                outcome.missingExternalRefs.isNotEmpty &&
                _phase != _ArchiveUiPhase.cancelled)
              _semanticCard(
                borderColor: EditingBayTokens.statusWarn,
                child: Column(
                  key: const Key('streaming-archive-missing-list'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '缺件 / 外部引用清单（${outcome.missingExternalRefs.length}）',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.statusWarn),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    for (final ref in outcome.missingExternalRefs)
                      Text('· $ref', key: Key('streaming-archive-missing-$ref')),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
