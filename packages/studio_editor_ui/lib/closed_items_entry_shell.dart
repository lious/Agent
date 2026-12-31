/// Honest entry shell for closed items (slice A).
/// Wires agreed arrival paths with unavailable reasons. Does not implement
/// nested writeback, P2 curves, keyframe field rows, retime/transition
/// conflict handling, or auto-close algebra.
/// Web-safe: no dart:io.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/shell_hwcodec_bezier_dip_4panels_i18n.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart' as ix;
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// Six platforms listed separately per design.md §3.
enum ClosedItemsPlatform {
  macOS,
  windows,
  linux,
  web,
  iOS,
  android,
}

extension ClosedItemsPlatformX on ClosedItemsPlatform {
  bool get usesHover =>
      this == ClosedItemsPlatform.macOS ||
      this == ClosedItemsPlatform.windows ||
      this == ClosedItemsPlatform.linux ||
      this == ClosedItemsPlatform.web;

  bool get isTouchCompact =>
      this == ClosedItemsPlatform.iOS || this == ClosedItemsPlatform.android;

  double get minTouchTarget =>
      isTouchCompact ? minTouchLogicalPx : 40;

  /// Resolve one of the six platforms. [StudioPlatformUxKind] collapses
  /// Windows into [StudioPlatformUxKind.linuxDesktop] and iOS/Android into
  /// [StudioPlatformUxKind.mobileCompact]; pass [targetPlatform] /
  /// [interaction] so those ends stay listed separately. One end is never
  /// reported as six-platform pass.
  static ClosedItemsPlatform resolve({
    required StudioPlatformUxKind kind,
    TargetPlatform? targetPlatform,
    ix.DesktopInteractionPlatform? interaction,
    bool? isWeb,
  }) {
    final target = targetPlatform ?? defaultTargetPlatform;
    final web = isWeb ?? kIsWeb;
    switch (kind) {
      case StudioPlatformUxKind.macOSDesktop:
        return ClosedItemsPlatform.macOS;
      case StudioPlatformUxKind.windowsDesktop:
        return ClosedItemsPlatform.windows;
      case StudioPlatformUxKind.webDesktop:
        return ClosedItemsPlatform.web;
      case StudioPlatformUxKind.linuxDesktop:
        if (interaction == ix.DesktopInteractionPlatform.windows ||
            interaction == ix.DesktopInteractionPlatform.webWindows ||
            target == TargetPlatform.windows) {
          return ClosedItemsPlatform.windows;
        }
        return ClosedItemsPlatform.linux;
      case StudioPlatformUxKind.mobileCompact:
        if (target == TargetPlatform.android) {
          return ClosedItemsPlatform.android;
        }
        if (target == TargetPlatform.iOS) {
          return ClosedItemsPlatform.iOS;
        }
        // Width-compact on a desktop/web host keeps that host's platform.
        if (web) return ClosedItemsPlatform.web;
        if (target == TargetPlatform.windows) {
          return ClosedItemsPlatform.windows;
        }
        if (target == TargetPlatform.macOS) {
          return ClosedItemsPlatform.macOS;
        }
        return ClosedItemsPlatform.linux;
    }
  }

  /// Convenience over [resolve] using [defaultTargetPlatform].
  /// Does not invent a Windows UX kind; Windows is distinguished via
  /// [TargetPlatform.windows] / interaction when kind is linuxDesktop.
  static ClosedItemsPlatform fromUx(StudioPlatformUxKind kind) =>
      resolve(kind: kind);

  static ClosedItemsPlatform fromProfile(StudioPlatformUxProfile profile) =>
      resolve(
        kind: profile.kind,
        interaction: profile.interactionPlatform,
        isWeb: profile.isWebHost,
      );
}

/// In-page nested timeline surface opened via openNested. Read-only.
final class NestedTimelineViewState {
  NestedTimelineViewState({
    required this.clipId,
    required this.sequenceId,
    required this.version,
    required this.parentLabel,
    required this.childLabel,
    required this.fromRetainedSource,
    required Map<String, dynamic> sequence,
  }) : sequence = Map<String, dynamic>.unmodifiable(
         // Detached copy from openNested; never treated as writable.
         Map<String, dynamic>.from(sequence),
       );

  final String clipId;
  final String sequenceId;
  final String version;
  final String parentLabel;
  final String childLabel;
  final bool fromRetainedSource;

  /// Pinned sequence map returned by [doc.openNested].
  final Map<String, dynamic> sequence;

  bool get marksPersistableEdit => false;
}

/// First nest clip id in [project], preferring [preferClipId] when it is a nest.
String? firstNestClipId(
  doc.ProjectDocument project, {
  String? preferClipId,
}) {
  String? fallback;
  for (final sequence in project.toJson()['sequences'] as List) {
    for (final track in sequence['tracks'] as List) {
      for (final item in track['items'] as List) {
        final source = item['source'];
        if (source is! Map || source['kind'] != 'sequence') continue;
        final id = item['id'] as String;
        if (preferClipId != null && id == preferClipId) return id;
        fallback ??= id;
      }
    }
  }
  return fallback;
}

/// Controller for honest entry shell presentation only.
final class ClosedItemsEntryController extends ChangeNotifier {
  NestedTimelineViewState? _nested;
  bool _speedCurveExpanded = false;
  bool _cutTransitionOpen = false;
  String? _selectedCutId;

  NestedTimelineViewState? get nested => _nested;
  bool get speedCurveExpanded => _speedCurveExpanded;
  bool get cutTransitionOpen => _cutTransitionOpen;
  String? get selectedCutId => _selectedCutId;
  bool get nestedMarksPersistableEdit => false;

  /// Open pinned version via existing openNested. Does not claim persistable edit.
  void enterNestedReadonly({
    required doc.ProjectDocument project,
    required String nestClipId,
    Map<String, List<int>> snapshotBytes = const {},
    String parentLabel = ShellHwcodecBezierDip4PanelsI18n.zhHansDefaultParentLabel,
    String childLabel = ShellHwcodecBezierDip4PanelsI18n.zhHansDefaultChildLabel,
  }) {
    final opened = doc.openNested(
      project,
      nestClipId,
      snapshotBytes: snapshotBytes,
    );
    _nested = NestedTimelineViewState(
      clipId: opened.clipId,
      sequenceId: opened.sequenceId,
      version: opened.version,
      parentLabel: parentLabel,
      childLabel: childLabel,
      fromRetainedSource: opened.fromRetainedSource,
      sequence: opened.sequence,
    );
    notifyListeners();
  }

  void returnToParent() {
    _nested = null;
    notifyListeners();
  }

  void setSpeedCurveExpanded(bool value) {
    _speedCurveExpanded = value;
    notifyListeners();
  }

  void openCutTransition(String cutId) {
    _selectedCutId = cutId;
    _cutTransitionOpen = true;
    notifyListeners();
  }

  void closeCutTransition() {
    _cutTransitionOpen = false;
    _selectedCutId = null;
    notifyListeners();
  }
}

class _HonestyLine extends StatelessWidget {
  const _HonestyLine({required this.code, required this.label, this.keyName});

  final String code;
  final String label;
  final String? keyName;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: keyName == null ? null : Key(keyName!),
      dense: true,
      leading: const Icon(Icons.block, size: 18),
      title: Text(label),
      subtitle: Text(code, key: keyName == null ? null : Key('$keyName-code')),
      enabled: false,
    );
  }
}

/// Inspector block: 复合片段 → 进入子时间线.
class CompoundClipEntryPanel extends StatelessWidget {
  const CompoundClipEntryPanel({
    super.key,
    required this.platform,
    required this.onEnterNested,
    this.enabled = true,
  });

  final ClosedItemsPlatform platform;
  final VoidCallback onEnterNested;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final i18n = ShellHwcodecBezierDip4PanelsI18n.of(context);
    final min = platform.minTouchTarget;
    return Card(
      key: const Key('closed-compound-entry'),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(i18n.closedCompoundTitle, key: const Key('closed-compound-title')),
                Directionality(
                  key: const Key('x53_closed_entry_technical_ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    platform.name,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: min, minWidth: min),
              child: FilledButton.tonal(
                key: const Key('closed-enter-nested'),
                onPressed: enabled ? onEnterNested : null,
                child: Text(i18n.closedEnterNestedButton),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              i18n.closedCompoundHonesty,
              key: const Key('closed-nested-readonly-note'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Display-only breadcrumb descriptor for the editable nested compound surface.
final class NestedEditorBreadcrumbs {
  const NestedEditorBreadcrumbs({
    required this.labels,
    required this.currentIndex,
    required this.backTooltip,
    required this.chromeDirection,
    required this.minTouchTarget,
    required this.onSelectDepth,
    required this.onBack,
    this.trailingActions = const <Widget>[],
  });

  final List<String> labels;
  final int currentIndex;
  final String backTooltip;
  final TextDirection chromeDirection;
  final double minTouchTarget;
  final ValueChanged<int> onSelectDepth;
  final VoidCallback onBack;
  final List<Widget> trailingActions;
}

/// In-timeline breadcrumb surface for read-only nested open or editable nested compound editing.
class NestedTimelineBreadcrumbSurface extends StatelessWidget {
  const NestedTimelineBreadcrumbSurface({
    super.key,
    this.state,
    this.editable,
    required this.platform,
    required this.onReturn,
    this.child,
  }) : assert((state == null) != (editable == null));

  final NestedTimelineViewState? state;
  final NestedEditorBreadcrumbs? editable;
  final ClosedItemsPlatform platform;
  final VoidCallback onReturn;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final edit = editable;
    if (edit != null) {
      final palette = EditingBayPalette.of(context);
      final min = edit.minTouchTarget;
      final isRtl = edit.chromeDirection == TextDirection.rtl;
      return Directionality(
        textDirection: edit.chromeDirection,
        child: Material(
          key: const Key('nested-editor-surface'),
          color: palette.surfaceColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                  child: Row(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: min,
                          minHeight: min,
                        ),
                        child: IconButton(
                          key: const Key('nested-editor-back'),
                          tooltip: edit.backTooltip,
                          constraints: BoxConstraints(
                            minWidth: min,
                            minHeight: min,
                          ),
                          icon: Icon(
                            isRtl ? Icons.arrow_forward : Icons.arrow_back,
                            color: palette.textPrimaryColor,
                            size: 18,
                          ),
                          onPressed: edit.onBack,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < edit.labels.length; i++) ...[
                                if (i > 0)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: Icon(
                                      isRtl
                                          ? Icons.chevron_left
                                          : Icons.chevron_right,
                                      size: 16,
                                      color: palette.textSecondaryColor,
                                    ),
                                  ),
                                Semantics(
                                  selected: i == edit.currentIndex,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minWidth: min,
                                      minHeight: min,
                                    ),
                                    child: TextButton(
                                      key: Key('nested-editor-crumb-$i'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: i == edit.currentIndex
                                            ? palette.accentColor
                                            : palette.textPrimaryColor,
                                        minimumSize: Size(min, min),
                                      ),
                                      onPressed: i == edit.currentIndex
                                          ? null
                                          : () => edit.onSelectDepth(i),
                                      child: Text(edit.labels[i]),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (edit.trailingActions.isNotEmpty)
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: edit.trailingActions,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: palette.hairlineColor),
              Expanded(child: child ?? const SizedBox.shrink()),
            ],
          ),
        ),
      );
    }
    final readonlyState = state!;
    final min = platform.minTouchTarget;
    return Material(
      key: const Key('closed-nested-surface'),
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: min,
                      minHeight: min,
                    ),
                    child: TextButton(
                      key: const Key('closed-nested-breadcrumb-parent'),
                      onPressed: onReturn,
                      child: Text(ShellHwcodecBezierDip4PanelsI18n.of(context).localizeBreadcrumbLabel(readonlyState.parentLabel)),
                    ),
                  ),
                  const Text(' › '),
                  Text(
                    ShellHwcodecBezierDip4PanelsI18n.of(context).localizeBreadcrumbLabel(readonlyState.childLabel),
                    key: const Key('closed-nested-breadcrumb-child'),
                  ),
                  Chip(
                    key: const Key('closed-nested-readonly-chip'),
                    label: Text(ShellHwcodecBezierDip4PanelsI18n.of(context).closedReadonlyBadge),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'openNested ${readonlyState.sequenceId}@${readonlyState.version}'
              '${readonlyState.fromRetainedSource ? ' · retained' : ''}',
              key: const Key('closed-nested-pin-label'),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: child ??
                NestedReadonlySequenceSummary(sequence: readonlyState.sequence),
          ),
        ],
      ),
    );
  }
}

/// Read-only summary of the sequence map returned by openNested.
class NestedReadonlySequenceSummary extends StatelessWidget {
  const NestedReadonlySequenceSummary({super.key, required this.sequence});

  final Map<String, dynamic> sequence;

  @override
  Widget build(BuildContext context) {
    final tracks = (sequence['tracks'] as List?) ?? const [];
    final name = sequence['name'] as String? ?? sequence['id'] as String? ?? '';
    final duration = sequence['duration'];
    final durationLabel = duration is Map
        ? '${duration['n']}/${duration['d']}'
        : '$duration';
    return ListView(
      key: const Key('closed-nested-readonly-body'),
      padding: const EdgeInsets.all(8),
      children: [
        Text(
          ShellHwcodecBezierDip4PanelsI18n.of(context).closedReadonlySummary(name, durationLabel),
          key: const Key('closed-nested-summary-head'),
        ),
        const SizedBox(height: 8),
        for (final track in tracks)
          if (track is Map) ...[
            Text(
              ShellHwcodecBezierDip4PanelsI18n.of(context).closedTrackLine(track['name'] ?? track['id'], track['kind']),
              key: Key('closed-nested-track-${track['id']}'),
            ),
            for (final item in (track['items'] as List?) ?? const [])
              if (item is Map && item['source'] != null)
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 2),
                  child: Text(
                    '${item['name'] ?? item['id']}'
                    ' · ${item['source']['kind']}'
                    ' ${item['source']['id']}@${item['source']['version']}',
                    key: Key('closed-nested-item-${item['id']}'),
                  ),
                ),
            const SizedBox(height: 6),
          ],
        Text(
          ShellHwcodecBezierDip4PanelsI18n.of(context).closedReadonlyNoWritebackHonesty,
          key: Key('closed-nested-summary-note'),
        ),
      ],
    );
  }
}

/// 变速曲线 in 动效: honest unavailable for reverse / freeze / smooth.
class SpeedCurveHonestyPanel extends StatelessWidget {
  const SpeedCurveHonestyPanel({
    super.key,
    required this.platform,
    required this.expanded,
    required this.onExpandedChanged,
  });

  final ClosedItemsPlatform platform;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;

  @override
  Widget build(BuildContext context) {
    final speed = const doc.SpeedMappingDisplay().present();
    final min = platform.minTouchTarget;
    return Card(
      key: const Key('closed-speed-curve-entry'),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(ShellHwcodecBezierDip4PanelsI18n.of(context).closedSpeedControlsTitle)),
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: min, minWidth: min),
                  child: TextButton(
                    key: const Key('closed-speed-curve-expand'),
                    onPressed: () => onExpandedChanged(!expanded),
                    child: Text(ShellHwcodecBezierDip4PanelsI18n.of(context).closedSpeedCurveToggle(expanded)),
                  ),
                ),
              ],
            ),
            if (expanded) ...[
              const SizedBox(height: 8),
              Text(
                ShellHwcodecBezierDip4PanelsI18n.of(context).closedConstantSpeedWindow(speed.uiRateMin, speed.uiRateMax),
                key: const Key('closed-speed-rate-window'),
              ),
              _HonestyLine(
                keyName: 'closed-speed-reverse',
                label: ShellHwcodecBezierDip4PanelsI18n.of(context).closedSpeedReverse,
                code: doc.retimeDirectionUnsupported,
              ),
              _HonestyLine(
                keyName: 'closed-speed-freeze',
                label: ShellHwcodecBezierDip4PanelsI18n.of(context).closedSpeedFreeze,
                code: doc.speedP2NotPositiveRate,
              ),
              _HonestyLine(
                keyName: 'closed-speed-smooth',
                label: ShellHwcodecBezierDip4PanelsI18n.of(context).closedSpeedSmooth,
                code: doc.speedP2NotPositiveRate,
              ),
              Text(
                ShellHwcodecBezierDip4PanelsI18n.of(context).closedSpeedHonesty,
                key: Key('closed-speed-no-curve-note'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Cut point → in-page transition area. This panel has no conflict controls; professional workbench handles Retime conflicts separately.
class CutPointTransitionPanel extends StatelessWidget {
  const CutPointTransitionPanel({
    super.key,
    required this.platform,
    required this.cutId,
    required this.onClose,
  });

  final ClosedItemsPlatform platform;
  final String cutId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final min = platform.minTouchTarget;
    return Card(
      key: const Key('closed-cut-transition-panel'),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    ShellHwcodecBezierDip4PanelsI18n.of(context).closedCutPointTitle(cutId),
                    key: const Key('closed-cut-transition-title'),
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: min, minWidth: min),
                  child: IconButton(
                    key: const Key('closed-cut-transition-close'),
                    tooltip: ShellHwcodecBezierDip4PanelsI18n.of(context).closedCutPointCloseTooltip,
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                  ),
                ),
              ],
            ),
            Text(
              ShellHwcodecBezierDip4PanelsI18n.of(context).closedCutPointHonesty,
              key: Key('closed-cut-no-conflict-note'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Auto-close honesty line for existing move/collision mode selectors.
/// Does not invent a second move-mode control or change reject/overwrite/insert.
class AutoCloseHonestyTile extends StatelessWidget {
  const AutoCloseHonestyTile({super.key});

  @override
  Widget build(BuildContext context) {
    final auto = const doc.SelectionDragDisplay().present().technique('autoClose');
    return ListTile(
      key: const Key('closed-move-mode-auto-close'),
      dense: true,
      enabled: false,
      leading: const Icon(Icons.block, size: 18),
      title: const Text('auto-close'),
      subtitle: Text(
        auto.reasonCode ?? doc.autoCloseNotInvented,
        key: const Key('closed-move-mode-auto-close-code'),
      ),
    );
  }
}

/// Move mode selection with auto-close shown as unavailable.
/// Prefer embedding [AutoCloseHonestyTile] beside an existing collision-mode
/// control instead of mounting this panel in the inspector.
class MoveModeHonestyPanel extends StatelessWidget {
  const MoveModeHonestyPanel({
    super.key,
    required this.platform,
    required this.selectedMode,
    required this.onModeSelected,
  });

  final ClosedItemsPlatform platform;
  final String selectedMode;
  final ValueChanged<String> onModeSelected;

  @override
  Widget build(BuildContext context) {
    final min = platform.minTouchTarget;
    final drag = const doc.SelectionDragDisplay().present();
    final auto = drag.technique('autoClose');
    return Card(
      key: const Key('closed-move-mode-entry'),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ShellHwcodecBezierDip4PanelsI18n.of(context).closedMoveModeTitle, key: const Key('closed-move-mode-title')),
            Wrap(
              spacing: 8,
              children: [
                for (final mode in const ['reject', 'overwrite', 'insert'])
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: min),
                    child: TextButton(
                      key: Key('closed-move-mode-$mode'),
                      onPressed: () => onModeSelected(mode),
                      child: Text(
                        selectedMode == mode ? '[$mode]' : mode,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              key: const Key('closed-move-mode-auto-close'),
              dense: true,
              enabled: false,
              leading: const Icon(Icons.block, size: 18),
              title: const Text('auto-close'),
              subtitle: Text(
                auto.reasonCode ?? doc.autoCloseNotInvented,
                key: const Key('closed-move-mode-auto-close-code'),
              ),
            ),
            Text(
              ShellHwcodecBezierDip4PanelsI18n.of(context).closedMoveModeHonesty,
              key: Key('closed-move-mode-note'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keyframes honesty: professional timeline shows registered-field rows; legacy timeline keeps channel-colored points.
class KeyframesHonestyNote extends StatelessWidget {
  const KeyframesHonestyNote({super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: Key('closed-keyframes-honesty'),
      dense: true,
      title: Text(ShellHwcodecBezierDip4PanelsI18n.of(context).closedKeyframesTitle),
      subtitle: Text(
        ShellHwcodecBezierDip4PanelsI18n.of(context).closedKeyframesHonesty,
      ),
    );
  }
}

/// Assembled honest entry shell for tests and inspector embedding.
class ClosedItemsEntryShell extends StatelessWidget {
  const ClosedItemsEntryShell({
    super.key,
    required this.controller,
    required this.platform,
    this.moveMode = 'reject',
    this.onMoveModeSelected,
    this.onEnterNested,
  });

  final ClosedItemsEntryController controller;
  final ClosedItemsPlatform platform;
  final String moveMode;
  final ValueChanged<String>? onMoveModeSelected;
  final VoidCallback? onEnterNested;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final nested = controller.nested;
        if (nested != null) {
          return NestedTimelineBreadcrumbSurface(
            state: nested,
            platform: platform,
            onReturn: controller.returnToParent,
          );
        }
        return ListView(
          key: const Key('closed-items-entry-shell'),
          padding: const EdgeInsets.all(8),
          children: [
            CompoundClipEntryPanel(
              platform: platform,
              onEnterNested: onEnterNested ?? () {},
            ),
            const SizedBox(height: 8),
            SpeedCurveHonestyPanel(
              platform: platform,
              expanded: controller.speedCurveExpanded,
              onExpandedChanged: controller.setSpeedCurveExpanded,
            ),
            const SizedBox(height: 8),
            const KeyframesHonestyNote(),
            const SizedBox(height: 8),
            MoveModeHonestyPanel(
              platform: platform,
              selectedMode: moveMode,
              onModeSelected: onMoveModeSelected ?? (_) {},
            ),
            if (controller.cutTransitionOpen &&
                controller.selectedCutId != null) ...[
              const SizedBox(height: 8),
              CutPointTransitionPanel(
                platform: platform,
                cutId: controller.selectedCutId!,
                onClose: controller.closeCutTransition,
              ),
            ],
          ],
        );
      },
    );
  }
}
