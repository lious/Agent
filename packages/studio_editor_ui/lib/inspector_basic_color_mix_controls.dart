// P0 UI Batch 6 Slice 2 (2026-12-18) + Slice M20 (2026-12-25):
// Inline Inspector controls for SetClipTransform, SetClipCrop (picture crop only),
// SetOpacityKeyframe/RemoveOpacityKeyframe, SetClipColorBasic, and SetMasterAudio.
// Pure Flutter/Dart (zero dart:io/dart:ffi), dark editing bay tokens & >= 48x48 dp targets.
import 'package:material_ui/material_ui.dart';

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_inspector_task_play_3panels_i18n.dart';

class InspectorBasicTransformCropOpacityControls extends StatefulWidget {
  const InspectorBasicTransformCropOpacityControls({
    super.key,
    required this.controller,
  });

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorBasicTransformCropOpacityControls> createState() =>
      _InspectorBasicTransformCropOpacityControlsState();
}

class _InspectorBasicTransformCropOpacityControlsState
    extends State<InspectorBasicTransformCropOpacityControls> {
  double _tx = 0.0;
  double _ty = 0.0;
  double _scale = 1.0;
  double _rotDeg = 0.0;
  String? _tfError;

  double _cropLeft = 0.0;
  double _cropTop = 0.0;
  double _cropRight = 1.0;
  double _cropBottom = 1.0;
  String? _cropError;

  int _opFrame = 0;
  double _opValue = 1.0;
  String? _opError;

  bool get _isTransformDefault =>
      _tx == 0.0 && _ty == 0.0 && _scale == 1.0 && _rotDeg == 0.0;

  bool get _isCropDefault =>
      _cropLeft == 0.0 &&
      _cropRight == 1.0 &&
      _cropTop == 0.0 &&
      _cropBottom == 1.0;

  String _transformStatusLabel(Workbench3PanelsI18n i18n) {
    if (_isTransformDefault) return i18n.defaultScale100;
    final pct = (_scale * 100).round();
    final rot = _rotDeg.round();
    return '$pct% · $rot°';
  }

  String _cropStatusLabel(Workbench3PanelsI18n i18n) {
    if (_isCropDefault) return i18n.noCrop;
    if (_cropTop == 0.12 && _cropBottom == 0.88 && _cropLeft == 0 && _cropRight == 1) {
      return i18n.crop239;
    }
    return i18n.cropped;
  }

  String get _opacityStatusLabel => '${_opFrame}f · ${(_opValue * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final clipId = c.session.selected.firstOrNull?.id;
    if (clipId == null) return const SizedBox.shrink();
    final i18n = Workbench3PanelsI18n.of(context);
    final palette = EditingBayPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _editingBaySectionCard(
          key: const Key('inspector-transform-section'),
          title: i18n.transformTitle,
          statusBadgeKey: const Key('inspector-transform-status-badge'),
          statusLabel: _transformStatusLabel(i18n),
          statusColor: _isTransformDefault
              ? Color(EditingBayPalette.of(context).textSecondary)
              : Color(EditingBayPalette.of(context).accent),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Directionality(
                  key: const Key('m63_inspector_technical_ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${(_scale * 100).round()}% · ${_rotDeg.round()}°',
                    style: TextStyle(
                      color: Color(palette.textSecondary),
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _touchChip(
                    key: const Key('inspector-transform-preset-reset'),
                    label: i18n.resetCenter,
                    selected: _isTransformDefault,
                    onSelected: (_) => setState(() {
                      _tx = 0.0;
                      _ty = 0.0;
                      _scale = 1.0;
                      _rotDeg = 0.0;
                    }),
                  ),
                  _touchChip(
                    key: const Key('inspector-transform-preset-pip'),
                    label: i18n.pip50,
                    selected: _scale == 0.5 && _tx == 0.25 && _ty == -0.25,
                    onSelected: (_) => setState(() {
                      _tx = 0.25;
                      _ty = -0.25;
                      _scale = 0.5;
                      _rotDeg = 0.0;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _doubleSlider(
                key: const Key('inspector-transform-scale-slider'),
                label: i18n.scaleLabel,
                valueText: '${_scale.toStringAsFixed(2)}x',
                value: _scale,
                min: 0.1,
                max: 3.0,
                onChanged: (v) => setState(() => _scale = v),
              ),
              _doubleSlider(
                key: const Key('inspector-transform-rot-slider'),
                label: i18n.rotationLabel,
                valueText: '${_rotDeg.round()}°',
                value: _rotDeg,
                min: -180,
                max: 180,
                onChanged: (v) => setState(() => _rotDeg = v),
              ),
              const SizedBox(height: 4),
              _primaryActionButton(
                key: const Key('inspector-transform-apply'),
                label: i18n.applyTransform,
                onPressed: () {
                  final out = c.applyInspectorClipTransform(
                    clipId,
                    translateX: _tx,
                    translateY: _ty,
                    scaleX: _scale,
                    scaleY: _scale,
                    rotationDeg: _rotDeg,
                  );
                  setState(() => _tfError = out.ok ? null : out.message);
                },
              ),
              if (_tfError != null)
                _err(const Key('inspector-transform-error'), _tfError!),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _editingBaySectionCard(
          key: const Key('inspector-crop-section'),
          title: i18n.cropTitle,
          statusBadgeKey: const Key('inspector-crop-status-badge'),
          statusLabel: _cropStatusLabel(i18n),
          statusColor: _isCropDefault
              ? Color(EditingBayPalette.of(context).textSecondary)
              : Color(EditingBayPalette.of(context).statusInfo),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _touchChip(
                    key: const Key('inspector-crop-preset-full'),
                    label: i18n.noCrop,
                    selected: _isCropDefault,
                    onSelected: (_) => setState(() {
                      _cropLeft = 0.0;
                      _cropRight = 1.0;
                      _cropTop = 0.0;
                      _cropBottom = 1.0;
                    }),
                  ),
                  _touchChip(
                    key: const Key('inspector-crop-preset-cinematic'),
                    label: i18n.cinemaWide239,
                    selected: _cropTop == 0.12 && _cropBottom == 0.88,
                    onSelected: (_) => setState(() {
                      _cropLeft = 0.0;
                      _cropRight = 1.0;
                      _cropTop = 0.12;
                      _cropBottom = 0.88;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _doubleSlider(
                key: const Key('inspector-crop-left-slider'),
                label: i18n.leftEdge,
                valueText: '${(_cropLeft * 100).round()}%',
                value: _cropLeft,
                min: 0.0,
                max: 0.45,
                onChanged: (v) => setState(() => _cropLeft = v),
              ),
              _doubleSlider(
                key: const Key('inspector-crop-right-slider'),
                label: i18n.rightEdge,
                valueText: '${(_cropRight * 100).round()}%',
                value: _cropRight,
                min: 0.55,
                max: 1.0,
                onChanged: (v) => setState(() => _cropRight = v),
              ),
              const SizedBox(height: 4),
              _primaryActionButton(
                key: const Key('inspector-crop-apply'),
                label: i18n.applyCrop,
                onPressed: () {
                  final out = c.applyInspectorClipCrop(
                    clipId,
                    left: _cropLeft,
                    top: _cropTop,
                    right: _cropRight,
                    bottom: _cropBottom,
                  );
                  setState(() => _cropError = out.ok ? null : out.message);
                },
              ),
              if (_cropError != null)
                _err(const Key('inspector-crop-error'), _cropError!),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _editingBaySectionCard(
          key: const Key('inspector-opacity-kf-section'),
          title: i18n.opacityKeyframeTitle,
          statusBadgeKey: const Key('inspector-opacity-kf-status-badge'),
          statusLabel: _opacityStatusLabel,
          statusColor: _opValue < 1.0 || _opFrame > 0
              ? Color(EditingBayPalette.of(context).accent)
              : Color(EditingBayPalette.of(context).textSecondary),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _doubleSlider(
                key: const Key('inspector-opacity-kf-frame-slider'),
                label: i18n.framePosition,
                valueText: '${_opFrame}f',
                value: _opFrame.toDouble(),
                min: 0,
                max: 24,
                divisions: 24,
                onChanged: (v) => setState(() => _opFrame = v.round()),
              ),
              _doubleSlider(
                key: const Key('inspector-opacity-kf-value-slider'),
                label: i18n.opacityLabel,
                valueText: '${(_opValue * 100).round()}%',
                value: _opValue,
                min: 0.0,
                max: 1.0,
                divisions: 20,
                onChanged: (v) => setState(() => _opValue = v),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _primaryActionButton(
                    key: const Key('inspector-opacity-kf-apply'),
                    label: i18n.addKeyframe,
                    onPressed: () {
                      final out = c.applyInspectorOpacityKeyframe(
                        clipId,
                        frameIndex: _opFrame,
                        opacity: _opValue,
                      );
                      setState(() => _opError = out.ok ? null : out.message);
                    },
                  ),
                  _secondaryActionButton(
                    key: const Key('inspector-opacity-kf-remove'),
                    label: i18n.removeKeyframe,
                    onPressed: () {
                      final out = c.removeInspectorOpacityKeyframe(
                        clipId,
                        frameIndex: _opFrame,
                      );
                      setState(() => _opError = out.ok ? null : out.message);
                    },
                  ),
                ],
              ),
              if (_opError != null)
                _err(const Key('inspector-opacity-kf-error'), _opError!),
            ],
          ),
        ),
      ],
    );
  }
}

class InspectorBasicColorControls extends StatefulWidget {
  const InspectorBasicColorControls({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorBasicColorControls> createState() =>
      _InspectorBasicColorControlsState();
}

class _InspectorBasicColorControlsState
    extends State<InspectorBasicColorControls> {
  double _exposure = 0.0;
  double _contrast = 1.0;
  double _saturation = 1.0;
  String? _error;

  bool get _isNeutral =>
      _exposure == 0.0 && _contrast == 1.0 && _saturation == 1.0;

  String _colorStatusLabel(Workbench3PanelsI18n i18n) {
    if (_isNeutral) return i18n.originalClip;
    return i18n.adjustedEv(_exposure);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final clipId = c.session.selected.firstOrNull?.id;
    if (clipId == null) return const SizedBox.shrink();
    final i18n = Workbench3PanelsI18n.of(context);

    return _editingBaySectionCard(
      key: const Key('inspector-color-basic-section'),
      title: i18n.colorBasicTitle,
      statusBadgeKey: const Key('inspector-color-basic-status-badge'),
      statusLabel: _colorStatusLabel(i18n),
      statusColor: _isNeutral
          ? Color(EditingBayPalette.of(context).textSecondary)
          : Color(EditingBayPalette.of(context).accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchChip(
                key: const Key('inspector-color-basic-preset-neutral'),
                label: i18n.originalClip,
                selected: _isNeutral,
                onSelected: (_) => setState(() {
                  _exposure = 0.0;
                  _contrast = 1.0;
                  _saturation = 1.0;
                }),
              ),
              _touchChip(
                key: const Key('inspector-color-basic-preset-vivid'),
                label: i18n.vividCinema,
                selected: _contrast == 1.2 && _saturation == 1.25,
                onSelected: (_) => setState(() {
                  _exposure = 0.2;
                  _contrast = 1.2;
                  _saturation = 1.25;
                }),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _doubleSlider(
            key: const Key('inspector-color-exposure-slider'),
            label: i18n.exposureLabel,
            valueText: '${_exposure.toStringAsFixed(1)} EV',
            value: _exposure,
            min: -4.0,
            max: 4.0,
            onChanged: (v) => setState(() => _exposure = v),
          ),
          _doubleSlider(
            key: const Key('inspector-color-contrast-slider'),
            label: i18n.contrastLabel,
            valueText: _contrast.toStringAsFixed(2),
            value: _contrast,
            min: 0.0,
            max: 2.0,
            onChanged: (v) => setState(() => _contrast = v),
          ),
          _doubleSlider(
            key: const Key('inspector-color-saturation-slider'),
            label: i18n.saturationLabel,
            valueText: _saturation.toStringAsFixed(2),
            value: _saturation,
            min: 0.0,
            max: 2.0,
            onChanged: (v) => setState(() => _saturation = v),
          ),
          const SizedBox(height: 4),
          _primaryActionButton(
            key: const Key('inspector-color-basic-apply'),
            label: i18n.applyColorBasic,
            onPressed: () {
              final out = c.applyInspectorClipColorBasic(
                clipId,
                exposureStops: _exposure,
                contrast: _contrast,
                saturation: _saturation,
              );
              setState(() => _error = out.ok ? null : out.message);
            },
          ),
          if (_error != null)
            _err(const Key('inspector-color-basic-error'), _error!),
        ],
      ),
    );
  }
}

class InspectorMasterAudioControls extends StatefulWidget {
  const InspectorMasterAudioControls({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorMasterAudioControls> createState() =>
      _InspectorMasterAudioControlsState();
}

class _InspectorMasterAudioControlsState
    extends State<InspectorMasterAudioControls> {
  double _gainDb = 0.0;
  bool _muted = false;
  String? _error;

  String _masterStatusLabel(Workbench3PanelsI18n i18n) {
    if (_muted) return i18n.muted;
    return '${_gainDb >= 0 ? '+' : ''}${_gainDb.toStringAsFixed(1)} dB';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final i18n = Workbench3PanelsI18n.of(context);

    return _editingBaySectionCard(
      key: const Key('inspector-master-audio-section'),
      title: i18n.masterAudioTitle,
      statusBadgeKey: const Key('inspector-master-audio-status-badge'),
      statusLabel: _masterStatusLabel(i18n),
      statusColor: _muted
          ? Color(EditingBayPalette.of(context).statusWarn)
          : (_gainDb == 0.0
              ? Color(EditingBayPalette.of(context).textSecondary)
              : Color(EditingBayPalette.of(context).statusOk)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _doubleSlider(
            key: const Key('inspector-master-audio-gain-slider'),
            label: i18n.masterGainLabel,
            valueText: '${_gainDb.toStringAsFixed(1)} dB',
            value: _gainDb,
            min: -24.0,
            max: 12.0,
            onChanged: (v) => setState(() => _gainDb = v),
          ),
          const SizedBox(height: 2),
          Material(
            color: Color(EditingBayPalette.of(context).surfaceRaised),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: EditingBayTokens.minTouch,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        i18n.masterMuteLabel,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(EditingBayPalette.of(context).textPrimary),
                        ),
                      ),
                    ),
                    Switch(
                      key: const Key('inspector-master-audio-mute-switch'),
                      value: _muted,
                      activeThumbColor: Color(EditingBayPalette.of(context).onAccent),
                      activeTrackColor: Color(EditingBayPalette.of(context).statusWarn),
                      onChanged: (v) => setState(() => _muted = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _primaryActionButton(
            key: const Key('inspector-master-audio-apply'),
            label: i18n.applyMasterAudio,
            onPressed: () {
              final out = c.applyInspectorMasterAudio(
                gainDb: _gainDb,
                muted: _muted,
              );
              setState(() => _error = out.ok ? null : out.message);
            },
          ),
          if (_error != null)
            _err(const Key('inspector-master-audio-error'), _error!),
        ],
      ),
    );
  }
}

Widget _editingBaySectionCard({
  required Key key,
  required String title,
  required Key statusBadgeKey,
  required String statusLabel,
  required Color statusColor,
  required Widget child,
}) {
  return Builder(builder: (context) {
  return Material(
    key: key,
    color: Color(EditingBayPalette.of(context).surface),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      side: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(EditingBayPalette.of(context).textPrimary),
                ),
              ),
              Container(
                key: statusBadgeKey,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Color(EditingBayPalette.of(context).surfaceRaised),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    ),
  );
  });
}

Widget _touchChip({
  required Key key,
  required String label,
  required bool selected,
  required ValueChanged<bool> onSelected,
}) {
  return Builder(builder: (context) {
  return ConstrainedBox(
    constraints: const BoxConstraints(
      minWidth: EditingBayTokens.minTouch,
      minHeight: EditingBayTokens.minTouch,
    ),
    child: ChoiceChip(
      key: key,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected
              ? Color(EditingBayPalette.of(context).onAccent)
              : Color(EditingBayPalette.of(context).textPrimary),
        ),
      ),
      selected: selected,
      selectedColor: Color(EditingBayPalette.of(context).accent),
      backgroundColor: Color(EditingBayPalette.of(context).surfaceRaised),
      side: BorderSide(
        color: selected
            ? Color(EditingBayPalette.of(context).accent)
            : Color(EditingBayPalette.of(context).hairline),
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: onSelected,
    ),
  );
  });
}

Widget _primaryActionButton({
  required Key key,
  required String label,
  required VoidCallback onPressed,
}) {
  return Builder(builder: (context) {
  return ConstrainedBox(
    constraints: const BoxConstraints(
      minWidth: EditingBayTokens.minTouch,
      minHeight: EditingBayTokens.minTouch,
    ),
    child: FilledButton(
      key: key,
      style: FilledButton.styleFrom(
        minimumSize: const Size(
          EditingBayTokens.minTouch,
          EditingBayTokens.minTouch,
        ),
        backgroundColor: Color(EditingBayPalette.of(context).accent),
        foregroundColor: Color(EditingBayPalette.of(context).onAccent),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        ),
      ),
      onPressed: onPressed,
      child: Text(label),
    ),
  );
  });
}

Widget _secondaryActionButton({
  required Key key,
  required String label,
  required VoidCallback onPressed,
}) {
  return Builder(builder: (context) {
  return ConstrainedBox(
    constraints: const BoxConstraints(
      minWidth: EditingBayTokens.minTouch,
      minHeight: EditingBayTokens.minTouch,
    ),
    child: OutlinedButton(
      key: key,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(
          EditingBayTokens.minTouch,
          EditingBayTokens.minTouch,
        ),
        foregroundColor: Color(EditingBayPalette.of(context).textPrimary),
        side: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        ),
      ),
      onPressed: onPressed,
      child: Text(label),
    ),
  );
  });
}

Widget _doubleSlider({
  required Key key,
  required String label,
  required String valueText,
  required double value,
  required double min,
  required double max,
  int? divisions,
  required ValueChanged<double> onChanged,
}) {
  return Builder(builder: (context) {
  return Row(
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 44),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Color(EditingBayPalette.of(context).textSecondary),
          ),
        ),
      ),
      Expanded(
        child: Slider(
          key: key,
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: Color(EditingBayPalette.of(context).accent),
          inactiveColor: Color(EditingBayPalette.of(context).hairline),
          onChanged: onChanged,
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Color(EditingBayPalette.of(context).surfaceRaised),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: Color(EditingBayPalette.of(context).hairline)),
        ),
        child: Text(
          valueText,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Color(EditingBayPalette.of(context).textPrimary),
          ),
        ),
      ),
    ],
  );
  });
}

Widget _err(Key key, String message) {
  return Builder(builder: (context) {
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Color(EditingBayPalette.of(context).surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(
          color: Color(EditingBayPalette.of(context).statusError)
              .withValues(alpha: 0.65),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline,
            size: 16,
            color: Color(EditingBayPalette.of(context).statusError),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              key: key,
              style: TextStyle(
                fontSize: 11,
                color: Color(EditingBayPalette.of(context).statusError),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  });
}
