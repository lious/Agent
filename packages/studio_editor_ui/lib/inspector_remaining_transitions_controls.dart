// P0 UI Batch 6 Slice 1 (2026-12-18) + Slice M22 (2026-12-25):
// Inline Inspector controls for Dissolve, LumaWipe, ClockWipe (G10), and ZoomTransition (G11).
// Pure Web-safe Flutter/Dart, EditingBayTokens dark cards, responsive headers,
// >= 48x48 dp touch targets, inline feedback with zero dialogs.
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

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

    final dissolve = c.dissolveForLeftClip(clipId);
    final luma = c.lumaWipeForLeftClip(clipId);
    final clock = c.clockWipeTransitionForLeftClip(clipId);
    final zoom = c.zoomTransitionForLeftClip(clipId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionCard(
          key: const Key('inspector-dissolve-section'),
          statusBadgeKey: const Key('inspector-dissolve-status-badge'),
          title: '交叉叠化转场（Dissolve）',
          active: dissolve != null,
          activeDetail: '${_dissolveBefore}f/${_dissolveAfter}f',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _frameSlider(
                key: const Key('inspector-dissolve-before-slider'),
                label: '前段帧数',
                value: _dissolveBefore,
                onChanged: (v) => setState(() => _dissolveBefore = v),
              ),
              _frameSlider(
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
                  const Key('inspector-dissolve-error'),
                  _dissolveError!,
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _sectionCard(
          key: const Key('inspector-luma-section'),
          statusBadgeKey: const Key('inspector-luma-status-badge'),
          title: '亮度划像转场（Luma Wipe）',
          active: luma != null,
          activeDetail: '柔边 ${_lumaSoftness.toStringAsFixed(2)}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _frameSlider(
                key: const Key('inspector-luma-before-slider'),
                label: '前段帧数',
                value: _lumaBefore,
                onChanged: (v) => setState(() => _lumaBefore = v),
              ),
              _frameSlider(
                key: const Key('inspector-luma-after-slider'),
                label: '后段帧数',
                value: _lumaAfter,
                onChanged: (v) => setState(() => _lumaAfter = v),
              ),
              Row(
                children: [
                  Text(
                    '柔边 ${_lumaSoftness.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(EditingBayTokens.textSecondary),
                    ),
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
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  const Text(
                    '反转亮度方向',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(EditingBayTokens.textSecondary),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: Switch(
                      key: const Key('inspector-luma-invert-switch'),
                      value: _lumaInvert,
                      onChanged: (v) => setState(() => _lumaInvert = v),
                    ),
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
                _errorBanner(const Key('inspector-luma-error'), _lumaError!),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _sectionCard(
          key: const Key('inspector-clock-section'),
          statusBadgeKey: const Key('inspector-clock-status-badge'),
          title: '时钟划像转场（G10 Clock Wipe）',
          active: clock != null,
          activeDetail: _clockDirection == 'clockwise' ? '顺时针' : '逆时针',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final dir in doc.clockWipeTransitionDirections)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: ChoiceChip(
                        key: Key('inspector-clock-dir-$dir'),
                        label: Text(dir == 'clockwise' ? '顺时针' : '逆时针'),
                        selected: _clockDirection == dir,
                        selectedColor: const Color(EditingBayTokens.accent),
                        backgroundColor: const Color(
                          EditingBayTokens.surfaceRaised,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _clockDirection == dir
                              ? const Color(EditingBayTokens.onAccent)
                              : const Color(EditingBayTokens.textPrimary),
                        ),
                        onSelected: (_) =>
                            setState(() => _clockDirection = dir),
                      ),
                    ),
                ],
              ),
              _frameSlider(
                key: const Key('inspector-clock-before-slider'),
                label: '前段帧数',
                value: _clockBefore,
                onChanged: (v) => setState(() => _clockBefore = v),
              ),
              _frameSlider(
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
                  const Key('inspector-clock-error'),
                  _clockError!,
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _sectionCard(
          key: const Key('inspector-zoom-section'),
          statusBadgeKey: const Key('inspector-zoom-status-badge'),
          title: '缩放转场（G11 Zoom Transition）',
          active: zoom != null,
          activeDetail: _zoomMode == 'zoomIn' ? '拉近放大' : '拉远缩小',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in doc.zoomTransitionModes)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: ChoiceChip(
                        key: Key('inspector-zoom-mode-$mode'),
                        label: Text(mode == 'zoomIn' ? '拉近放大' : '拉远缩小'),
                        selected: _zoomMode == mode,
                        selectedColor: const Color(EditingBayTokens.accent),
                        backgroundColor: const Color(
                          EditingBayTokens.surfaceRaised,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _zoomMode == mode
                              ? const Color(EditingBayTokens.onAccent)
                              : const Color(EditingBayTokens.textPrimary),
                        ),
                        onSelected: (_) => setState(() => _zoomMode = mode),
                      ),
                    ),
                ],
              ),
              _frameSlider(
                key: const Key('inspector-zoom-before-slider'),
                label: '前段帧数',
                value: _zoomBefore,
                onChanged: (v) => setState(() => _zoomBefore = v),
              ),
              _frameSlider(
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
                _errorBanner(const Key('inspector-zoom-error'), _zoomError!),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionCard({
    required Key key,
    required Key statusBadgeKey,
    required String title,
    required bool active,
    required String activeDetail,
    required Widget child,
  }) => Container(
    key: key,
    child: Material(
      color: const Color(EditingBayTokens.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(
          color: Color(
            active ? EditingBayTokens.accent : EditingBayTokens.hairline,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
                Container(
                  key: statusBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Color(
                      active
                          ? EditingBayTokens.accent
                          : EditingBayTokens.surfaceRaised,
                    ),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(
                        active
                            ? EditingBayTokens.accent
                            : EditingBayTokens.hairline,
                      ),
                    ),
                  ),
                  child: Text(
                    active ? '已启用 · $activeDetail' : '未添加',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(
                        active
                            ? EditingBayTokens.onAccent
                            : EditingBayTokens.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            child,
          ],
        ),
      ),
    ),
  );

  Widget _frameSlider({
    required Key key,
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) => Row(
    children: [
      Text(
        '$label ${value}f',
        style: const TextStyle(
          fontSize: 11,
          color: Color(EditingBayTokens.textSecondary),
        ),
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: FilledButton(
            key: applyKey,
            onPressed: onApply,
            child: Text(hasExisting ? '更新转场' : '应用转场'),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: OutlinedButton(
            key: removeKey,
            onPressed: hasExisting ? onRemove : null,
            child: const Text('移除'),
          ),
        ),
      ),
    ],
  );

  Widget _errorBanner(Key key, String message) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.statusError)),
      ),
      child: Text(
        message,
        key: key,
        style: const TextStyle(
          fontSize: 11,
          color: Color(EditingBayTokens.statusError),
        ),
      ),
    ),
  );
}
