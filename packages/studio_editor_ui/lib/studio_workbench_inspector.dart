/// Right inspector for the four-zone editing bay.
/// This library does not import dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/workbench_live_preview.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

class WorkbenchInspector extends StatelessWidget {
  const WorkbenchInspector({
    super.key,
    required this.controller,
    this.panelControllers,
  });

  final StudioWorkbenchController controller;
  final ShellPanelControllers? panelControllers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const Key('workbench-inspector'),
      color: theme.colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              children: [
                for (final tab in WorkbenchInspectorTab.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ChoiceChip(
                      key: Key(tab.keyName),
                      label: Text(tab.label),
                      selected: controller.inspectorTab == tab,
                      onSelected: (_) => controller.selectInspectorTab(tab),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: theme.dividerColor),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [_body(context)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    switch (controller.inspectorTab) {
      case WorkbenchInspectorTab.transform:
        return _TransformTab(controller: controller);
      case WorkbenchInspectorTab.color:
        return _ColorTab(controller: controller);
      case WorkbenchInspectorTab.audio:
        return _AudioTab(controller: controller);
      case WorkbenchInspectorTab.captions:
        return _CaptionsTab(controller: controller);
      case WorkbenchInspectorTab.motion:
        return _MotionTab(controller: controller);
      case WorkbenchInspectorTab.capabilities:
        return _CapabilitiesTab(
          controller: controller,
          panelControllers: panelControllers,
        );
    }
  }
}

class _TransformTab extends StatelessWidget {
  const _TransformTab({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final t = controller.transform;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Transform'),
        EditingBayParameterRow(
          label: 'Selected',
          value: controller.selectedClip?.label ?? 'None',
        ),
        WorkbenchSteppedSlider(
          key: const Key('workbench-param-scale'),
          label: 'Scale',
          value: t.scale,
          min: 10,
          max: 400,
          step: 1,
          suffix: '%',
          onChanged: (v) => controller.setTransform(scale: v),
          channel: AdmittedKeyframeChannel.transform2d,
          hasKeyframe: controller.clipHasChannel(
            AdmittedKeyframeChannel.transform2d,
          ),
          onToggleKeyframe: () =>
              controller.toggleKeyframe(AdmittedKeyframeChannel.transform2d),
        ),
        WorkbenchSteppedSlider(
          key: const Key('workbench-param-rotation'),
          label: 'Rotation',
          value: t.rotation,
          min: -180,
          max: 180,
          step: 1,
          suffix: '°',
          onChanged: (v) => controller.setTransform(rotation: v),
        ),
        WorkbenchSteppedSlider(
          key: const Key('workbench-param-position-x'),
          label: 'Position X',
          value: t.positionX,
          min: -200,
          max: 200,
          step: 1,
          onChanged: (v) => controller.setTransform(positionX: v),
        ),
        WorkbenchSteppedSlider(
          key: const Key('workbench-param-position-y'),
          label: 'Position Y',
          value: t.positionY,
          min: -200,
          max: 200,
          step: 1,
          onChanged: (v) => controller.setTransform(positionY: v),
        ),
        WorkbenchSteppedSlider(
          key: const Key('workbench-param-opacity'),
          label: 'Opacity',
          value: t.opacity,
          min: 0,
          max: 100,
          step: 1,
          suffix: '%',
          onChanged: (v) => controller.setTransform(opacity: v),
          channel: AdmittedKeyframeChannel.opacity,
          hasKeyframe: controller.clipHasChannel(
            AdmittedKeyframeChannel.opacity,
          ),
          onToggleKeyframe: () =>
              controller.toggleKeyframe(AdmittedKeyframeChannel.opacity),
        ),
      ],
    );
  }
}

class _ColorTab extends StatelessWidget {
  const _ColorTab({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Color and filters'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Filter LUT application is a local preview. A packed starter '
            'LUT must be chosen from the Filters rail. GPU color runtime '
            'and I-059 export qualification are not claimed here.',
          ),
        ),
        EditingBayActionButton(
          key: const Key('workbench-open-filters'),
          label: 'Open filter library',
          onPressed: () {
            controller.selectRail(WorkbenchRailDestination.filters);
            controller.selectInspectorTab(WorkbenchInspectorTab.color);
          },
        ),
        LiveFilterPreviewControls(controller: controller),
      ],
    );
  }
}

class _AudioTab extends StatelessWidget {
  const _AudioTab({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Audio and loudness'),
        WorkbenchSteppedSlider(
          key: const Key('workbench-param-gain'),
          label: 'Clip gain',
          value: controller.transform.gainDb,
          min: -24,
          max: 12,
          step: 0.5,
          suffix: ' dB',
          onChanged: (v) => controller.setTransform(gainDb: v),
          channel: AdmittedKeyframeChannel.gain,
          hasKeyframe: controller.clipHasChannel(
            AdmittedKeyframeChannel.gain,
          ),
          onToggleKeyframe: () =>
              controller.toggleKeyframe(AdmittedKeyframeChannel.gain),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Loudness limiter stays in the official audio panel. No automatic '
            'audio fade is added when a luma wipe or dissolve is present.',
          ),
        ),
        EditingBayActionButton(
          key: const Key('workbench-open-loudness'),
          label: 'Open loudness panel',
          onPressed: () {
            controller.selectToolPanel(EditingBayPanelId.audioLoudness);
          },
        ),
      ],
    );
  }
}

class _CaptionsTab extends StatelessWidget {
  const _CaptionsTab({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final clip = controller.selectedClip;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Captions and lettering'),
        EditingBayParameterRow(
          label: 'Active cue',
          value: clip?.label ?? 'None',
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Caption style presets are layout contracts from the starter '
            'library. No third-party font file is embedded.',
          ),
        ),
        EditingBayActionButton(
          key: const Key('workbench-open-captions'),
          label: 'Open caption styles',
          onPressed: () {
            controller.selectRail(WorkbenchRailDestination.captions);
          },
        ),
        LiveCaptionPreviewControls(controller: controller),
      ],
    );
  }
}

class _MotionTab extends StatelessWidget {
  const _MotionTab({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final clip = controller.selectedClip;
    final marks = clip?.keyframes ?? const <AdmittedKeyframeMark>[];
    final transitions = [
      for (final track in controller.tracks)
        for (final tx in track.transitions)
          AdmittedTransitionMark(
            kind: tx.kind,
            startSeconds: tx.startFrame / controller.fps,
            endSeconds: tx.endFrame / controller.fps,
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Keyframes and transitions'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(
            spacing: 4,
            children: [
              for (final channel in AdmittedKeyframeChannel.values)
                WorkbenchKeyframeButton(
                  channel: channel,
                  selected: controller.clipHasChannel(channel),
                  onPressed: () => controller.toggleKeyframe(channel),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: AdmittedMotionLane(
            key: const Key('workbench-motion-lane'),
            startSeconds: 0,
            endSeconds: controller.durationFrames / controller.fps,
            keyframes: marks,
            transitions: transitions,
          ),
        ),
        LiveTransitionPreviewControls(controller: controller),
        KeyframeCurveInspector(controller: controller),
      ],
    );
  }
}

class _CapabilitiesTab extends StatelessWidget {
  const _CapabilitiesTab({required this.controller, this.panelControllers});

  final StudioWorkbenchController controller;
  final ShellPanelControllers? panelControllers;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Capability panels'),
        for (final panel in EditingBayPanelId.values)
          ListTile(
            key: Key('workbench-inspector-tool-${panel.panelKey}'),
            leading: EditingBayPanelIcon(panel),
            title: Text(panel.title),
            selected: controller.selectedToolPanel == panel,
            onTap: () => controller.selectToolPanel(panel),
          ),
        if (controller.selectedToolPanel != null && panelControllers != null)
          panelControllers!.buildPanel(
            featureEntryForPanel(controller.selectedToolPanel!),
          ),
      ],
    );
  }
}

/// Label + slider + numeric stepper + optional admitted-keyframe toggle.
class WorkbenchSteppedSlider extends StatelessWidget {
  const WorkbenchSteppedSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
    this.suffix = '',
    this.channel,
    this.hasKeyframe = false,
    this.onToggleKeyframe,
  });

  final String label;
  final double value, min, max, step;
  final String suffix;
  final ValueChanged<double> onChanged;
  final AdmittedKeyframeChannel? channel;
  final bool hasKeyframe;
  final VoidCallback? onToggleKeyframe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final display = step < 1
        ? value.toStringAsFixed(1)
        : value.round().toString();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 88,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge,
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: minTouchLogicalPx,
                  minHeight: minTouchLogicalPx,
                ),
                child: IconButton(
                  tooltip: 'Decrease $label',
                  onPressed: () =>
                      onChanged((value - step).clamp(min, max).toDouble()),
                  icon: const Icon(Icons.remove),
                ),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  '$display$suffix',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge,
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: minTouchLogicalPx,
                  minHeight: minTouchLogicalPx,
                ),
                child: IconButton(
                  tooltip: 'Increase $label',
                  onPressed: () =>
                      onChanged((value + step).clamp(min, max).toDouble()),
                  icon: const Icon(Icons.add),
                ),
              ),
              if (channel != null && onToggleKeyframe != null)
                WorkbenchKeyframeButton(
                  channel: channel!,
                  selected: hasKeyframe,
                  onPressed: onToggleKeyframe!,
                ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Diamond / square / triangle keyframe toggle for admitted channels.
class WorkbenchKeyframeButton extends StatelessWidget {
  const WorkbenchKeyframeButton({
    super.key,
    required this.channel,
    required this.selected,
    required this.onPressed,
  });

  final AdmittedKeyframeChannel channel;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final shape = MotionLanguageLegend.shapeForChannel(channel);
    final tooltip = selected
        ? 'Remove ${channel.label}'
        : 'Add ${channel.label}';
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: minTouchLogicalPx,
        minHeight: minTouchLogicalPx,
      ),
      child: WorkbenchPulse(
        serial: selected ? 1 : 0,
        emphasis: true,
        child: IconButton(
        key: Key('workbench-keyframe-${channel.id}'),
        isSelected: selected,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: CustomPaint(
          size: const Size(16, 16),
          painter: _KeyframeShapePainter(
            shape: shape,
            color: Color(MotionLanguageLegend.colorForChannel(channel)),
            filled: selected,
          ),
        ),
        ),
      ),
    );
  }
}

class _KeyframeShapePainter extends CustomPainter {
  const _KeyframeShapePainter({
    required this.shape,
    required this.color,
    required this.filled,
  });

  final String shape;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    switch (shape) {
      case 'diamond':
        final path = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r, c.dy)
          ..close();
        canvas.drawPath(path, paint);
      case 'square':
        canvas.drawRect(
          Rect.fromCenter(center: c, width: r * 2, height: r * 2),
          paint,
        );
      case 'triangle':
        final path = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy + r)
          ..lineTo(c.dx - r, c.dy + r)
          ..close();
        canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _KeyframeShapePainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.color != color ||
      oldDelegate.filled != filled;
}
