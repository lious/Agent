/// Unified loading, empty, and error state views (UI Batch 34 / #10).
/// Pure Flutter + EditingBayTokens; web-safe without native OS imports.
library;

import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';
import 'workbench_propanels_models_localai_stateview_4panels_i18n.dart';

/// Semantic state kind rendered by [WorkbenchStateView].
enum WorkbenchStateKind { loading, empty, error }

/// Deterministic, shimmer-free dark skeleton placeholder bar.
/// Uses static EditingBayTokens surfaces so headless Widget tests converge
/// cleanly under pumpAndSettle without infinite timers.
final class WorkbenchSkeletonBar extends StatelessWidget {
  const WorkbenchSkeletonBar({
    required this.widthFactor,
    this.height = 12,
    super.key,
  });

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor.clamp(0.1, 1.0),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Color(palette.surfaceRaised),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
          border: Border.all(color: Color(palette.hairline)),
        ),
      ),
    );
  }
}

/// Unified high-contrast dark workbench state view covering loading, empty,
/// and error states with dual-channel status cues (icon + text badge),
/// optional honest error code pill, and >= 48x48dp inline action CTA.
final class WorkbenchStateView extends StatelessWidget {
  const WorkbenchStateView.loading({
    required this.title,
    this.detail,
    this.showSkeleton = false,
    this.progress,
    this.compact = false,
    super.key,
  }) : kind = WorkbenchStateKind.loading,
       errorCode = null,
       actionLabel = null,
       onAction = null;

  const WorkbenchStateView.empty({
    required this.title,
    this.detail,
    this.actionLabel,
    this.onAction,
    this.compact = false,
    super.key,
  }) : kind = WorkbenchStateKind.empty,
       showSkeleton = false,
       progress = null,
       errorCode = null;

  const WorkbenchStateView.error({
    required this.title,
    this.detail,
    this.errorCode,
    this.actionLabel,
    this.onAction,
    this.compact = false,
    super.key,
  }) : kind = WorkbenchStateKind.error,
       showSkeleton = false,
       progress = null;

  final WorkbenchStateKind kind;
  final String title;
  final String? detail;
  final bool showSkeleton;
  final double? progress;
  final String? errorCode;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;


  Color _statusColor(EditingBayPalette palette) => switch (kind) {
    WorkbenchStateKind.loading => Color(palette.statusInfo),
    WorkbenchStateKind.empty => Color(palette.statusWarn),
    WorkbenchStateKind.error => Color(palette.statusError),
  };

  IconData get _statusIcon => switch (kind) {
    WorkbenchStateKind.loading => Icons.hourglass_top_outlined,
    WorkbenchStateKind.empty => Icons.inbox_outlined,
    WorkbenchStateKind.error => Icons.error_outline,
  };

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final tr = WorkbenchProPanelsI18n.of(context);
    final padding = compact
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
        : const EdgeInsets.symmetric(horizontal: 20, vertical: 18);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          key: const Key('workbench-state-view'),
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            color: Color(palette.surface),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: Color(palette.hairline)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (kind == WorkbenchStateKind.loading)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        value: progress,
                        color: _statusColor(palette),
                      ),
                    )
                  else
                    Icon(_statusIcon, size: 18, color: _statusColor(palette)),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Color(palette.surfaceRaised),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius / 2,
                      ),
                      border: Border.all(color: _statusColor(palette)),
                    ),
                    child: Text(
                      tr.stateKindLabel(kind.name),
                      style: TextStyle(
                        color: _statusColor(palette),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (kind == WorkbenchStateKind.error &&
                      errorCode != null &&
                      errorCode!.isNotEmpty)
                    Container(
                      key: const Key('workbench-state-error-code'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Color(palette.surfaceRaised),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius / 2,
                        ),
                        border: Border.all(
                          color: Color(palette.hairline),
                        ),
                      ),
                      child: Text(
                        errorCode!,
                        style: TextStyle(color: Color(palette.textPrimary),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  color: Color(palette.textPrimary),
                  fontSize: compact ? 13 : 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (detail != null && detail!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  detail!,
                  style: TextStyle(color: Color(palette.textSecondary),
                    fontSize: 12,
                  ),
                ),
              ],
              if (kind == WorkbenchStateKind.loading && showSkeleton) ...[
                const SizedBox(height: 10),
                const Column(
                  key: Key('workbench-state-skeleton'),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WorkbenchSkeletonBar(widthFactor: 0.92, height: 10),
                    SizedBox(height: 6),
                    WorkbenchSkeletonBar(widthFactor: 0.72, height: 10),
                    SizedBox(height: 6),
                    WorkbenchSkeletonBar(widthFactor: 0.54, height: 10),
                  ],
                ),
              ],
              if (actionLabel != null &&
                  actionLabel!.isNotEmpty &&
                  onAction != null) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: InkWell(
                    key: const Key('workbench-state-action'),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    onTap: onAction,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Color(palette.accent),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                      child: Text(
                        actionLabel!,
                        style: TextStyle(color: Color(palette.onAccent),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Directionality(
                key: const Key('x55_state_view_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  'STATE:${kind.name.toUpperCase()}',
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
