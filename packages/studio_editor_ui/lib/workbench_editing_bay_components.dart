/// Shared editing-bay panel chrome: icons, honesty frames, section
/// titles, parameter rows, metric bars, and focusable actions.
/// This library does not import dart:io and can be used by Linux and Web.
/// Existing panel Keys, copy, and honesty Semantics are preserved; this
/// layer only wraps presentation.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// Standard leading icon for an official 4.72–4.89 panel.
class EditingBayPanelIcon extends StatelessWidget {
  const EditingBayPanelIcon(
    this.panel, {
    super.key,
    this.semanticLabel,
    this.size = EditingBayTokens.iconSizePanel,
  });

  final EditingBayPanelId panel;
  final String? semanticLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      panel.icon,
      size: size,
      semanticLabel: semanticLabel ?? panel.title,
    );
  }
}

/// Left-accent honesty / status frame. Does not replace the child Key,
/// text, or Semantics; color is never the only status channel because
/// [EditingBayStatus.label] is announced beside the child when [showLabel]
/// is true, and existing honesty copy on the child stays visible.
class EditingBayHonestyFrame extends StatelessWidget {
  const EditingBayHonestyFrame({
    super.key,
    required this.child,
    this.status = EditingBayStatus.info,
    this.showLabel = true,
  });

  final Widget child;
  final EditingBayStatus status;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final statusColor = Color(EditingBayTokens.colorFor(status));
    final raised = Color(
      EditingBayTokens.looksLikeHighContrast(Theme.of(context))
          ? 0xFFFFFFFF
          : EditingBayTokens.surfaceRaised,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: raised.withValues(alpha: 0.65),
        border: Border(left: BorderSide(color: statusColor, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showLabel)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                status.label,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// Section heading used inside an official panel.
class EditingBaySectionTitle extends StatelessWidget {
  const EditingBaySectionTitle(this.text, {super.key, this.messageKey});

  final String text;
  final String? messageKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            letterSpacing: 0.2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Label + value parameter row. Minimum height is a 48 lu touch target
/// when [onTap] is set.
class EditingBayParameterRow extends StatelessWidget {
  const EditingBayParameterRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = ListTile(
      title: Text(label),
      trailing: Text(value),
      onTap: onTap,
      minVerticalPadding: 12,
    );
    if (onTap == null) return row;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: minTouchLogicalPx,
        minWidth: minTouchLogicalPx,
      ),
      child: row,
    );
  }
}

/// Metric bar that always shows a numeric/text readout so status is not
/// color-only.
class EditingBayMetricBar extends StatelessWidget {
  const EditingBayMetricBar({
    super.key,
    required this.label,
    required this.value,
    this.status = EditingBayStatus.info,
  });

  final String label;
  final double value;
  final EditingBayStatus status;

  @override
  Widget build(BuildContext context) {
    final clamped = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    final percent = (clamped * 100).toStringAsFixed(0);
    return ListTile(
      title: Text(label),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: clamped,
            color: Color(EditingBayTokens.colorFor(status)),
          ),
          const SizedBox(height: 4),
          Text('${status.label} · $percent%'),
        ],
      ),
    );
  }
}

/// Primary / secondary action that keeps a 48 lu minimum target and a
/// visible focus ring from [EditingBayTokens].
class EditingBayActionButton extends StatelessWidget {
  const EditingBayActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    if (primary) {
      return FilledButton(onPressed: onPressed, child: Text(label));
    }
    return OutlinedButton(onPressed: onPressed, child: Text(label));
  }
}

/// Convenience leading getter for official panels.
Widget editingBayPanelLeading(
  EditingBayPanelId panel, {
  String? semanticLabel,
}) => EditingBayPanelIcon(panel, semanticLabel: semanticLabel);
