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
import 'package:studio_editor_ui/multidevice_4panels_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class TouchTrimPreviewOverlay extends StatelessWidget {
  const TouchTrimPreviewOverlay({
    super.key,
    required this.controller,
    this.onCommitOperation,
  });

  final TouchTrimPreviewController controller;
  final ValueChanged<EditOperation>? onCommitOperation;



  static String _formatDelta(Q delta) {
    final seconds = delta.d == BigInt.zero
        ? 0.0
        : delta.n.toDouble() / delta.d.toDouble();
    final sign = seconds >= 0 ? '+' : '';
    return '$sign${seconds.toStringAsFixed(2)}s';
  }



  void _handleCommit() {
    final op = controller.commitTrimPreview();
    if (op != null) {
      onCommitOperation?.call(op);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = Multidevice4PanelsI18n.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snap = controller.snapshot;
        if (!snap.isPreviewing && snap.refusalCode == null) {
          return const SizedBox.shrink();
        }

        final isLegal = snap.isLegal;
        final int statusToken = snap.isPreviewing
            ? (isLegal ? palette.statusOk : palette.statusError)
            : palette.statusError;
        final Color statusColor = Color(statusToken);
        final String statusText = i18n.touchTrimStatusText(
          isPreviewing: snap.isPreviewing,
          isLegal: isLegal,
        );
        final IconData statusIcon = snap.isPreviewing
            ? (isLegal ? Icons.check_circle_outline : Icons.block_outlined)
            : Icons.error_outline;
        final badges = snap.outOfSyncBadgeLabels;

        return Material(
          key: const Key('touch-trim-preview-overlay'),
          color: Color(palette.surface),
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
                      color: Color(palette.surfaceRaised),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(
                        color: Color(palette.hairline),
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
                            '${i18n.touchTrimModeLabel(snap.mode!)} · ${i18n.touchTrimLegalFlag(isLegal)}',
                            softWrap: true,
                            style: TextStyle(
                              color: Color(palette.textPrimary),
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
                      color: Color(palette.surfaceRaised),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(
                        color: Color(palette.hairline),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          i18n.touchTrimDeltaPrefix,
                          softWrap: true,
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Directionality(
                          key: const Key('x52_touch_trim_technical_ltr'),
                          textDirection: TextDirection.ltr,
                          child: Text(
                            _formatDelta(snap.delta),
                            softWrap: true,
                            style: TextStyle(
                              color: Color(palette.textPrimary),
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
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
                              color: Color(palette.statusWarn)
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                              border: Border.all(
                                color: Color(palette.statusWarn),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.sync_problem,
                                  size: EditingBayTokens.iconSize,
                                  color: Color(palette.statusWarn),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    i18n.touchTrimOutOfSync(badges[i]),
                                    softWrap: true,
                                    style: TextStyle(
                                      color: Color(palette.statusWarn),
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
                        color: Color(palette.statusError)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: Color(palette.statusError),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: EditingBayTokens.iconSize,
                            color: Color(palette.statusError),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${snap.refusalCode!} · ${i18n.touchTrimRefusalHint(snap.refusalCode!)}',
                              softWrap: true,
                              style: TextStyle(
                                color: Color(palette.statusError),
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
                        backgroundColor: Color(palette.accent),
                        foregroundColor: Color(palette.onAccent),
                        disabledBackgroundColor: Color(
                          palette.disabled,
                        ),
                        disabledForegroundColor: Color(
                          palette.textSecondary,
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
                      label: Text(i18n.touchTrimApply),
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
                      backgroundColor: Color(
                        palette.surfaceRaised,
                      ),
                      foregroundColor: Color(
                        palette.textPrimary,
                      ),
                      side: BorderSide(
                        color: Color(palette.hairline),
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
                    label: Text(i18n.touchTrimDismiss(snap.isPreviewing)),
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
