// Dynamic M47 EditingBayPalette.of(context) defaults to EditingBayTokens.surface under darkPro.
// Batch 3 Slice 2 / Slice M23: inline "纯色过渡转场" (G8 dipToColor) Inspector controls.
// Web-safe pure Flutter/Dart UI: zero platform I/O, zero native FFI, zero modals.
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/shell_hwcodec_bezier_dip_4panels_i18n.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

const _touch = Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch);

class InspectorDipToColorTransitionControls extends StatefulWidget {
  const InspectorDipToColorTransitionControls({
    super.key,
    required this.controller,
  });

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorDipToColorTransitionControls> createState() =>
      _InspectorDipToColorTransitionControlsState();
}

class _InspectorDipToColorTransitionControlsState
    extends State<InspectorDipToColorTransitionControls> {
  final _before = TextEditingController(text: '6');
  final _after = TextEditingController(text: '6');
  final _r = TextEditingController(text: '0');
  final _g = TextEditingController(text: '0');
  final _b = TextEditingController(text: '0');
  String? _boundLeftId;
  bool _bound = false;
  InspectorEditOutcome? _last;
  bool _lastWasRemove = false;

  @override
  void dispose() {
    _before.dispose();
    _after.dispose();
    _r.dispose();
    _g.dispose();
    _b.dispose();
    super.dispose();
  }

  String? get _leftId =>
      widget.controller.session.selected.firstOrNull?.id;

  List<int>? get _parsedRgb {
    final r = int.tryParse(_r.text.trim());
    final g = int.tryParse(_g.text.trim());
    final b = int.tryParse(_b.text.trim());
    if (r == null || g == null || b == null) return null;
    if (r < 0 || r > 255 || g < 0 || g > 255 || b < 0 || b > 255) return null;
    return [r, g, b];
  }

  void _setRgb(List<int> rgb) {
    setState(() {
      _r.text = '${rgb[0]}';
      _g.text = '${rgb[1]}';
      _b.text = '${rgb[2]}';
    });
  }

  void _syncFromDocument(String? leftId) {
    if (_bound && leftId == _boundLeftId) return;
    _bound = true;
    _boundLeftId = leftId;
    _r.text = '${doc.dipToColorDefaultRgb[0]}';
    _g.text = '${doc.dipToColorDefaultRgb[1]}';
    _b.text = '${doc.dipToColorDefaultRgb[2]}';
    _before.text = '6';
    _after.text = '6';
    if (leftId == null) return;
    final existing = widget.controller.dipToColorTransitionForLeftClip(leftId);
    if (existing == null) return;
    final p = existing['parameters'] as Map;
    final rawRgb = p['colorRgb'];
    if (rawRgb is List && rawRgb.length == 3) {
      _r.text = '${rawRgb[0]}';
      _g.text = '${rawRgb[1]}';
      _b.text = '${rawRgb[2]}';
    }
    final perFrame = widget.controller.sequenceFrameRateQ.frameTime(BigInt.one);
    int frames(String key) {
      final q = doc.Q.fromJson(Map<String, dynamic>.from(p[key] as Map));
      return ((q.n * perFrame.d) ~/ (q.d * perFrame.n)).toInt();
    }

    _before.text = '${frames('before')}';
    _after.text = '${frames('after')}';
  }

  void _apply() {
    final leftId = _leftId;
    if (leftId == null) {
      setState(() {
        _lastWasRemove = false;
        _last = InspectorEditOutcome.refused(
          'CLIP_NOT_FOUND',
          ShellHwcodecBezierDip4PanelsI18n.zhHans.dipErrClipNotFound,
        );
      });
      return;
    }
    final b = int.tryParse(_before.text.trim());
    final a = int.tryParse(_after.text.trim());
    if (b == null || a == null) {
      final message = ShellHwcodecBezierDip4PanelsI18n.zhHans.dipErrTransitionRange;
      widget.controller.status(message);
      setState(() {
        _lastWasRemove = false;
        _last = InspectorEditOutcome.refused('TRANSITION_RANGE', message);
      });
      return;
    }
    final rgb = _parsedRgb;
    if (rgb == null) {
      final message = ShellHwcodecBezierDip4PanelsI18n.zhHans.dipErrInvalidRgb;
      widget.controller.status(message);
      setState(() {
        _lastWasRemove = false;
        _last = InspectorEditOutcome.refused(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          message,
        );
      });
      return;
    }
    final outcome = widget.controller.applyInspectorDipToColorTransition(
      leftId,
      colorRgb: rgb,
      beforeFrames: b,
      afterFrames: a,
    );
    setState(() {
      _lastWasRemove = false;
      _last = outcome;
    });
  }

  void _remove() {
    final leftId = _leftId;
    if (leftId == null) return;
    final outcome = widget.controller.removeInspectorDipToColorTransition(leftId);
    setState(() {
      _lastWasRemove = true;
      _last = outcome;
      if (outcome.ok) {
        _r.text = '${doc.dipToColorDefaultRgb[0]}';
        _g.text = '${doc.dipToColorDefaultRgb[1]}';
        _b.text = '${doc.dipToColorDefaultRgb[2]}';
      }
    });
  }

  ButtonStyle _presetStyle({required bool selected}) {
    return OutlinedButton.styleFrom(
      minimumSize: _touch,
      backgroundColor: Color(
        selected ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).surfaceRaised,
      ),
      foregroundColor: Color(
        selected ? EditingBayPalette.of(context).onAccent : EditingBayPalette.of(context).textPrimary,
      ),
      side: BorderSide(
        width: selected ? 1.5 : 1,
        color: Color(
          selected ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).hairline,
        ),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
    );
  }

  InputDecoration _fieldDecoration(String label) {
    return InputDecoration(
      labelText: label,
      isDense: true,
      filled: true,
      fillColor: Color(EditingBayPalette.of(context).surfaceRaised),
      labelStyle: TextStyle(
        color: Color(EditingBayPalette.of(context).textSecondary),
        fontSize: 12,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        borderSide: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        borderSide: BorderSide(
          color: Color(EditingBayPalette.of(context).accent),
          width: 1.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final leftId = _leftId;
    _syncFromDocument(leftId);
    final existing =
        leftId == null ? null : c.dipToColorTransitionForLeftClip(leftId);
    final rightId = leftId == null ? null : c.pushRightNeighbourId(leftId);
    final appliedRgb = existing == null
        ? null
        : (existing['parameters'] as Map)['colorRgb'];
    final hasAppliedRgb = appliedRgb is List && appliedRgb.length == 3;
    final currentRgb = _parsedRgb;
    final swatchColor = currentRgb == null
        ? Color(EditingBayPalette.of(context).statusError).withValues(alpha: 0.22)
        : Color.fromARGB(255, currentRgb[0], currentRgb[1], currentRgb[2]);
    final isBlackSelected = currentRgb != null &&
        doc.dipToColorRgbEquals(currentRgb, doc.dipToColorBlackRgb);
    final isWhiteSelected = currentRgb != null &&
        doc.dipToColorRgbEquals(currentRgb, doc.dipToColorWhiteRgb);
    final isBlackApplied =
        doc.dipToColorRgbEquals(appliedRgb, doc.dipToColorBlackRgb);
    final isWhiteApplied =
        doc.dipToColorRgbEquals(appliedRgb, doc.dipToColorWhiteRgb);
    final i18n = ShellHwcodecBezierDip4PanelsI18n.of(context);
    final last = _last;
    final badgeLabel = i18n.dipStatusBadge(hasAppliedRgb ? appliedRgb.cast<int>() : null);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        key: const Key('inspector-dip-section'),
        color: Color(EditingBayPalette.of(context).surface),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(
            color: Color(
              hasAppliedRgb
                  ? EditingBayPalette.of(context).accent
                  : EditingBayPalette.of(context).hairline,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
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
                    i18n.dipPanelTitle,
                    style: TextStyle(
                      color: Color(EditingBayPalette.of(context).textPrimary),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Directionality(
                    key: const Key('x53_dip_to_color_technical_ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      'RGB(${_r.text},${_g.text},${_b.text}) · ${_before.text}/${_after.text}f',
                      style: TextStyle(
                        color: Color(EditingBayPalette.of(context).textSecondary),
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Container(
                    key: const Key('inspector-dip-status-badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Color(
                        hasAppliedRgb
                            ? EditingBayPalette.of(context).accent
                            : EditingBayPalette.of(context).surfaceRaised,
                      ),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Color(
                          hasAppliedRgb
                              ? EditingBayPalette.of(context).accent
                              : EditingBayPalette.of(context).hairline,
                        ),
                      ),
                    ),
                    child: Text(
                      badgeLabel,
                      style: TextStyle(
                        color: Color(
                          hasAppliedRgb
                              ? EditingBayPalette.of(context).onAccent
                              : EditingBayPalette.of(context).textSecondary,
                        ),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                i18n.dipSelectionSummary(leftId, rightId),
                key: const Key('inspector-dip-pair'),
                style: TextStyle(
                  color: Color(EditingBayPalette.of(context).textSecondary),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                i18n.dipCurrentCutSummary(hasAppliedRgb ? appliedRgb.cast<int>() : null),
                key: const Key('inspector-dip-state'),
                style: TextStyle(
                  color: Color(EditingBayPalette.of(context).textPrimary),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                    key: const Key('inspector-dip-preset-black'),
                    onPressed: () => _setRgb(doc.dipToColorBlackRgb),
                    style: _presetStyle(selected: isBlackSelected),
                    child: Text(i18n.dipBlackPresetLabel(isBlackApplied)),
                  ),
                  OutlinedButton(
                    key: const Key('inspector-dip-preset-white'),
                    onPressed: () => _setRgb(doc.dipToColorWhiteRgb),
                    style: _presetStyle(selected: isWhiteSelected),
                    child: Text(i18n.dipWhitePresetLabel(isWhiteApplied)),
                  ),
                  Container(
                    key: const Key('inspector-dip-swatch'),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: swatchColor,
                      border: Border.all(
                        width: currentRgb == null ? 1.5 : 1,
                        color: Color(
                          currentRgb == null
                              ? EditingBayPalette.of(context).statusError
                              : EditingBayPalette.of(context).hairline,
                        ),
                      ),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('inspector-dip-rgb-r'),
                      controller: _r,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        color: Color(EditingBayPalette.of(context).textPrimary),
                        fontSize: 13,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: _fieldDecoration('R (0-255)'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      key: const Key('inspector-dip-rgb-g'),
                      controller: _g,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        color: Color(EditingBayPalette.of(context).textPrimary),
                        fontSize: 13,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: _fieldDecoration('G (0-255)'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      key: const Key('inspector-dip-rgb-b'),
                      controller: _b,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        color: Color(EditingBayPalette.of(context).textPrimary),
                        fontSize: 13,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: _fieldDecoration('B (0-255)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('inspector-dip-before'),
                      controller: _before,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        color: Color(EditingBayPalette.of(context).textPrimary),
                        fontSize: 13,
                      ),
                      decoration: _fieldDecoration(i18n.dipBeforeFramesLabel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('inspector-dip-after'),
                      controller: _after,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        color: Color(EditingBayPalette.of(context).textPrimary),
                        fontSize: 13,
                      ),
                      decoration: _fieldDecoration(i18n.dipAfterFramesLabel),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilledButton(
                    key: const Key('inspector-dip-apply'),
                    style: FilledButton.styleFrom(
                      minimumSize: _touch,
                      backgroundColor: Color(EditingBayPalette.of(context).accent),
                      foregroundColor: Color(EditingBayPalette.of(context).onAccent),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                    ),
                    onPressed: _apply,
                    child: Text(i18n.dipApplyButton),
                  ),
                  OutlinedButton(
                    key: const Key('inspector-dip-remove'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: _touch,
                      foregroundColor: Color(EditingBayPalette.of(context).textPrimary),
                      side: BorderSide(
                        color: Color(EditingBayPalette.of(context).hairline),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                    ),
                    onPressed: existing == null ? null : _remove,
                    child: Text(i18n.dipRemoveButton),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                i18n.dipFooterHonesty,
                style: TextStyle(
                  color: Color(EditingBayPalette.of(context).textSecondary),
                  fontSize: 12,
                ),
              ),
              if (last != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Color(
                      last.ok
                          ? EditingBayPalette.of(context).statusOk
                          : EditingBayPalette.of(context).statusError,
                    ).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(
                        last.ok
                            ? EditingBayPalette.of(context).statusOk
                            : EditingBayPalette.of(context).statusError,
                      ),
                    ),
                  ),
                  child: Text(
                    i18n.formatDipOutcome(ok: last.ok, isRemove: _lastWasRemove, errorCode: last.code, rawMessage: last.message),
                    key: Key(
                      last.ok ? 'inspector-dip-status' : 'inspector-dip-error',
                    ),
                    style: TextStyle(
                      color: Color(EditingBayPalette.of(context).textPrimary),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
