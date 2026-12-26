/// Pure-Dart read-only touch-trim preview overlay for timeline surfaces.
///
/// Web-safe pure Flutter/Dart: consumes [TouchTrimPreviewController] with zero
/// document writes during drag preview, never alters `syncLock` toggle
/// behavior, renders read-only out-of-sync drift badges and structured refusal
/// codes verbatim, aligns with CapCut dark editing bay [EditingBayTokens], and
/// delegates single-op commit/cancel strictly to [TouchTrimPreviewController]
/// with `>= 48x48 dp` touch targets and zero modal popups.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class TouchTrimPreviewOverlay extends StatelessWidget {
  const TouchTrimPreviewOverlay({
    super.key,
    required this.controller,
    this.onCommitOperation,
  });

  final TouchTrimPreviewController controller;
  final ValueChanged<EditOperation>? onCommitOperation;

  static String _modeLabel(TouchTrimMode mode) => switch (mode) {
    TouchTrimMode.slip => 'Slip 滑移',
    TouchTrimMode.roll => 'Roll 滚动',
    TouchTrimMode.slide => 'Slide 滑动',
  };

  static String _formatDelta(Q delta) {
    final seconds = delta.d == BigInt.zero
        ? 0.0
        : delta.n.toDouble() / delta.d.toDouble();
    final sign = seconds >= 0 ? '+' : '';
    return '$sign${seconds.toStringAsFixed(2)}s';
  }

  static String _refusalHint(String code) => switch (code) {
    'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE' => '变速曲线片段需恒定速率方可修剪',
    'GESTURE_IN_PROGRESS' => '当前有其他触控手势进行中，已取消/阻止修剪',
    'TRACK_LOCKED' => '目标轨道已锁定，无法修剪',
    'FIELD_LOCKED' => '目标字段已锁定，无法修剪',
    'NOT_ADJACENT' => '相邻片段未紧邻，无法执行该修剪',
    'INVALID_TRIM_TARGET' => '修剪目标参数不完整',
    _ => '当前修剪操作被拒绝',
  };

  void _handleCommit() {
    final op = controller.commitTrimPreview();
    if (op != null) {
      onCommitOperation?.call(op);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snap = controller.snapshot;
        if (!snap.isPreviewing && snap.refusalCode == null) {
          return const SizedBox.shrink();
        }

        final isLegal = snap.isLegal;
        final int statusToken = snap.isPreviewing
            ? (isLegal ? EditingBayTokens.statusOk : EditingBayTokens.statusError)
            : EditingBayTokens.statusError;
        final Color statusColor = Color(statusToken);
        final String statusText = snap.isPreviewing
            ? (isLegal ? '预览合法' : '预览受阻')
            : '操作已拒';
        final IconData statusIcon = snap.isPreviewing
            ? (isLegal ? Icons.check_circle_outline : Icons.block_outlined)
            : Icons.error_outline;
        final badges = snap.outOfSyncBadgeLabels;

        return Material(
          key: const Key('touch-trim-preview-overlay'),
          color: const Color(EditingBayTokens.surface),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(color: statusColor),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: const Key('touch-trim-status-badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(color: statusColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          statusIcon,
                          size: EditingBayTokens.iconSize,
                          color: statusColor,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            statusText,
                            softWrap: true,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (snap.isPreviewing && snap.mode != null) ...[
                  Container(
                    key: const Key('touch-trim-mode-badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(EditingBayTokens.surfaceRaised),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(
                        color: const Color(EditingBayTokens.hairline),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isLegal
                              ? Icons.content_cut
                              : Icons.block_outlined,
                          size: EditingBayTokens.iconSize,
                          color: statusColor,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${_modeLabel(snap.mode!)} · ${isLegal ? '合法' : '受阻'}',
                            softWrap: true,
                            style: const TextStyle(
                              color: Color(EditingBayTokens.textPrimary),
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    key: const Key('touch-trim-delta-label'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(EditingBayTokens.surfaceRaised),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(
                        color: const Color(EditingBayTokens.hairline),
                      ),
                    ),
                    child: Text(
                      '位移 ${_formatDelta(snap.delta)}',
                      softWrap: true,
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                if (badges.isNotEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Wrap(
                      key: const Key('touch-trim-out-of-sync-badges'),
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < badges.length; i++)
                          Container(
                            key: Key('touch-trim-out-of-sync-badge-$i'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(EditingBayTokens.statusWarn)
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                              border: Border.all(
                                color: const Color(EditingBayTokens.statusWarn),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.sync_problem,
                                  size: EditingBayTokens.iconSize,
                                  color: Color(EditingBayTokens.statusWarn),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '失步 ${badges[i]}',
                                    softWrap: true,
                                    style: const TextStyle(
                                      color: Color(EditingBayTokens.statusWarn),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                if (snap.refusalCode != null)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: const Key('touch-trim-refusal-chip'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.statusError)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: const Color(EditingBayTokens.statusError),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: EditingBayTokens.iconSize,
                            color: Color(EditingBayTokens.statusError),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${snap.refusalCode!} · ${_refusalHint(snap.refusalCode!)}',
                              softWrap: true,
                              style: const TextStyle(
                                color: Color(EditingBayTokens.statusError),
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (snap.isPreviewing)
                  Semantics(
                    button: true,
                    enabled: isLegal,
                    child: FilledButton.icon(
                      key: const Key('touch-trim-commit-button'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        tapTargetSize: MaterialTapTargetSize.padded,
                        backgroundColor: const Color(EditingBayTokens.accent),
                        foregroundColor: const Color(EditingBayTokens.onAccent),
                        disabledBackgroundColor: const Color(
                          EditingBayTokens.disabled,
                        ),
                        disabledForegroundColor: const Color(
                          EditingBayTokens.textSecondary,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            EditingBayTokens.cardRadius,
                          ),
                        ),
                      ),
                      onPressed: isLegal ? _handleCommit : null,
                      icon: const Icon(
                        Icons.check,
                        size: EditingBayTokens.iconSize,
                      ),
                      label: const Text('应用修剪'),
                    ),
                  ),
                Semantics(
                  button: true,
                  enabled: true,
                  child: OutlinedButton.icon(
                    key: const Key('touch-trim-cancel-button'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      backgroundColor: const Color(
                        EditingBayTokens.surfaceRaised,
                      ),
                      foregroundColor: const Color(
                        EditingBayTokens.textPrimary,
                      ),
                      side: const BorderSide(
                        color: Color(EditingBayTokens.hairline),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                    ),
                    onPressed: () => controller.cancelTrimPreview(),
                    icon: const Icon(
                      Icons.close,
                      size: EditingBayTokens.iconSize,
                    ),
                    label: Text(snap.isPreviewing ? '取消' : '关闭'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
