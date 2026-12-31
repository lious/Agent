/// Group A #1 (Undo/Redo) & Group B #2 (Commercial UI Workbench):
/// Inline visual editing history panel with multi-step jump.
///
/// Pure Flutter/Dart Web-safe component aligned with Adobe Premiere Pro History
/// and CapCut / Jianying editing-bay interaction. Supports 5 locales, RTL, and
/// M47 dynamic skinning. Does not persist across restarts and does not claim
/// six-platform or real-device verification.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

const WorkbenchOpsCatalog _opsCatalog = WorkbenchOpsCatalog();

final RegExp _undoStepPattern = RegExp(
  r'^撤销步 #(\d+)（(\d+) 片段 / (\d+) 轨道）$',
);
final RegExp _redoStepPattern = RegExp(
  r'^重做步 #(\d+)（(\d+) 片段 / (\d+) 轨道）$',
);
final RegExp _redoActionPattern = RegExp(
  r'^重做：(.+)（(\d+) 片段 / (\d+) 轨道）$',
);
final RegExp _actionCountsPattern = RegExp(
  r'^(.+)（(\d+) 片段 / (\d+) 轨道）$',
);

String _localizeHistoryStepLabel(
  StudioUiLocale locale,
  WorkbenchHistoryStep step,
) {
  if (locale == StudioUiLocale.zhHans) {
    return step.label;
  }
  if (step.label == '当前状态') {
    return _opsCatalog.text(locale, WorkbenchOpsKey.historyCurrentState);
  }
  final undoMatch = _undoStepPattern.firstMatch(step.label);
  if (undoMatch != null) {
    final counts = _opsCatalog.text(locale, WorkbenchOpsKey.historyCounts, {
      'clips': undoMatch.group(2)!,
      'tracks': undoMatch.group(3)!,
    });
    return _opsCatalog.text(locale, WorkbenchOpsKey.historyUndoStepLabel, {
      'num': undoMatch.group(1)!,
      'counts': counts,
    });
  }
  final redoMatch = _redoStepPattern.firstMatch(step.label);
  if (redoMatch != null) {
    final counts = _opsCatalog.text(locale, WorkbenchOpsKey.historyCounts, {
      'clips': redoMatch.group(2)!,
      'tracks': redoMatch.group(3)!,
    });
    return _opsCatalog.text(locale, WorkbenchOpsKey.historyRedoStepLabel, {
      'num': redoMatch.group(1)!,
      'counts': counts,
    });
  }
  final redoActionMatch = _redoActionPattern.firstMatch(step.label);
  if (redoActionMatch != null) {
    final rawAction = redoActionMatch.group(1)!;
    final fixedKey = WorkbenchOpsCatalog.fixedTextKeys[rawAction];
    final action = fixedKey != null
        ? _opsCatalog.text(locale, fixedKey)
        : rawAction;
    final counts = _opsCatalog.text(locale, WorkbenchOpsKey.historyCounts, {
      'clips': redoActionMatch.group(2)!,
      'tracks': redoActionMatch.group(3)!,
    });
    return _opsCatalog.text(locale, WorkbenchOpsKey.historyRedoActionLabel, {
      'action': action,
      'counts': counts,
    });
  }
  if (!step.isCurrent) {
    final actionMatch = _actionCountsPattern.firstMatch(step.label);
    if (actionMatch != null) {
      final rawAction = actionMatch.group(1)!;
      final fixedKey = WorkbenchOpsCatalog.fixedTextKeys[rawAction];
      final action = fixedKey != null
          ? _opsCatalog.text(locale, fixedKey)
          : rawAction;
      final counts = _opsCatalog.text(locale, WorkbenchOpsKey.historyCounts, {
        'clips': actionMatch.group(2)!,
        'tracks': actionMatch.group(3)!,
      });
      return _opsCatalog.text(locale, WorkbenchOpsKey.historyActionCountsLabel, {
        'action': action,
        'counts': counts,
      });
    }
  }
  return step.label;
}

Widget _buildOpsText({
  required StudioUiLocale locale,
  required bool isRtl,
  required WorkbenchOpsKey key,
  Map<String, Object> args = const {},
  Set<String> ltrArgs = const {},
  TextStyle? style,
  int? maxLines,
  TextOverflow? overflow,
}) {
  if (!isRtl || ltrArgs.isEmpty || locale == StudioUiLocale.zhHans) {
    return Text(
      _opsCatalog.text(locale, key, args),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
  final segs = _opsCatalog.segments(locale, key, args);
  return Text.rich(
    TextSpan(
      style: style,
      children: [
        for (final seg in segs)
          if (seg.argName != null && ltrArgs.contains(seg.argName))
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(seg.text, style: style),
              ),
            )
          else
            TextSpan(text: seg.text),
      ],
    ),
    maxLines: maxLines,
    overflow: overflow,
  );
}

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
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[session, store]),
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        final isRtl = direction == TextDirection.rtl;
        final entries = session.historyTimelineEntries;
        final locked = session.hasActivePanelSession;
        final canUndoStep = !locked && session.canUndo;
        final canRedoStep = !locked && session.canRedo;
        final isEmpty = session.undoDepth == 0 && session.redoDepth == 0;
        final activeLabel = (session.activePanelSessionLabel ?? '').trim();
        final sessionLabel = activeLabel.isEmpty
            ? _opsCatalog.text(locale, WorkbenchOpsKey.historyDefaultSessionName)
            : activeLabel;

        return Directionality(
          textDirection: direction,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: Color(palette.textPrimary)),
            child: IconTheme.merge(
              data: IconThemeData(color: Color(palette.textPrimary)),
              child: Material(
                key: panelKey,
                color: Color(palette.surface),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                clipBehavior: Clip.antiAlias,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Color(palette.hairline),
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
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
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Icon(
                                    Icons.history,
                                    size: EditingBayTokens.iconSize,
                                    color: Color(palette.accent),
                                  ),
                                  Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.historyTitle,
                                    ),
                                    style: TextStyle(
                                      color: Color(palette.textPrimary),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Semantics(
                                    key: statusBadgeKey,
                                    liveRegion: true,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Color(palette.surfaceRaised),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: Color(palette.hairline),
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        child: _buildOpsText(
                                          locale: locale,
                                          isRtl: isRtl,
                                          key: WorkbenchOpsKey.historyStatus,
                                          args: {
                                            'undo': session.undoDepth,
                                            'redo': session.redoDepth,
                                          },
                                          ltrArgs: const {'undo', 'redo'},
                                          style: TextStyle(
                                            color: Color(palette.textSecondary),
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
                                    mirrorInRtl: isRtl,
                                    label: _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.historyUndoOne,
                                    ),
                                    palette: palette,
                                    enabled: canUndoStep,
                                    onTap: canUndoStep ? session.undo : null,
                                  ),
                                  _ActionTouchButton(
                                    semanticsKey: redoOneButtonKey,
                                    icon: Icons.redo,
                                    mirrorInRtl: isRtl,
                                    label: _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.historyRedoOne,
                                    ),
                                    palette: palette,
                                    enabled: canRedoStep,
                                    onTap: canRedoStep ? session.redo : null,
                                  ),
                                  if (onClose != null)
                                    _ActionTouchButton(
                                      semanticsKey: closeButtonKey,
                                      icon: Icons.close,
                                      mirrorInRtl: false,
                                      label: _opsCatalog.text(
                                        locale,
                                        WorkbenchOpsKey.historyClosePanel,
                                      ),
                                      palette: palette,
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
                                    color: Color(palette.surfaceRaised),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: Color(palette.statusWarn),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.lock_outline,
                                          size: 16,
                                          color: Color(palette.statusWarn),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: _buildOpsText(
                                            locale: locale,
                                            isRtl: isRtl,
                                            key: WorkbenchOpsKey
                                                .historyPanelSessionLock,
                                            args: {
                                              'session': sessionLabel,
                                              'ops': session
                                                  .activePanelSessionOpCount,
                                            },
                                            ltrArgs: const {'ops'},
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Color(palette.statusWarn),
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
                                child: Text(
                                  _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.historyEmptyNotice,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Color(palette.textSecondary),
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
                                  locale: locale,
                                  isRtl: isRtl,
                                  palette: palette,
                                  enabled: canJump,
                                  onTap: canJump
                                      ? () => session.jumpToHistoryIndex(
                                          step.index,
                                        )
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
    required this.mirrorInRtl,
    required this.label,
    required this.palette,
    required this.enabled,
    required this.onTap,
  });

  final Key semanticsKey;
  final IconData icon;
  final bool mirrorInRtl;
  final String label;
  final EditingBayPalette palette;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fgColor = enabled
        ? Color(palette.textPrimary)
        : Color(palette.disabled);
    final iconWidget = Icon(
      icon,
      size: EditingBayTokens.iconSize,
      color: fgColor,
    );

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
                  child: mirrorInRtl
                      ? Transform.flip(flipX: true, child: iconWidget)
                      : iconWidget,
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
    required this.locale,
    required this.isRtl,
    required this.palette,
    required this.enabled,
    required this.onTap,
  });

  final WorkbenchHistoryStep step;
  final StudioUiLocale locale;
  final bool isRtl;
  final EditingBayPalette palette;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = step.isCurrent
        ? Color(palette.surfaceRaised)
        : Color(palette.surface);
    final borderColor = step.isCurrent
        ? Color(palette.accent)
        : Color(palette.hairline);
    final titleColor = step.isCurrent
        ? Color(palette.accent)
        : step.isRedo
            ? Color(palette.disabled)
            : Color(palette.textPrimary);
    final metaColor = step.isRedo
        ? Color(palette.disabled)
        : Color(palette.textSecondary);
    final roleTag = step.isCurrent
        ? _opsCatalog.text(locale, WorkbenchOpsKey.historyRoleCurrent)
        : step.isRedo
            ? _opsCatalog.text(locale, WorkbenchOpsKey.historyRoleRedo)
            : _opsCatalog.text(locale, WorkbenchOpsKey.historyRoleUndo);
    final displayLabel = _localizeHistoryStepLabel(locale, step);
    final leadingIcon = Icon(
      step.isCurrent
          ? Icons.radio_button_checked
          : step.isRedo
              ? Icons.redo
              : Icons.history,
      size: 16,
      color: titleColor,
    );

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: MergeSemantics(
        child: Semantics(
          key: UndoHistoryPanel.stepItemKeyFor(step.index),
          button: true,
          enabled: enabled,
          selected: step.isCurrent,
          label: _opsCatalog.text(
            locale,
            WorkbenchOpsKey.historyStepSemantics,
            {
              'index': step.index,
              'role': roleTag,
              'label': displayLabel,
            },
          ),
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
                        if (isRtl && step.isRedo)
                          Transform.flip(flipX: true, child: leadingIcon)
                        else
                          leadingIcon,
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            displayLabel,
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
                        Flexible(
                          child: _buildOpsText(
                            locale: locale,
                            isRtl: isRtl,
                            key: WorkbenchOpsKey.historyStepMeta,
                            args: {
                              'role': roleTag,
                              'clips': step.clipCount,
                              'tracks': step.trackCount,
                            },
                            ltrArgs: const {'clips', 'tracks'},
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: metaColor,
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
          ),
        ),
      ),
    );
  }
}
