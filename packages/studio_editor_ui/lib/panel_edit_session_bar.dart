/// CapCut-aligned panel edit session bar (Desktop in-page banner & Mobile bottom bar).
/// Pure Flutter/Dart Web-safe: uses only package:material_ui and EditingBayTokens,
/// zero dialogs, >= 48x48dp touch targets with explicit Semantics labels.
library;

import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';

class PanelEditSessionBar extends StatelessWidget {
  const PanelEditSessionBar({
    super.key,
    required this.label,
    required this.opCount,
    required this.hasChanges,
    required this.compact,
    required this.onCancel,
    required this.onApply,
    this.pendingTabLabel,
    this.localUndoDepth = 0,
    this.localRedoDepth = 0,
    this.onLocalUndo,
    this.onLocalRedo,
  });

  final String label;
  final int opCount;
  final bool hasChanges;
  final bool compact;
  final String? pendingTabLabel;
  final VoidCallback onCancel;
  final VoidCallback onApply;

  /// Optional panel-local undo/redo depth and callbacks. When both callbacks
  /// are null the bar renders exactly as before (backward compatible).
  final int localUndoDepth;
  final int localRedoDepth;
  final VoidCallback? onLocalUndo;
  final VoidCallback? onLocalRedo;

  static const Key localUndoButtonKey = Key('panel-session-local-undo-btn');
  static const Key localRedoButtonKey = Key('panel-session-local-redo-btn');

  bool get _showsLocalHistory => onLocalUndo != null || onLocalRedo != null;

  /// U11 three-state status badge (pending tab / unapplied changes / live preview).
  static const Key statusBadgeKey = Key('panel-session-u11-status-badge');

  /// Honest verification scope locks (cloud Linux static + serial widget tests only).
  static const List<String> permanentHonestyLocks = <String>[
    'sixPlatformVerified=false',
    'physicalPresentationVerified=false',
    'previewExportConsistent=false',
    'verifiedOnCloudLinuxOnly=true',
  ];

  /// Pure deterministic summary of the current panel session (zero clock, zero I/O).
  String buildDeterministicSummaryText() {
    final pending = pendingTabLabel != null && pendingTabLabel!.isNotEmpty;
    final lines = <String>[
      'panelEditSession.label=$label',
      'displayLabel=$_displayLabel',
      'opCount=$opCount',
      'hasChanges=$hasChanges',
      'pendingTab=${pending ? pendingTabLabel : ''}',
      'status=$_statusText',
      'compact=$compact',
      'honestyLocks: ${permanentHonestyLocks.join('; ')}',
    ];
    return lines.join('\n');
  }

  bool get _hasPendingTab =>
      pendingTabLabel != null && pendingTabLabel!.isNotEmpty;

  Color get _statusColor => (_hasPendingTab || hasChanges)
      ? const Color(EditingBayTokens.statusWarn)
      : const Color(EditingBayTokens.statusInfo);

  String get _displayLabel => label.isEmpty ? '面板编辑' : '$label面板';

  String get _statusText {
    if (pendingTabLabel != null && pendingTabLabel!.isNotEmpty) {
      return '切换至「$pendingTabLabel」前请先应用或取消当前修改';
    }
    if (hasChanges) {
      return '$_displayLabel · 未应用修改（$opCount 项预览）';
    }
    return '$_displayLabel · 实时预览中';
  }

  Widget _actionButton({
    required Key buttonKey,
    required String text,
    required String semanticLabel,
    required Color foreground,
    required Color background,
    required Color borderColor,
    required VoidCallback onPressed,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        label: semanticLabel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            color: background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(color: borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: buttonKey,
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Center(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: foreground,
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

  Widget _localHistoryButton({
    required Key buttonKey,
    required String text,
    required String semanticLabel,
    required bool enabled,
    required VoidCallback? onPressed,
  }) {
    final foreground = enabled
        ? const Color(EditingBayTokens.textPrimary)
        : const Color(EditingBayTokens.disabled);
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: semanticLabel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            color: const Color(EditingBayTokens.surface),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: const BorderSide(
                color: Color(EditingBayTokens.hairline),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: buttonKey,
              onTap: enabled ? onPressed : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Center(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: foreground,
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

  List<Widget> _localHistoryButtons() {
    if (!_showsLocalHistory) return const <Widget>[];
    return <Widget>[
      _localHistoryButton(
        buttonKey: localUndoButtonKey,
        text: '↶ 撤回',
        semanticLabel: '撤回$_displayLabel内上一步修改（剩余 $localUndoDepth 步）',
        enabled: onLocalUndo != null && localUndoDepth > 0,
        onPressed: onLocalUndo,
      ),
      _localHistoryButton(
        buttonKey: localRedoButtonKey,
        text: '↷ 重做',
        semanticLabel: '重做$_displayLabel内上一步修改（剩余 $localRedoDepth 步）',
        enabled: onLocalRedo != null && localRedoDepth > 0,
        onPressed: onLocalRedo,
      ),
    ];
  }

  Widget _statusBadge({
    required TextAlign textAlign,
    required int maxLines,
    required Color color,
    required FontWeight fontWeight,
  }) {
    return Semantics(
      key: statusBadgeKey,
      liveRegion: true,
      child: Text(
        _statusText,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: fontWeight, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cancelBtn = _actionButton(
      buttonKey: const Key('panel-session-cancel-btn'),
      text: '✕ 取消',
      semanticLabel: '取消$_displayLabel修改',
      foreground: const Color(EditingBayTokens.textPrimary),
      background: const Color(EditingBayTokens.surface),
      borderColor: const Color(EditingBayTokens.hairline),
      onPressed: onCancel,
    );
    final applyBtn = _actionButton(
      buttonKey: const Key('panel-session-apply-btn'),
      text: '✓ 应用',
      semanticLabel: '应用$_displayLabel修改',
      foreground: const Color(EditingBayTokens.canvas),
      background: const Color(EditingBayTokens.accent),
      borderColor: const Color(EditingBayTokens.accent),
      onPressed: onApply,
    );

    if (compact) {
      return Material(
        key: const Key('panel-session-mobile-bar'),
        color: const Color(EditingBayTokens.surfaceRaised),
        child: Container(
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(EditingBayTokens.hairline)),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: _showsLocalHistory
              ? Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    cancelBtn,
                    ..._localHistoryButtons(),
                    _statusBadge(
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      color: const Color(EditingBayTokens.textSecondary),
                      fontWeight: FontWeight.w400,
                    ),
                    applyBtn,
                  ],
                )
              : Row(
                  children: [
                    cancelBtn,
                    const SizedBox(width: 8),
                    Expanded(
                      child: _statusBadge(
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        color: const Color(EditingBayTokens.textSecondary),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(width: 8),
                    applyBtn,
                  ],
                ),
        ),
      );
    }

    final statusColor = _statusColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: const Key('panel-session-desktop-banner'),
        color: const Color(EditingBayTokens.surfaceRaised),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: statusColor.withValues(alpha: 0.65)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _statusBadge(
                      textAlign: TextAlign.start,
                      maxLines: 2,
                      color: const Color(EditingBayTokens.textPrimary),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_showsLocalHistory)
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ..._localHistoryButtons(),
                    cancelBtn,
                    applyBtn,
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [cancelBtn, const SizedBox(width: 8), applyBtn],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
