/// Pure-Dart read-only touch-trim preview overlay for timeline surfaces.
///
/// Consumes [TouchTrimPreviewController] without importing `dart:io` or
/// `dart:ffi`. Performs zero document writes during drag preview, never alters
/// `syncLock` toggle behavior, renders read-only out-of-sync drift badges and
/// structured refusal codes verbatim, and delegates single-op commit/cancel
/// strictly to [TouchTrimPreviewController] with `>= 48x48 dp` touch targets.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';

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

        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final isLegal = snap.isLegal;
        final statusColor = snap.isPreviewing
            ? (isLegal ? scheme.primary : scheme.error)
            : scheme.error;
        final badges = snap.outOfSyncBadgeLabels;

        return Material(
          key: const Key('touch-trim-preview-overlay'),
          color: scheme.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: statusColor.withValues(alpha: 0.6)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (snap.isPreviewing && snap.mode != null) ...[
                  Container(
                    key: const Key('touch-trim-mode-badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isLegal
                              ? Icons.content_cut
                              : Icons.block_outlined,
                          size: 16,
                          color: statusColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_modeLabel(snap.mode!)} · ${isLegal ? '合法' : '受阻'}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    key: const Key('touch-trim-delta-label'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '位移 ${_formatDelta(snap.delta)}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (badges.isNotEmpty)
                  Wrap(
                    key: const Key('touch-trim-out-of-sync-badges'),
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < badges.length; i++)
                        Container(
                          key: Key('touch-trim-out-of-sync-badge-$i'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.tertiaryContainer,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: scheme.tertiary.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.sync_problem,
                                size: 14,
                                color: scheme.onTertiaryContainer,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '失步 ${badges[i]}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onTertiaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                if (snap.refusalCode != null)
                  Container(
                    key: const Key('touch-trim-refusal-chip'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: scheme.error.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 16,
                          color: scheme.onErrorContainer,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${snap.refusalCode!} · ${_refusalHint(snap.refusalCode!)}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (snap.isPreviewing)
                  FilledButton.icon(
                    key: const Key('touch-trim-commit-button'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: isLegal ? _handleCommit : null,
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('应用修剪'),
                  ),
                OutlinedButton.icon(
                  key: const Key('touch-trim-cancel-button'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: () => controller.cancelTrimPreview(),
                  icon: const Icon(Icons.close, size: 18),
                  label: Text(snap.isPreviewing ? '取消' : '关闭'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
