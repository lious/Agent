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
  });

  final String label;
  final int opCount;
  final bool hasChanges;
  final bool compact;
  final String? pendingTabLabel;
  final VoidCallback onCancel;
  final VoidCallback onApply;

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
    return Semantics(
      button: true,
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
          child: Row(
            children: [
              cancelBtn,
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _statusText,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayTokens.textSecondary),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              applyBtn,
            ],
          ),
        ),
      );
    }

    final statusColor = hasChanges
        ? const Color(EditingBayTokens.statusWarn)
        : const Color(EditingBayTokens.statusInfo);

    return Container(
      key: const Key('panel-session-desktop-banner'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: statusColor.withValues(alpha: 0.65)),
      ),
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
                child: Text(
                  _statusText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              cancelBtn,
              const SizedBox(width: 8),
              applyBtn,
            ],
          ),
        ],
      ),
    );
  }
}
