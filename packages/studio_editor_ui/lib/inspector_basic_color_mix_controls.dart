// P0 UI Batch 6 Slice 2 (2026-12-18):
// Inline Inspector controls for SetClipTransform, SetClipCrop (picture crop only),
// SetOpacityKeyframe/RemoveOpacityKeyframe, SetClipColorBasic, and SetMasterAudio.
// Pure Flutter/Dart (zero dart:io/dart:ffi), de-formified Sliders & ChoiceChips, >= 48x48 dp targets.
import 'package:material_ui/material_ui.dart';

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';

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
  // Transform2D
  double _tx = 0.0;
  double _ty = 0.0;
  double _scale = 1.0;
  double _rotDeg = 0.0;
  String? _tfError;

  // Picture Crop (SetClipCrop only; never ExplicitSourceCaptionCrop)
  double _cropLeft = 0.0;
  double _cropRight = 1.0;
  double _cropTop = 0.0;
  double _cropBottom = 1.0;
  String? _cropError;

  // Opacity Keyframe
  int _opFrame = 0;
  double _opValue = 0.5;
  String? _opError;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final clipId = c.session.selected.firstOrNull?.id;
    if (clipId == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          scheme: scheme,
          key: const Key('inspector-transform-section'),
          title: '画面变换（Transform2D）',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 48,
                    child: ChoiceChip(
                      key: const Key('inspector-transform-preset-reset'),
                      label: const Text('复位 100%'),
                      selected: _scale == 1.0 && _tx == 0.0 && _ty == 0.0 && _rotDeg == 0.0,
                      onSelected: (_) => setState(() {
                        _tx = 0.0;
                        _ty = 0.0;
                        _scale = 1.0;
                        _rotDeg = 0.0;
                      }),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: ChoiceChip(
                      key: const Key('inspector-transform-preset-pip'),
                      label: const Text('画中画 50%'),
                      selected: _scale == 0.5,
                      onSelected: (_) => setState(() {
                        _tx = 0.2;
                        _ty = -0.2;
                        _scale = 0.5;
                        _rotDeg = 0.0;
                      }),
                    ),
                  ),
                ],
              ),
              _doubleSlider(
                scheme,
                key: const Key('inspector-transform-scale-slider'),
                label: '缩放 ${_scale.toStringAsFixed(2)}x',
                value: _scale,
                min: 0.1,
                max: 3.0,
                onChanged: (v) => setState(() => _scale = v),
              ),
              _doubleSlider(
                scheme,
                key: const Key('inspector-transform-rot-slider'),
                label: '旋转 ${_rotDeg.round()}°',
                value: _rotDeg,
                min: -180,
                max: 180,
                onChanged: (v) => setState(() => _rotDeg = v),
              ),
              SizedBox(
                height: 48,
                child: FilledButton(
                  key: const Key('inspector-transform-apply'),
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
                  child: const Text('应用画面变换'),
                ),
              ),
              if (_tfError != null)
                _err(scheme, const Key('inspector-transform-error'), _tfError!),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _card(
          scheme: scheme,
          key: const Key('inspector-crop-section'),
          title: '画面裁剪（仅视频画面）',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 48,
                    child: ChoiceChip(
                      key: const Key('inspector-crop-preset-full'),
                      label: const Text('无裁剪'),
                      selected: _cropLeft == 0 && _cropRight == 1 && _cropTop == 0 && _cropBottom == 1,
                      onSelected: (_) => setState(() {
                        _cropLeft = 0.0;
                        _cropRight = 1.0;
                        _cropTop = 0.0;
                        _cropBottom = 1.0;
                      }),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: ChoiceChip(
                      key: const Key('inspector-crop-preset-cinematic'),
                      label: const Text('电影宽幅 2.39:1'),
                      selected: _cropTop == 0.12 && _cropBottom == 0.88,
                      onSelected: (_) => setState(() {
                        _cropLeft = 0.0;
                        _cropRight = 1.0;
                        _cropTop = 0.12;
                        _cropBottom = 0.88;
                      }),
                    ),
                  ),
                ],
              ),
              _doubleSlider(
                scheme,
                key: const Key('inspector-crop-left-slider'),
                label: '左边 ${(_cropLeft * 100).round()}%',
                value: _cropLeft,
                min: 0.0,
                max: 0.45,
                onChanged: (v) => setState(() => _cropLeft = v),
              ),
              _doubleSlider(
                scheme,
                key: const Key('inspector-crop-right-slider'),
                label: '右边 ${(_cropRight * 100).round()}%',
                value: _cropRight,
                min: 0.55,
                max: 1.0,
                onChanged: (v) => setState(() => _cropRight = v),
              ),
              SizedBox(
                height: 48,
                child: FilledButton(
                  key: const Key('inspector-crop-apply'),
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
                  child: const Text('应用画面裁剪'),
                ),
              ),
              if (_cropError != null)
                _err(scheme, const Key('inspector-crop-error'), _cropError!),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _card(
          scheme: scheme,
          key: const Key('inspector-opacity-kf-section'),
          title: '不透明度关键帧（Opacity Keyframe）',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _doubleSlider(
                scheme,
                key: const Key('inspector-opacity-kf-frame-slider'),
                label: '帧位置 ${_opFrame}f',
                value: _opFrame.toDouble(),
                min: 0,
                max: 24,
                divisions: 24,
                onChanged: (v) => setState(() => _opFrame = v.round()),
              ),
              _doubleSlider(
                scheme,
                key: const Key('inspector-opacity-kf-value-slider'),
                label: '不透明度 ${(_opValue * 100).round()}%',
                value: _opValue,
                min: 0.0,
                max: 1.0,
                divisions: 20,
                onChanged: (v) => setState(() => _opValue = v),
              ),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        key: const Key('inspector-opacity-kf-apply'),
                        onPressed: () {
                          final out = c.applyInspectorOpacityKeyframe(
                            clipId,
                            frameIndex: _opFrame,
                            opacity: _opValue,
                          );
                          setState(() => _opError = out.ok ? null : out.message);
                        },
                        child: const Text('打关键帧'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        key: const Key('inspector-opacity-kf-remove'),
                        onPressed: () {
                          final out = c.removeInspectorOpacityKeyframe(
                            clipId,
                            frameIndex: _opFrame,
                          );
                          setState(() => _opError = out.ok ? null : out.message);
                        },
                        child: const Text('移除关键帧'),
                      ),
                    ),
                  ),
                ],
              ),
              if (_opError != null)
                _err(scheme, const Key('inspector-opacity-kf-error'), _opError!),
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

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final clipId = c.session.selected.firstOrNull?.id;
    if (clipId == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return _card(
      scheme: scheme,
      key: const Key('inspector-color-basic-section'),
      title: '基础调色（ColorBasic）',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                height: 48,
                child: ChoiceChip(
                  key: const Key('inspector-color-basic-preset-neutral'),
                  label: const Text('原片'),
                  selected: _exposure == 0 && _contrast == 1 && _saturation == 1,
                  onSelected: (_) => setState(() {
                    _exposure = 0.0;
                    _contrast = 1.0;
                    _saturation = 1.0;
                  }),
                ),
              ),
              SizedBox(
                height: 48,
                child: ChoiceChip(
                  key: const Key('inspector-color-basic-preset-vivid'),
                  label: const Text('鲜明电影'),
                  selected: _contrast == 1.2 && _saturation == 1.25,
                  onSelected: (_) => setState(() {
                    _exposure = 0.2;
                    _contrast = 1.2;
                    _saturation = 1.25;
                  }),
                ),
              ),
            ],
          ),
          _doubleSlider(
            scheme,
            key: const Key('inspector-color-exposure-slider'),
            label: '曝光 ${_exposure.toStringAsFixed(1)} EV',
            value: _exposure,
            min: -4.0,
            max: 4.0,
            onChanged: (v) => setState(() => _exposure = v),
          ),
          _doubleSlider(
            scheme,
            key: const Key('inspector-color-contrast-slider'),
            label: '对比度 ${_contrast.toStringAsFixed(2)}',
            value: _contrast,
            min: 0.0,
            max: 2.0,
            onChanged: (v) => setState(() => _contrast = v),
          ),
          _doubleSlider(
            scheme,
            key: const Key('inspector-color-saturation-slider'),
            label: '饱和度 ${_saturation.toStringAsFixed(2)}',
            value: _saturation,
            min: 0.0,
            max: 2.0,
            onChanged: (v) => setState(() => _saturation = v),
          ),
          SizedBox(
            height: 48,
            child: FilledButton(
              key: const Key('inspector-color-basic-apply'),
              onPressed: () {
                final out = c.applyInspectorClipColorBasic(
                  clipId,
                  exposureStops: _exposure,
                  contrast: _contrast,
                  saturation: _saturation,
                );
                setState(() => _error = out.ok ? null : out.message);
              },
              child: const Text('应用基础调色'),
            ),
          ),
          if (_error != null)
            _err(scheme, const Key('inspector-color-basic-error'), _error!),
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

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final scheme = Theme.of(context).colorScheme;

    return _card(
      scheme: scheme,
      key: const Key('inspector-master-audio-section'),
      title: '主总线音频（Master Audio）',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _doubleSlider(
            scheme,
            key: const Key('inspector-master-audio-gain-slider'),
            label: '主增益 ${_gainDb.toStringAsFixed(1)} dB',
            value: _gainDb,
            min: -24.0,
            max: 12.0,
            onChanged: (v) => setState(() => _gainDb = v),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '主总线静音',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
              Switch(
                key: const Key('inspector-master-audio-mute-switch'),
                value: _muted,
                onChanged: (v) => setState(() => _muted = v),
              ),
            ],
          ),
          SizedBox(
            height: 48,
            child: FilledButton(
              key: const Key('inspector-master-audio-apply'),
              onPressed: () {
                final out = c.applyInspectorMasterAudio(
                  gainDb: _gainDb,
                  muted: _muted,
                );
                setState(() => _error = out.ok ? null : out.message);
              },
              child: const Text('应用主总线设置'),
            ),
          ),
          if (_error != null)
            _err(scheme, const Key('inspector-master-audio-error'), _error!),
        ],
      ),
    );
  }
}

Widget _card({
  required ColorScheme scheme,
  required Key key,
  required String title,
  required Widget child,
}) => Container(
  key: key,
  padding: const EdgeInsets.all(10),
  decoration: BoxDecoration(
    color: scheme.surfaceContainerHighest,
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: scheme.outlineVariant),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      const SizedBox(height: 6),
      child,
    ],
  ),
);

Widget _doubleSlider(
  ColorScheme scheme, {
  required Key key,
  required String label,
  required double value,
  required double min,
  required double max,
  int? divisions,
  required ValueChanged<double> onChanged,
}) => Row(
  children: [
    Text(
      label,
      style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
    ),
    Expanded(
      child: Slider(
        key: key,
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
      ),
    ),
  ],
);

Widget _err(ColorScheme scheme, Key key, String message) => Padding(
  padding: const EdgeInsets.only(top: 6),
  child: Text(
    message,
    key: key,
    style: TextStyle(fontSize: 11, color: scheme.error),
  ),
);
