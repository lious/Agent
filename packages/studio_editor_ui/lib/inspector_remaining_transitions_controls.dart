// P0 UI Batch 6 Slice 1 (2026-12-18):
// Inline Inspector controls for Dissolve, LumaWipe, ClockWipe (G10), and ZoomTransition (G11).
// Pure Flutter/Dart (zero dart:io/dart:ffi), de-formified Sliders & ChoiceChips, >= 48x48 dp targets.
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';

class InspectorRemainingTransitionsControls extends StatefulWidget {
  const InspectorRemainingTransitionsControls({
    super.key,
    required this.controller,
  });

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorRemainingTransitionsControls> createState() =>
      _InspectorRemainingTransitionsControlsState();
}

class _InspectorRemainingTransitionsControlsState
    extends State<InspectorRemainingTransitionsControls> {
  int _dissolveBefore = 6;
  int _dissolveAfter = 6;
  String? _dissolveError;

  int _lumaBefore = 6;
  int _lumaAfter = 6;
  double _lumaSoftness = 0.25;
  bool _lumaInvert = false;
  String? _lumaError;

  String _clockDirection = doc.clockWipeTransitionDefaultDirection;
  int _clockBefore = 6;
  int _clockAfter = 6;
  String? _clockError;

  String _zoomMode = doc.zoomTransitionDefaultMode;
  int _zoomBefore = 6;
  int _zoomAfter = 6;
  String? _zoomError;

  String? _lastClipId;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final clipId = c.session.selected.firstOrNull?.id;
    if (clipId == null) {
      return const SizedBox.shrink();
    }
    if (_lastClipId != clipId) {
      _lastClipId = clipId;
      _dissolveError = null;
      _lumaError = null;
      _clockError = null;
      _zoomError = null;
    }

    final scheme = Theme.of(context).colorScheme;
    final dissolve = c.dissolveForLeftClip(clipId);
    final luma = c.lumaWipeForLeftClip(clipId);
    final clock = c.clockWipeTransitionForLeftClip(clipId);
    final zoom = c.zoomTransitionForLeftClip(clipId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionCard(
          scheme: scheme,
          key: const Key('inspector-dissolve-section'),
          title: '交叉叠化转场（Dissolve）',
          active: dissolve != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _frameSlider(
                scheme: scheme,
                key: const Key('inspector-dissolve-before-slider'),
                label: '前段帧数',
                value: _dissolveBefore,
                onChanged: (v) => setState(() => _dissolveBefore = v),
              ),
              _frameSlider(
                scheme: scheme,
                key: const Key('inspector-dissolve-after-slider'),
                label: '后段帧数',
                value: _dissolveAfter,
                onChanged: (v) => setState(() => _dissolveAfter = v),
              ),
              _actionRow(
                applyKey: const Key('inspector-dissolve-apply'),
                removeKey: const Key('inspector-dissolve-remove'),
                hasExisting: dissolve != null,
                onApply: () {
                  final out = c.applyInspectorDissolve(
                    clipId,
                    beforeFrames: _dissolveBefore,
                    afterFrames: _dissolveAfter,
                  );
                  setState(() => _dissolveError = out.ok ? null : out.message);
                },
                onRemove: () {
                  final out = c.removeInspectorDissolve(clipId);
                  setState(() => _dissolveError = out.ok ? null : out.message);
                },
              ),
              if (_dissolveError != null)
                _errorBanner(
                  scheme,
                  const Key('inspector-dissolve-error'),
                  _dissolveError!,
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _sectionCard(
          scheme: scheme,
          key: const Key('inspector-luma-section'),
          title: '亮度划像转场（Luma Wipe）',
          active: luma != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _frameSlider(
                scheme: scheme,
                key: const Key('inspector-luma-before-slider'),
                label: '前段帧数',
                value: _lumaBefore,
                onChanged: (v) => setState(() => _lumaBefore = v),
              ),
              _frameSlider(
                scheme: scheme,
                key: const Key('inspector-luma-after-slider'),
                label: '后段帧数',
                value: _lumaAfter,
                onChanged: (v) => setState(() => _lumaAfter = v),
              ),
              Row(
                children: [
                  Text(
                    '柔边 ${_lumaSoftness.toStringAsFixed(2)}',
                    style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                  ),
                  Expanded(
                    child: Slider(
                      key: const Key('inspector-luma-softness-slider'),
                      value: _lumaSoftness,
                      min: 0.0,
                      max: 1.0,
                      divisions: 20,
                      onChanged: (v) => setState(() => _lumaSoftness = v),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '反转亮度方向',
                    style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                  ),
                  Switch(
                    key: const Key('inspector-luma-invert-switch'),
                    value: _lumaInvert,
                    onChanged: (v) => setState(() => _lumaInvert = v),
                  ),
                ],
              ),
              _actionRow(
                applyKey: const Key('inspector-luma-apply'),
                removeKey: const Key('inspector-luma-remove'),
                hasExisting: luma != null,
                onApply: () {
                  final out = c.applyInspectorLumaWipe(
                    clipId,
                    beforeFrames: _lumaBefore,
                    afterFrames: _lumaAfter,
                    softness: _lumaSoftness,
                    invert: _lumaInvert,
                  );
                  setState(() => _lumaError = out.ok ? null : out.message);
                },
                onRemove: () {
                  final out = c.removeInspectorLumaWipe(clipId);
                  setState(() => _lumaError = out.ok ? null : out.message);
                },
              ),
              if (_lumaError != null)
                _errorBanner(scheme, const Key('inspector-luma-error'), _lumaError!),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _sectionCard(
          scheme: scheme,
          key: const Key('inspector-clock-section'),
          title: '时钟划像转场（G10 Clock Wipe）',
          active: clock != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final dir in doc.clockWipeTransitionDirections)
                    SizedBox(
                      height: 48,
                      child: ChoiceChip(
                        key: Key('inspector-clock-dir-$dir'),
                        label: Text(dir == 'clockwise' ? '顺时针' : '逆时针'),
                        selected: _clockDirection == dir,
                        onSelected: (_) => setState(() => _clockDirection = dir),
                      ),
                    ),
                ],
              ),
              _frameSlider(
                scheme: scheme,
                key: const Key('inspector-clock-before-slider'),
                label: '前段帧数',
                value: _clockBefore,
                onChanged: (v) => setState(() => _clockBefore = v),
              ),
              _frameSlider(
                scheme: scheme,
                key: const Key('inspector-clock-after-slider'),
                label: '后段帧数',
                value: _clockAfter,
                onChanged: (v) => setState(() => _clockAfter = v),
              ),
              _actionRow(
                applyKey: const Key('inspector-clock-apply'),
                removeKey: const Key('inspector-clock-remove'),
                hasExisting: clock != null,
                onApply: () {
                  final out = c.applyInspectorClockWipeTransition(
                    clipId,
                    direction: _clockDirection,
                    beforeFrames: _clockBefore,
                    afterFrames: _clockAfter,
                  );
                  setState(() => _clockError = out.ok ? null : out.message);
                },
                onRemove: () {
                  final out = c.removeInspectorClockWipeTransition(clipId);
                  setState(() => _clockError = out.ok ? null : out.message);
                },
              ),
              if (_clockError != null)
                _errorBanner(
                  scheme,
                  const Key('inspector-clock-error'),
                  _clockError!,
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _sectionCard(
          scheme: scheme,
          key: const Key('inspector-zoom-section'),
          title: '缩放转场（G11 Zoom Transition）',
          active: zoom != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in doc.zoomTransitionModes)
                    SizedBox(
                      height: 48,
                      child: ChoiceChip(
                        key: Key('inspector-zoom-mode-$mode'),
                        label: Text(mode == 'zoomIn' ? '拉近放大' : '拉远缩小'),
                        selected: _zoomMode == mode,
                        onSelected: (_) => setState(() => _zoomMode = mode),
                      ),
                    ),
                ],
              ),
              _frameSlider(
                scheme: scheme,
                key: const Key('inspector-zoom-before-slider'),
                label: '前段帧数',
                value: _zoomBefore,
                onChanged: (v) => setState(() => _zoomBefore = v),
              ),
              _frameSlider(
                scheme: scheme,
                key: const Key('inspector-zoom-after-slider'),
                label: '后段帧数',
                value: _zoomAfter,
                onChanged: (v) => setState(() => _zoomAfter = v),
              ),
              _actionRow(
                applyKey: const Key('inspector-zoom-apply'),
                removeKey: const Key('inspector-zoom-remove'),
                hasExisting: zoom != null,
                onApply: () {
                  final out = c.applyInspectorZoomTransition(
                    clipId,
                    mode: _zoomMode,
                    beforeFrames: _zoomBefore,
                    afterFrames: _zoomAfter,
                  );
                  setState(() => _zoomError = out.ok ? null : out.message);
                },
                onRemove: () {
                  final out = c.removeInspectorZoomTransition(clipId);
                  setState(() => _zoomError = out.ok ? null : out.message);
                },
              ),
              if (_zoomError != null)
                _errorBanner(scheme, const Key('inspector-zoom-error'), _zoomError!),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionCard({
    required ColorScheme scheme,
    required Key key,
    required String title,
    required bool active,
    required Widget child,
  }) => Container(
    key: key,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: active ? scheme.primary : scheme.outlineVariant,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            Text(
              active ? '已启用' : '未添加',
              style: TextStyle(
                fontSize: 11,
                color: active ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );

  Widget _frameSlider({
    required ColorScheme scheme,
    required Key key,
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) => Row(
    children: [
      Text(
        '$label ${value}f',
        style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
      ),
      Expanded(
        child: Slider(
          key: key,
          value: value.toDouble(),
          min: 0,
          max: 24,
          divisions: 24,
          onChanged: (v) => onChanged(v.round()),
        ),
      ),
    ],
  );

  Widget _actionRow({
    required Key applyKey,
    required Key removeKey,
    required bool hasExisting,
    required VoidCallback onApply,
    required VoidCallback onRemove,
  }) => Row(
    children: [
      Expanded(
        child: SizedBox(
          height: 48,
          child: FilledButton(
            key: applyKey,
            onPressed: onApply,
            child: Text(hasExisting ? '更新转场' : '应用转场'),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: SizedBox(
          height: 48,
          child: OutlinedButton(
            key: removeKey,
            onPressed: hasExisting ? onRemove : null,
            child: const Text('移除'),
          ),
        ),
      ),
    ],
  );

  Widget _errorBanner(ColorScheme scheme, Key key, String message) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      message,
      key: key,
      style: TextStyle(fontSize: 11, color: scheme.error),
    ),
  );
}
