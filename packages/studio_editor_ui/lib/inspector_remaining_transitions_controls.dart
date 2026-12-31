// P0 UI Batch 6 Slice 1 (2026-12-18) + Slice M22 (2026-12-25):
// Inline Inspector controls for Dissolve, LumaWipe, ClockWipe (G10), and ZoomTransition (G11).
// Pure Web-safe Flutter/Dart, EditingBayTokens dark cards, responsive headers,
// >= 48x48 dp touch targets, inline feedback with zero dialogs.
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'inspector_3d_runtime_transitions_4panels_i18n.dart';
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
  InspectorEditOutcome? _dissolveError;

  int _lumaBefore = 6;
  int _lumaAfter = 6;
  double _lumaSoftness = 0.25;
  bool _lumaInvert = false;
  InspectorEditOutcome? _lumaError;

  String _clockDirection = doc.clockWipeTransitionDefaultDirection;
  int _clockBefore = 6;
  int _clockAfter = 6;
  InspectorEditOutcome? _clockError;

  String _zoomMode = doc.zoomTransitionDefaultMode;
  int _zoomBefore = 6;
  int _zoomAfter = 6;
  InspectorEditOutcome? _zoomError;

  String? _lastClipId;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = Inspector3dRuntimeTransitions4PanelsI18n.of(context);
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
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Directionality(
              key: const Key('c49-transitions-technical-ltr'),
              textDirection: TextDirection.ltr,
              child: Text(
                'Dissolve · Luma · G10',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(palette.textSecondary),
                ),
              ),
            ),
          ),
        ),
        _sectionCard(
          key: const Key('inspector-dissolve-section'),
          statusBadgeKey: const Key('inspector-dissolve-status-badge'),
          title: i18n.dissolveTitle,
          active: dissolve != null,
          activeDetail: '${_dissolveBefore}f/${_dissolveAfter}f',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _frameSlider(
                key: const Key('inspector-dissolve-before-slider'),
                label: i18n.beforeFramesLabel,
                value: _dissolveBefore,
                onChanged: (v) => setState(() => _dissolveBefore = v),
              ),
              _frameSlider(
                key: const Key('inspector-dissolve-after-slider'),
                label: i18n.afterFramesLabel,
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
                  setState(() => _dissolveError = out.ok ? null : out);
                },
                onRemove: () {
                  final out = c.removeInspectorDissolve(clipId);
                  setState(() => _dissolveError = out.ok ? null : out);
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
          title: i18n.lumaWipeTitle,
          active: luma != null,
          activeDetail: i18n.softnessLabel(_lumaSoftness),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _frameSlider(
                key: const Key('inspector-luma-before-slider'),
                label: i18n.beforeFramesLabel,
                value: _lumaBefore,
                onChanged: (v) => setState(() => _lumaBefore = v),
              ),
              _frameSlider(
                key: const Key('inspector-luma-after-slider'),
                label: i18n.afterFramesLabel,
                value: _lumaAfter,
                onChanged: (v) => setState(() => _lumaAfter = v),
              ),
              Row(
                children: [
                  Text(
                    i18n.softnessLabel(_lumaSoftness),
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(palette.textSecondary),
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
                  Text(
                    i18n.invertLumaLabel,
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(palette.textSecondary),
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
                  setState(() => _lumaError = out.ok ? null : out);
                },
                onRemove: () {
                  final out = c.removeInspectorLumaWipe(clipId);
                  setState(() => _lumaError = out.ok ? null : out);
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
          title: i18n.clockWipeTitle,
          active: clock != null,
          activeDetail: i18n.clockDirectionLabel(_clockDirection),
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
                        label: Text(i18n.clockDirectionLabel(dir)),
                        selected: _clockDirection == dir,
                        selectedColor: Color(palette.accent),
                        backgroundColor: Color(
                          palette.surfaceRaised,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _clockDirection == dir
                              ? Color(palette.onAccent)
                              : Color(palette.textPrimary),
                        ),
                        onSelected: (_) =>
                            setState(() => _clockDirection = dir),
                      ),
                    ),
                ],
              ),
              _frameSlider(
                key: const Key('inspector-clock-before-slider'),
                label: i18n.beforeFramesLabel,
                value: _clockBefore,
                onChanged: (v) => setState(() => _clockBefore = v),
              ),
              _frameSlider(
                key: const Key('inspector-clock-after-slider'),
                label: i18n.afterFramesLabel,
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
                  setState(() => _clockError = out.ok ? null : out);
                },
                onRemove: () {
                  final out = c.removeInspectorClockWipeTransition(clipId);
                  setState(() => _clockError = out.ok ? null : out);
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
          title: i18n.zoomTransitionTitle,
          active: zoom != null,
          activeDetail: i18n.zoomModeLabel(_zoomMode),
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
                        label: Text(i18n.zoomModeLabel(mode)),
                        selected: _zoomMode == mode,
                        selectedColor: Color(palette.accent),
                        backgroundColor: Color(
                          palette.surfaceRaised,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _zoomMode == mode
                              ? Color(palette.onAccent)
                              : Color(palette.textPrimary),
                        ),
                        onSelected: (_) => setState(() => _zoomMode = mode),
                      ),
                    ),
                ],
              ),
              _frameSlider(
                key: const Key('inspector-zoom-before-slider'),
                label: i18n.beforeFramesLabel,
                value: _zoomBefore,
                onChanged: (v) => setState(() => _zoomBefore = v),
              ),
              _frameSlider(
                key: const Key('inspector-zoom-after-slider'),
                label: i18n.afterFramesLabel,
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
                  setState(() => _zoomError = out.ok ? null : out);
                },
                onRemove: () {
                  final out = c.removeInspectorZoomTransition(clipId);
                  setState(() => _zoomError = out.ok ? null : out);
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
  }) {
    final palette = EditingBayPalette.of(context);
    return Container(
    key: key,
    child: Material(
      color: Color(palette.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(
          color: Color(
            active ? palette.accent : palette.hairline,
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
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(palette.textPrimary),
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
                          ? palette.accent
                          : palette.surfaceRaised,
                    ),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(
                        active
                            ? palette.accent
                            : palette.hairline,
                      ),
                    ),
                  ),
                  child: Text(
                    Inspector3dRuntimeTransitions4PanelsI18n.of(
                      context,
                    ).transitionStatusBadge(active, activeDetail),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(
                        active
                            ? palette.onAccent
                            : palette.textSecondary,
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
  }

  Widget _frameSlider({
    required Key key,
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    final palette = EditingBayPalette.of(context);
    return Row(
    children: [
      Text(
        '$label ${value}f',
        style: TextStyle(
          fontSize: 11,
          color: Color(palette.textSecondary),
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
  }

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
            child: Text(
              Inspector3dRuntimeTransitions4PanelsI18n.of(
                context,
              ).transitionApplyButton(hasExisting),
            ),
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
            child: Text(
              Inspector3dRuntimeTransitions4PanelsI18n.of(
                context,
              ).transitionRemoveButton,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _errorBanner(Key key, InspectorEditOutcome outcome) {
    final i18n = Inspector3dRuntimeTransitions4PanelsI18n.of(context);
    final message = i18n.formatTransitionRefusal(code: outcome.code, rawMessage: outcome.message);
    final palette = EditingBayPalette.of(context);
    return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(palette.statusError)),
      ),
      child: Text(
        message,
        key: key,
        style: TextStyle(
          fontSize: 11,
          color: Color(palette.statusError),
        ),
      ),
    ),
  );
  }
}
