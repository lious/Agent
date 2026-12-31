/// Top transport and project chrome for the four-zone editing bay.
/// This library does not import dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/playback_controls_i18n.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

class WorkbenchTransportBar extends StatelessWidget {
  const WorkbenchTransportBar({
    super.key,
    required this.controller,
    this.onExport,
    this.onUndo,
    this.onRedo,
  });

  /// Permanent honesty locks for the top transport bar. UI polish only:
  /// the undo history is not rewritten and no preview/export claim is made.
  static const Map<String, bool> permanentHonestyLocks = <String, bool>{
    'undoHistoryRewritten': false,
    'previewExportConsistent': false,
    'subtitleBurnInActive': false,
    'verifiedOnCloudLinuxOnly': true,
    'sixPlatformVerified': false,
    'directRtcAvailable': false,
  };

  /// Pure static, zero-clock deterministic summary of the transport state.
  static String buildDeterministicSummaryText(
    StudioWorkbenchController controller,
  ) {
    final lines = <String>[
      'studio.workbench_transport.summary.v1',
      'projectTitle=${controller.projectTitle}',
      'canUndo=${controller.canUndo}',
      'canRedo=${controller.canRedo}',
      'preset=${controller.preset.id}',
      for (final entry in permanentHonestyLocks.entries)
        '${entry.key}=${entry.value}',
    ];
    return lines.join('\n');
  }

  final StudioWorkbenchController controller;
  final VoidCallback? onExport;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = EditingBayPalette.of(context);
    final i18n = PlaybackControlsI18n.of(context);
    return Material(
      key: const Key('workbench-top-transport'),
      color: Color(palette.surface),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      controller.projectTitle,
                      key: const Key('workbench-project-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                _IconAction(
                  keyName: 'workbench-undo',
                  icon: Icons.undo,
                  tooltip: 'Undo',
                  semanticLabel: i18n.undoSemantic(),
                  onPressed: controller.canUndo
                      ? () {
                          controller.undo();
                          onUndo?.call();
                        }
                      : null,
                ),
                _IconAction(
                  keyName: 'workbench-redo',
                  icon: Icons.redo,
                  tooltip: 'Redo',
                  semanticLabel: i18n.redoSemantic(),
                  onPressed: controller.canRedo
                      ? () {
                          controller.redo();
                          onRedo?.call();
                        }
                      : null,
                ),
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: onExport != null,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: minTouchLogicalPx,
                        minHeight: minTouchLogicalPx,
                      ),
                      child: EditingBayActionButton(
                        key: const Key('workbench-export'),
                        label: i18n.exportButton(),
                        primary: true,
                        onPressed: onExport,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Directionality(
                    key: const Key('a46-transport-technical-ltr'),
                    textDirection: TextDirection.ltr,
                    child: _Capsule(
                      key: const Key('workbench-status-resolution'),
                      label: controller.resolution,
                    ),
                  ),
                  _Capsule(
                    key: const Key('workbench-status-framerate'),
                    label: '${controller.fps} fps',
                  ),
                  _Capsule(
                    key: const Key('workbench-status-colorspace'),
                    label: controller.colorSpace,
                  ),
                  const SizedBox(width: 8),
                  for (final preset in WorkbenchWorkspacePreset.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: MergeSemantics(
                        child: Semantics(
                          button: true,
                          enabled: true,
                          selected: controller.preset == preset,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: minTouchLogicalPx,
                              minHeight: minTouchLogicalPx,
                            ),
                            child: ChoiceChip(
                              key: Key(preset.keyName),
                              label: Text(preset.label),
                              selected: controller.preset == preset,
                              onSelected: (_) => controller.selectPreset(preset),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const _HonestyBadge(),
          ],
        ),
      ),
    );
  }
}

class _HonestyBadge extends StatelessWidget {
  const _HonestyBadge();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: EditingBayHonestyFrame(
        key: const Key('workbench-honesty-badge'),
        status: EditingBayStatus.info,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
          child: Text(
            StudioWorkbenchController.honestyCopy,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Text(label, style: theme.textTheme.labelSmall),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.keyName,
    required this.icon,
    required this.tooltip,
    required this.semanticLabel,
    required this.onPressed,
  });

  final String keyName;
  final IconData icon;
  final String tooltip;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: semanticLabel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: minTouchLogicalPx,
            minHeight: minTouchLogicalPx,
          ),
          child: IconButton(
            key: Key(keyName),
            tooltip: tooltip,
            onPressed: onPressed,
            icon: Icon(icon),
          ),
        ),
      ),
    );
  }
}
