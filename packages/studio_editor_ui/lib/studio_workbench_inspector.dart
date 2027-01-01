/// Right inspector for the four-zone editing bay.
/// This library does not import dart:io.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_art_inspector_4panels_i18n.dart';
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
          transactionController: controller,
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
          transactionController: controller,
        ),
        WorkbenchSteppedSlider(
          key: const Key('workbench-param-position-x'),
          label: 'Position X',
          value: t.positionX,
          min: -200,
          max: 200,
          step: 1,
          onChanged: (v) => controller.setTransform(positionX: v),
          transactionController: controller,
        ),
        WorkbenchSteppedSlider(
          key: const Key('workbench-param-position-y'),
          label: 'Position Y',
          value: t.positionY,
          min: -200,
          max: 200,
          step: 1,
          onChanged: (v) => controller.setTransform(positionY: v),
          transactionController: controller,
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
          transactionController: controller,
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
          hasKeyframe: controller.clipHasChannel(AdmittedKeyframeChannel.gain),
          onToggleKeyframe: () =>
              controller.toggleKeyframe(AdmittedKeyframeChannel.gain),
          transactionController: controller,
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

enum _SliderMode { idle, owned, borrowed, suppressed }

/// Per-controller coordination slot: which inspector slider owns the current
/// transaction, and a close deferred from [State.dispose].
class _InspectorSliderSlot {
  Object? owner;
  _DeferredSliderClose? pending;
}

class _DeferredSliderClose {
  _DeferredSliderClose({
    required this.controller,
    required this.mode,
    required this.label,
    required this.initial,
  });

  final StudioWorkbenchController controller;
  final _SliderMode mode;
  final String label;
  final WorkbenchTransform initial;

  void run() {
    if (mode != _SliderMode.owned) return;
    if (!controller.hasActivePanelSession ||
        controller.activePanelSessionLabel != label) {
      return;
    }
    if (_sameTransform(controller.transform, initial)) {
      _cancelKeepingPlayhead(controller);
    } else {
      controller.applyPanelSession();
    }
  }
}

final Expando<_InspectorSliderSlot> _inspectorSliderSlots =
    Expando<_InspectorSliderSlot>('inspectorSliderSlots');

_InspectorSliderSlot _slotFor(StudioWorkbenchController controller) {
  final existing = _inspectorSliderSlots[controller];
  if (existing != null) return existing;
  final created = _InspectorSliderSlot();
  _inspectorSliderSlots[controller] = created;
  return created;
}

void _flushPendingClose(StudioWorkbenchController controller) {
  final slot = _inspectorSliderSlots[controller];
  final pending = slot?.pending;
  if (slot == null || pending == null) return;
  slot.pending = null;
  pending.run();
}

bool _sameTransform(WorkbenchTransform a, WorkbenchTransform b) =>
    a.scale == b.scale &&
    a.rotation == b.rotation &&
    a.positionX == b.positionX &&
    a.positionY == b.positionY &&
    a.opacity == b.opacity &&
    a.gainDb == b.gainDb;

/// Cancels the active session without moving the playhead (剪映 keeps the
/// playhead where the user left it when a drag is cancelled).
void _cancelKeepingPlayhead(StudioWorkbenchController controller) {
  final playhead = controller.playheadFrame;
  controller.cancelPanelSession();
  if (controller.playheadFrame != playhead) {
    controller.seekToFrame(playhead);
  }
}

const Set<String> _knownSliderLabels = <String>{
  'Scale',
  'Rotation',
  'Position X',
  'Position Y',
  'Opacity',
  'Clip gain',
};

// Localized slider names are provided by `m66SliderName` in
// `workbench_art_inspector_4panels_i18n.dart`.

double _readSliderParam(
  StudioWorkbenchController controller,
  String label,
  double fallback,
) {
  final t = controller.transform;
  switch (label) {
    case 'Scale':
      return t.scale;
    case 'Rotation':
      return t.rotation;
    case 'Position X':
      return t.positionX;
    case 'Position Y':
      return t.positionY;
    case 'Opacity':
      return t.opacity;
    case 'Clip gain':
      return t.gainDb;
  }
  return fallback;
}

double _transformParam(WorkbenchTransform t, String label, double fallback) {
  switch (label) {
    case 'Scale':
      return t.scale;
    case 'Rotation':
      return t.rotation;
    case 'Position X':
      return t.positionX;
    case 'Position Y':
      return t.positionY;
    case 'Opacity':
      return t.opacity;
    case 'Clip gain':
      return t.gainDb;
  }
  return fallback;
}

void _writeSliderParam(
  StudioWorkbenchController controller,
  String label,
  double value,
) {
  switch (label) {
    case 'Scale':
      controller.setTransform(scale: value);
    case 'Rotation':
      controller.setTransform(rotation: value);
    case 'Position X':
      controller.setTransform(positionX: value);
    case 'Position Y':
      controller.setTransform(positionY: value);
    case 'Opacity':
      controller.setTransform(opacity: value);
    case 'Clip gain':
      controller.setTransform(gainDb: value);
  }
}

/// Label + slider + numeric stepper + optional admitted-keyframe toggle.
///
/// When [transactionController] is provided, one continuous drag (or one
/// keyboard / button / semantics step) becomes a single undo entry by wrapping
/// it in the controller's panel session. Without it the widget keeps its
/// original direct-callback behavior.
class WorkbenchSteppedSlider extends StatefulWidget {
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
    this.transactionController,
  });

  final String label;
  final double value, min, max, step;
  final String suffix;
  final ValueChanged<double> onChanged;
  final AdmittedKeyframeChannel? channel;
  final bool hasKeyframe;
  final VoidCallback? onToggleKeyframe;
  final StudioWorkbenchController? transactionController;

  @override
  State<WorkbenchSteppedSlider> createState() => _WorkbenchSteppedSliderState();
}

class _WorkbenchSteppedSliderState extends State<WorkbenchSteppedSlider> {
  _SliderMode _mode = _SliderMode.idle;
  StudioWorkbenchController? _captured;
  WorkbenchTransform? _initial;
  WorkbenchInspectorTab? _startTab;
  String _actionLabel = '';
  int _ownWrites = 0;
  bool _writingSelf = false;
  bool _listening = false;
  bool _pointerActive = false;
  LogicalKeyboardKey? _keyboardKey;
  ValueChanged<double>? _capturedOnChanged;
  String? _feedback;
  late final FocusNode _focusNode;

  bool get _transactional => widget.transactionController != null;

  String get _dragLabel => m66SliderDragLabel(
    m66LocaleOf(context),
    rawLabel: widget.label,
    isKnown: _knownSliderLabels.contains(widget.label),
  );

  String get _discreteLabel => m66SliderDiscreteLabel(
    m66LocaleOf(context),
    rawLabel: widget.label,
    isKnown: _knownSliderLabels.contains(widget.label),
  );

  String _idleHintFor(BuildContext ctx) =>
      m66SliderIdleHint(m66LocaleOf(ctx), widget.label);

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(debugLabel: 'WorkbenchSteppedSlider');
    _focusNode.onKeyEvent = _handleNodeKey;
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant WorkbenchSteppedSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transactionController != widget.transactionController ||
        oldWidget.label != widget.label) {
      final interacting =
          _pointerActive || _keyboardKey != null || _mode != _SliderMode.idle;
      if (_mode == _SliderMode.owned || _mode == _SliderMode.borrowed) {
        _deferClose();
      } else {
        _releaseOwnership();
      }
      _mode = interacting ? _SliderMode.suppressed : _SliderMode.idle;
      _keyboardKey = null;
    }
  }

  @override
  void dispose() {
    if (_mode == _SliderMode.owned || _mode == _SliderMode.borrowed) {
      _deferClose();
    } else {
      _releaseOwnership();
    }
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- helpers

  double _currentValue() {
    final controller = _captured ?? widget.transactionController;
    if (controller == null) return widget.value;
    return _readSliderParam(controller, widget.label, widget.value);
  }

  String _format(double v) {
    final display = widget.step < 1
        ? v.toStringAsFixed(1)
        : v.round().toString();
    return display + widget.suffix;
  }

  void _releaseOwnership() {
    final controller = _captured;
    if (_listening && controller != null) {
      controller.removeListener(_onControllerChanged);
    }
    _listening = false;
    if (controller != null) {
      final slot = _inspectorSliderSlots[controller];
      if (slot != null && identical(slot.owner, this)) slot.owner = null;
    }
  }

  bool get _gestureActive => _pointerActive || _keyboardKey != null;

  // ------------------------------------------------------------ lifecycle

  void _start(String actionLabel) {
    final controller = widget.transactionController;
    if (controller == null) return;
    _flushPendingClose(controller);
    if (_mode == _SliderMode.owned || _mode == _SliderMode.borrowed) return;
    if (_mode == _SliderMode.suppressed) return;
    final slot = _slotFor(controller);
    if (slot.owner != null && !identical(slot.owner, this)) {
      _mode = _SliderMode.suppressed;
      return;
    }
    _captured = controller;
    _initial = controller.transform;
    _startTab = controller.inspectorTab;
    _actionLabel = actionLabel;
    _ownWrites = 0;
    _capturedOnChanged = widget.onChanged;
    if (controller.hasActivePanelSession) {
      _mode = _SliderMode.borrowed;
    } else {
      controller.beginPanelSession(label: actionLabel);
      _mode = _SliderMode.owned;
    }
    slot.owner = this;
    if (!_listening) {
      controller.addListener(_onControllerChanged);
      _listening = true;
    }
  }

  void _write(double value) {
    if (_mode == _SliderMode.suppressed) return;
    if (_mode == _SliderMode.idle) {
      _discrete(value, _discreteLabel);
      return;
    }
    if (!value.isFinite) return;
    final clamped = value.clamp(widget.min, widget.max).toDouble();
    if (_currentValue() == clamped) return;
    final callback = _capturedOnChanged;
    if (callback == null) return;
    _writingSelf = true;
    try {
      callback(clamped);
      _ownWrites += 1;
    } finally {
      _writingSelf = false;
    }
  }

  void _finish({bool rollback = false}) {
    if (_mode == _SliderMode.suppressed) {
      _mode = _SliderMode.idle;
      return;
    }
    if (_mode == _SliderMode.idle) return;
    _closeOwned(rollback: rollback);
  }

  void _closeOwned({required bool rollback}) {
    final mode = _mode;
    final controller = _captured;
    final initial = _initial;
    final label = _actionLabel;
    _mode = _SliderMode.idle;
    _releaseOwnership();
    if (controller == null || initial == null) return;
    if (mode == _SliderMode.borrowed) {
      if (rollback && _knownSliderLabels.contains(widget.label)) {
        final start = _transformParam(initial, widget.label, widget.value);
        if (_readSliderParam(controller, widget.label, start) != start) {
          _writingSelf = true;
          try {
            _writeSliderParam(controller, widget.label, start);
          } finally {
            _writingSelf = false;
          }
        }
      }
      if (mounted) {
        setState(() {
          _feedback = rollback
              ? m66SliderCancelled(m66LocaleOf(context), label)
              : _describeTransforms(label, initial, controller.transform);
        });
      }
      return;
    }
    if (mode != _SliderMode.owned) return;
    if (!controller.hasActivePanelSession ||
        controller.activePanelSessionLabel != label) {
      return;
    }
    final netZero = _sameTransform(controller.transform, initial);
    if (rollback || netZero) {
      _cancelKeepingPlayhead(controller);
      if (mounted) {
        setState(() {
          _feedback = rollback ? m66SliderCancelled(m66LocaleOf(context), label) : null;
        });
      }
    } else {
      final after = controller.transform;
      controller.applyPanelSession();
      if (mounted) {
        setState(() {
          _feedback = _describeTransforms(label, initial, after);
        });
      }
    }
  }

  String _describeTransforms(
    String label,
    WorkbenchTransform initial,
    WorkbenchTransform after,
  ) {
    final from = _transformParam(initial, widget.label, widget.value);
    final to = _transformParam(after, widget.label, widget.value);
    return '$label：${_format(from)} → ${_format(to)}';
  }

  /// Hands an unfinished transaction to the controller slot and closes it in a
  /// microtask, so no listener is notified while the tree is locked.
  void _deferClose() {
    final controller = _captured;
    final initial = _initial;
    final mode = _mode;
    final label = _actionLabel;
    _releaseOwnership();
    _mode = _SliderMode.idle;
    if (controller == null || initial == null) return;
    final slot = _slotFor(controller);
    final pending = _DeferredSliderClose(
      controller: controller,
      mode: mode,
      label: label,
      initial: initial,
    );
    slot.pending = pending;
    scheduleMicrotask(() {
      if (identical(slot.pending, pending)) {
        slot.pending = null;
        pending.run();
      }
    });
  }

  void _onControllerChanged() {
    if (_writingSelf) return;
    final controller = _captured;
    if (controller == null) return;
    if (_mode == _SliderMode.owned) {
      if (!controller.hasActivePanelSession ||
          controller.activePanelSessionLabel != _actionLabel) {
        // Someone else applied or cancelled our session. Drop ownership
        // without touching whatever session may be active now.
        _releaseOwnership();
        _mode = _gestureActive ? _SliderMode.suppressed : _SliderMode.idle;
        return;
      }
      if (controller.activePanelSessionOpCount > _ownWrites ||
          controller.inspectorTab != _startTab) {
        final keepSuppressing = _gestureActive;
        _closeOwned(rollback: false);
        if (keepSuppressing) _mode = _SliderMode.suppressed;
        if (mounted) setState(() {});
      }
    } else if (_mode == _SliderMode.borrowed) {
      if (!controller.hasActivePanelSession ||
          controller.inspectorTab != _startTab) {
        _releaseOwnership();
        _mode = _gestureActive ? _SliderMode.suppressed : _SliderMode.idle;
      }
    }
  }

  void _discrete(double value, String label) {
    final controller = widget.transactionController;
    if (controller == null) {
      widget.onChanged(value);
      return;
    }
    _flushPendingClose(controller);
    if (_mode == _SliderMode.suppressed) return;
    if (_mode == _SliderMode.owned || _mode == _SliderMode.borrowed) return;
    if (!value.isFinite) return;
    final slot = _slotFor(controller);
    if (slot.owner != null && !identical(slot.owner, this)) return;
    final clamped = value.clamp(widget.min, widget.max).toDouble();
    final current = _readSliderParam(controller, widget.label, widget.value);
    if (clamped == current) return;
    _start(label);
    if (_mode != _SliderMode.owned && _mode != _SliderMode.borrowed) return;
    _write(clamped);
    _finish();
  }

  void _stepBy(double delta) {
    final controller = widget.transactionController;
    if (controller == null) return;
    final current = _readSliderParam(controller, widget.label, widget.value);
    final next = (current + delta).clamp(widget.min, widget.max).toDouble();
    if (_mode == _SliderMode.owned || _mode == _SliderMode.borrowed) {
      _write(next);
      if (mounted) setState(() {});
      return;
    }
    _discrete(next, _discreteLabel);
  }

  void _buttonStep(double direction) {
    final controller = widget.transactionController;
    if (controller == null) {
      widget.onChanged(
        (widget.value + direction * widget.step)
            .clamp(widget.min, widget.max)
            .toDouble(),
      );
      return;
    }
    _flushPendingClose(controller);
    final current = _readSliderParam(controller, widget.label, widget.value);
    final next = (current + direction * widget.step)
        .clamp(widget.min, widget.max)
        .toDouble();
    if (next == current) return;
    _discrete(next, _discreteLabel);
  }

  // ------------------------------------------------------------- pointer

  void _onChangeStart(double value) {
    _endKeyboard();
    _pointerActive = true;
    _start(_dragLabel);
    _focusNode.requestFocus();
  }

  void _onSliderChanged(double value) {
    _write(value);
  }

  void _onChangeEnd(double value) {
    _pointerActive = false;
    _finish();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _pointerActive = false;
    if (_mode == _SliderMode.suppressed) {
      _mode = _SliderMode.idle;
      return;
    }
    _finish();
  }

  // ------------------------------------------------------------ keyboard

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) _endKeyboard();
    if (mounted) setState(() {});
  }

  void _endKeyboard() {
    if (_keyboardKey == null) return;
    _keyboardKey = null;
    _finish();
  }

  bool get _hasActiveInteraction =>
      _mode == _SliderMode.owned ||
      _mode == _SliderMode.borrowed ||
      _keyboardKey != null;

  void _cancelInteraction() {
    final pointerWasActive = _pointerActive;
    _keyboardKey = null;
    if (_mode == _SliderMode.owned || _mode == _SliderMode.borrowed) {
      _closeOwned(rollback: true);
    }
    // Ignore the rest of the same pointer gesture.
    if (pointerWasActive) _mode = _SliderMode.suppressed;
    if (mounted) setState(() {});
  }

  KeyEventResult _handleNodeKey(FocusNode node, KeyEvent event) {
    if (!_transactional) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (!_hasActiveInteraction) return KeyEventResult.ignored;
      if (event is KeyDownEvent) _cancelInteraction();
      return KeyEventResult.handled;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final isArrow =
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown;
    if (!isArrow) return KeyEventResult.ignored;

    if (event is KeyUpEvent) {
      final wasOurs = _keyboardKey == key;
      if (wasOurs) _endKeyboard();
      return wasOurs ? KeyEventResult.handled : KeyEventResult.ignored;
    }

    final rtl = Directionality.of(context) == TextDirection.rtl;
    final magnitude = widget.step * (keyboard.isShiftPressed ? 10 : 1);
    double delta;
    if (key == LogicalKeyboardKey.arrowUp) {
      delta = magnitude;
    } else if (key == LogicalKeyboardKey.arrowDown) {
      delta = -magnitude;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      delta = rtl ? -magnitude : magnitude;
    } else {
      delta = rtl ? magnitude : -magnitude;
    }

    if (event is KeyRepeatEvent) {
      if (_keyboardKey == key) _stepBy(delta);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent) {
      if (_keyboardKey != null && _keyboardKey != key) _endKeyboard();
      if (_pointerActive) return KeyEventResult.handled;
      if (_keyboardKey == key) return KeyEventResult.handled;
      final controller = widget.transactionController!;
      _flushPendingClose(controller);
      if (_mode == _SliderMode.suppressed) return KeyEventResult.handled;
      final slot = _slotFor(controller);
      if (slot.owner != null && !identical(slot.owner, this)) {
        return KeyEventResult.handled;
      }
      _keyboardKey = key;
      _start(_discreteLabel);
      _stepBy(delta);
      return KeyEventResult.handled;
    }
    return KeyEventResult.handled;
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    if (!_transactional) return _buildLegacy(context);
    return _buildTransactional(context);
  }

  Widget _stepButtons({
    required VoidCallback onDecrease,
    required VoidCallback onIncrease,
    required String display,
    TextStyle? textStyle,
  }) {
    final style = textStyle ?? Theme.of(context).textTheme.labelLarge;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 88,
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: minTouchLogicalPx,
            minHeight: minTouchLogicalPx,
          ),
          child: IconButton(
            tooltip: 'Decrease ${widget.label}',
            onPressed: onDecrease,
            icon: const Icon(Icons.remove),
          ),
        ),
        SizedBox(
          width: 64,
          child: Directionality(
            key: const Key('m66_workbench_inspector_technical_ltr'),
            textDirection: TextDirection.ltr,
            child: Text(
              display + widget.suffix,
              textAlign: TextAlign.center,
              style: style,
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: minTouchLogicalPx,
            minHeight: minTouchLogicalPx,
          ),
          child: IconButton(
            tooltip: 'Increase ${widget.label}',
            onPressed: onIncrease,
            icon: const Icon(Icons.add),
          ),
        ),
        if (widget.channel != null && widget.onToggleKeyframe != null)
          WorkbenchKeyframeButton(
            channel: widget.channel!,
            selected: widget.hasKeyframe,
            onPressed: widget.onToggleKeyframe!,
          ),
      ],
    );
  }

  Widget _buildLegacy(BuildContext context) {
    final value = widget.value;
    final display = widget.step < 1
        ? value.toStringAsFixed(1)
        : value.round().toString();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _stepButtons(
            display: display,
            onDecrease: () => widget.onChanged(
              (value - widget.step).clamp(widget.min, widget.max).toDouble(),
            ),
            onIncrease: () => widget.onChanged(
              (value + widget.step).clamp(widget.min, widget.max).toDouble(),
            ),
          ),
          Slider(
            value: value.clamp(widget.min, widget.max),
            min: widget.min,
            max: widget.max,
            onChanged: widget.onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildTransactional(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final value = widget.value;
    final display = widget.step < 1
        ? value.toStringAsFixed(1)
        : value.round().toString();
    final primary = TextStyle(color: Color(palette.textPrimary));
    final labelStyle =
        Theme.of(context).textTheme.labelLarge?.merge(primary) ?? primary;
    final current = value.clamp(widget.min, widget.max).toDouble();
    final increased = (current + widget.step)
        .clamp(widget.min, widget.max)
        .toDouble();
    final decreased = (current - widget.step)
        .clamp(widget.min, widget.max)
        .toDouble();

    final slider = Slider(
      value: current,
      min: widget.min,
      max: widget.max,
      focusNode: _focusNode,
      activeColor: Color(palette.accent),
      inactiveColor: Color(palette.hairline),
      onChangeStart: _onChangeStart,
      onChanged: _onSliderChanged,
      onChangeEnd: _onChangeEnd,
    );

    final sliderTheme = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        overlayColor: Color(palette.focusRing).withValues(alpha: 0.16),
      ),
      child: slider,
    );

    final semantics = Semantics(
      container: true,
      slider: true,
      enabled: true,
      focusable: true,
      focused: _focusNode.hasFocus,
      label: m66SliderName(m66LocaleOf(context), widget.label),
      hint: _feedback ?? _idleHintFor(context),
      value: display + widget.suffix,
      increasedValue: _format(increased),
      decreasedValue: _format(decreased),
      onIncrease: current < widget.max
          ? () => _discrete(increased, _discreteLabel)
          : null,
      onDecrease: current > widget.min
          ? () => _discrete(decreased, _discreteLabel)
          : null,
      onFocus: _focusNode.requestFocus,
      child: ExcludeSemantics(child: sliderTheme),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _stepButtons(
            display: display,
            textStyle: labelStyle,
            onDecrease: () => _buttonStep(-1),
            onIncrease: () => _buttonStep(1),
          ),
          Listener(
            onPointerCancel: _onPointerCancel,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: _handleNodeKey,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: MergeSemantics(child: semantics),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              _feedback ?? _idleHintFor(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Color(palette.textSecondary)),
            ),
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
