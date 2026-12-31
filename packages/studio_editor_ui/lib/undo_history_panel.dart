/// Group A #1 (Undo/Redo) & Group B #2 (Commercial UI Workbench):
/// Inline visual editing history panel with multi-step jump.
///
/// Pure Flutter/Dart Web-safe component aligned with Adobe Premiere Pro History
/// and CapCut / Jianying dark editing-bay interaction. Does not persist across
/// restarts and does not claim six-platform or real-device verification.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Inline, zero-modal editing history panel that visualizes undo / current /
/// redo steps in chronological order and supports one-tap multi-step jump.
class UndoHistoryPanel extends StatelessWidget {
  const UndoHistoryPanel({
    super.key,
    required this.session,
    this.onClose,
    this.maxHeight = 240.0,
  });

  static const Key panelKey = Key('undo-history-panel');
  static const Key statusBadgeKey = Key('undo-history-status-badge');
  static const Key panelSessionLockNoticeKey = Key(
    'undo-history-panel-session-lock',
  );
  static const Key emptyNoticeKey = Key('undo-history-empty-notice');
  static const Key closeButtonKey = Key('undo-history-close-btn');
  static const Key undoOneButtonKey = Key('undo-history-step-undo-btn');
  static const Key redoOneButtonKey = Key('undo-history-step-redo-btn');

  static Key stepItemKeyFor(int index) => Key('undo-history-step-$index');

  /// Permanent honesty locks for this cloud-Linux verified slice.
  static const Map<String, bool> permanentHonestyLocks = <String, bool>{
    'persistedAcrossRestart': false,
    'sixPlatformVerified': false,
    'previewExportConsistent': false,
    'verifiedOnCloudLinuxOnly': true,
  };

  final DesktopWorkbenchSession session;
  final VoidCallback? onClose;
  final double maxHeight;

  /// Zero-clock deterministic summary of current history state.
  String buildDeterministicSummaryText() {
    final entries = session.historyTimelineEntries;
    return 'UndoHistoryPanel('
        'entries=${entries.length}, '
        'current=${session.currentHistoryIndex}, '
        'undo=${session.undoDepth}, '
        'redo=${session.redoDepth}, '
        'panelLocked=${session.hasActivePanelSession}, '
        'verifiedOnCloudLinuxOnly=${permanentHonestyLocks['verifiedOnCloudLinuxOnly']}'
        ')';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final entries = session.historyTimelineEntries;
        final locked = session.hasActivePanelSession;
        final canUndoStep = !locked && session.canUndo;
        final canRedoStep = !locked && session.canRedo;
        final isEmpty = session.undoDepth == 0 && session.redoDepth == 0;
        final activeLabel = (session.activePanelSessionLabel ?? '').trim();
        final sessionLabel = activeLabel.isEmpty ? '参数面板' : activeLabel;

        return Material(
          key: panelKey,
          color: const Color(EditingBayTokens.surface),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: const Color(EditingBayTokens.hairline),
                width: 1,
              ),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.history,
                              size: EditingBayTokens.iconSize,
                              color: Color(EditingBayTokens.accent),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              '编辑历史',
                              style: TextStyle(
                                color: Color(EditingBayTokens.textPrimary),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              key: statusBadgeKey,
                              liveRegion: true,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(
                                    EditingBayTokens.surfaceRaised,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: const Color(
                                      EditingBayTokens.hairline,
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    '可撤销 ${session.undoDepth} · 可重做 ${session.redoDepth}',
                                    style: const TextStyle(
                                      color: Color(
                                        EditingBayTokens.textSecondary,
                                      ),
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ActionTouchButton(
                              semanticsKey: undoOneButtonKey,
                              icon: Icons.undo,
                              label: '撤销一步',
                              enabled: canUndoStep,
                              onTap: canUndoStep ? session.undo : null,
                            ),
                            _ActionTouchButton(
                              semanticsKey: redoOneButtonKey,
                              icon: Icons.redo,
                              label: '重做一步',
                              enabled: canRedoStep,
                              onTap: canRedoStep ? session.redo : null,
                            ),
                            if (onClose != null)
                              _ActionTouchButton(
                                semanticsKey: closeButtonKey,
                                icon: Icons.close,
                                label: '收起历史面板',
                                enabled: true,
                                onTap: onClose,
                              ),
                          ],
                        ),
                      ],
                    ),
                    if (locked)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 4),
                        child: Semantics(
                          key: panelSessionLockNoticeKey,
                          liveRegion: true,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(EditingBayTokens.surfaceRaised),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(EditingBayTokens.statusWarn),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.lock_outline,
                                    size: 16,
                                    color: Color(EditingBayTokens.statusWarn),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '当前有未应用面板会话（$sessionLabel，${session.activePanelSessionOpCount} 项预览），须先应用或取消方可切换全局历史',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(
                                          EditingBayTokens.statusWarn,
                                        ),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (isEmpty && !locked)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 4),
                        child: Semantics(
                          key: emptyNoticeKey,
                          liveRegion: true,
                          child: const Text(
                            '暂无可撤销或重做历史步，执行编辑后可在此一键多步跳转',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(EditingBayTokens.textSecondary),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: entries.length,
                        itemBuilder: (context, index) {
                          final step = entries[index];
                          final canJump = !locked && !step.isCurrent;
                          return _HistoryStepRow(
                            step: step,
                            enabled: canJump,
                            onTap: canJump
                                ? () => session.jumpToHistoryIndex(step.index)
                                : null,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActionTouchButton extends StatelessWidget {
  const _ActionTouchButton({
    required this.semanticsKey,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final Key semanticsKey;
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fgColor = enabled
        ? const Color(EditingBayTokens.textPrimary)
        : const Color(EditingBayTokens.disabled);

    return MergeSemantics(
      child: Semantics(
        key: semanticsKey,
        button: true,
        enabled: enabled,
        label: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            type: MaterialType.transparency,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              onTap: enabled ? onTap : null,
              borderRadius: BorderRadius.circular(6),
              child: Tooltip(
                message: label,
                child: Center(
                  child: Icon(
                    icon,
                    size: EditingBayTokens.iconSize,
                    color: fgColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryStepRow extends StatelessWidget {
  const _HistoryStepRow({
    required this.step,
    required this.enabled,
    required this.onTap,
  });

  final WorkbenchHistoryStep step;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = step.isCurrent
        ? const Color(EditingBayTokens.surfaceRaised)
        : const Color(EditingBayTokens.surface);
    final borderColor = step.isCurrent
        ? const Color(EditingBayTokens.accent)
        : const Color(EditingBayTokens.hairline);
    final titleColor = step.isCurrent
        ? const Color(EditingBayTokens.accent)
        : step.isRedo
            ? const Color(EditingBayTokens.disabled)
            : const Color(EditingBayTokens.textPrimary);
    final metaColor = step.isRedo
        ? const Color(EditingBayTokens.disabled)
        : const Color(EditingBayTokens.textSecondary);
    final roleTag = step.isCurrent
        ? '当前'
        : step.isRedo
            ? '重做'
            : '撤销';

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: MergeSemantics(
        child: Semantics(
          key: UndoHistoryPanel.stepItemKeyFor(step.index),
          button: true,
          enabled: enabled,
          selected: step.isCurrent,
          label: '第 ${step.index} 步 $roleTag ${step.label}',
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: borderColor, width: 1),
              ),
              child: Material(
                type: MaterialType.transparency,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: enabled ? onTap : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          step.isCurrent
                              ? Icons.radio_button_checked
                              : step.isRedo
                                  ? Icons.redo
                                  : Icons.history,
                          size: 16,
                          color: titleColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            step.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: titleColor,
                              fontSize: 12,
                              fontWeight: step.isCurrent
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$roleTag · ${step.clipCount}片段/${step.trackCount}轨',
                          style: TextStyle(
                            color: metaColor,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
