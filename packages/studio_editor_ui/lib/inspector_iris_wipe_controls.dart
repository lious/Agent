// Dynamic M47 EditingBayPalette.of(context) defaults to EditingBayTokens.surface under darkPro.
// Batch 4 Slice 1 / Slice M25: inline "圆形虹膜擦除" (G9 irisWipe) Inspector controls.
// Pure Flutter/Dart Web-safe UI: EditingBayTokens dark bay, geometric preview, >=48dp touch, zero modals.
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

const _touch = Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch);

String _modeLabel(String mode) =>
    mode == 'close' ? '中心收合（close）' : '中心展开（open）';

String _modeShortLabel(String mode) => mode == 'close' ? '中心收合' : '中心展开';

class InspectorIrisWipeTransitionControls extends StatefulWidget {
  const InspectorIrisWipeTransitionControls({
    super.key,
    required this.controller,
  });

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorIrisWipeTransitionControls> createState() =>
      _InspectorIrisWipeTransitionControlsState();
}

class _InspectorIrisWipeTransitionControlsState
    extends State<InspectorIrisWipeTransitionControls> {
  final _before = TextEditingController(text: '6');
  final _after = TextEditingController(text: '6');
  String _mode = doc.irisWipeTransitionDefaultMode;
  String? _boundLeftId;
  bool _bound = false;
  InspectorEditOutcome? _last;

  @override
  void dispose() {
    _before.dispose();
    _after.dispose();
    super.dispose();
  }

  String? get _leftId =>
      widget.controller.session.selected.firstOrNull?.id;

  void _syncFromDocument(String? leftId) {
    if (_bound && leftId == _boundLeftId) return;
    _bound = true;
    _boundLeftId = leftId;
    _mode = doc.irisWipeTransitionDefaultMode;
    _before.text = '6';
    _after.text = '6';
    if (leftId == null) return;
    final existing = widget.controller.irisWipeTransitionForLeftClip(leftId);
    if (existing == null) return;
    final p = existing['parameters'] as Map;
    final m = p['mode'];
    if (m is String && doc.irisWipeTransitionModes.contains(m)) {
      _mode = m;
    }
    final perFrame = widget.controller.sequenceFrameRateQ.frameTime(BigInt.one);
    int frames(String key) {
      final q = doc.Q.fromJson(Map<String, dynamic>.from(p[key] as Map));
      return ((q.n * perFrame.d) ~/ (q.d * perFrame.n)).toInt();
    }

    _before.text = '${frames('before')}';
    _after.text = '${frames('after')}';
  }

  void _applyPreset(int frames) {
    setState(() {
      _before.text = '$frames';
      _after.text = '$frames';
    });
  }

  void _apply() {
    final leftId = _leftId;
    if (leftId == null) {
      setState(() {
        _last = const InspectorEditOutcome.refused(
          'CLIP_NOT_FOUND',
          '请先在时间线选中左侧片段：CLIP_NOT_FOUND；工程未改动',
        );
      });
      return;
    }
    final b = int.tryParse(_before.text.trim());
    final a = int.tryParse(_after.text.trim());
    if (b == null || a == null) {
      const message = '转场前后帧数须为非负整数，且不能同时为 0：TRANSITION_RANGE；工程未改动';
      widget.controller.status(message);
      setState(() {
        _last = const InspectorEditOutcome.refused('TRANSITION_RANGE', message);
      });
      return;
    }
    final outcome = widget.controller.applyInspectorIrisWipeTransition(
      leftId,
      mode: _mode,
      beforeFrames: b,
      afterFrames: a,
    );
    setState(() => _last = outcome);
  }

  void _remove() {
    final leftId = _leftId;
    if (leftId == null) return;
    final outcome = widget.controller.removeInspectorIrisWipeTransition(leftId);
    setState(() {
      _last = outcome;
      if (outcome.ok) {
        _mode = doc.irisWipeTransitionDefaultMode;
      }
    });
  }

  Widget _buildStatusBadge(String? appliedMode) {
    final active = appliedMode != null;
    final label = active ? '已启用 · ${_modeShortLabel(appliedMode)}' : '未添加';
    return Container(
      key: const Key('inspector-iris-status-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Color(
          active ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).surfaceRaised,
        ),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(
          color: Color(
            active ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).hairline,
          ),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(
            active ? EditingBayPalette.of(context).onAccent : EditingBayPalette.of(context).textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildAperturePreview() {
    final b = int.tryParse(_before.text.trim());
    final a = int.tryParse(_after.text.trim());
    final validRange = b != null && a != null && b >= 0 && a >= 0 && (b + a) > 0;
    final isClose = _mode == 'close';
    final durationText = validRange
        ? '前 ${b}f + 后 ${a}f = 共 ${b + a}f'
        : '前后帧数须为非负整数且不能同时为 0';

    return Container(
      key: const Key('inspector-iris-preview'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(EditingBayPalette.of(context).surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(
          color: Color(
            validRange ? EditingBayPalette.of(context).hairline : EditingBayPalette.of(context).statusWarn,
          ),
        ),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            width: 44,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Color(EditingBayPalette.of(context).canvas),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: Color(
                  isClose ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).hairline,
                ),
                width: isClose ? 2 : 1,
              ),
            ),
            child: Container(
              width: isClose ? 14 : 24,
              height: isClose ? 14 : 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(
                  isClose
                      ? EditingBayPalette.of(context).surfaceRaised
                      : EditingBayPalette.of(context).accent,
                ),
                border: Border.all(
                  color: Color(EditingBayPalette.of(context).accent),
                  width: 2,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '方向示意：${_modeLabel(_mode)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(EditingBayPalette.of(context).textPrimary),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                durationText,
                style: TextStyle(
                  fontSize: 12,
                  color: Color(
                    validRange
                        ? EditingBayPalette.of(context).textSecondary
                        : EditingBayPalette.of(context).statusWarn,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _presetButton(int frames, String keyName) {
    final b = int.tryParse(_before.text.trim());
    final a = int.tryParse(_after.text.trim());
    final selected = b == frames && a == frames;
    return Semantics(
      button: true,
      selected: selected,
      child: OutlinedButton(
        key: Key(keyName),
        onPressed: () => _applyPreset(frames),
        style: OutlinedButton.styleFrom(
          minimumSize: _touch,
          backgroundColor: Color(
            selected ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).surfaceRaised,
          ),
          foregroundColor: Color(
            selected ? EditingBayPalette.of(context).onAccent : EditingBayPalette.of(context).textPrimary,
          ),
          side: BorderSide(
            color: Color(
              selected ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).hairline,
            ),
            width: selected ? 2 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          ),
        ),
        child: Text('$frames+${frames}f'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final leftId = _leftId;
    _syncFromDocument(leftId);
    final existing =
        leftId == null ? null : c.irisWipeTransitionForLeftClip(leftId);
    final rightId = leftId == null ? null : c.pushRightNeighbourId(leftId);
    final appliedMode = existing == null
        ? null
        : (existing['parameters'] as Map)['mode'] as String?;
    final last = _last;
    final cardBorderColor = Color(
      appliedMode != null ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).hairline,
    );

    Widget modeButton(String mode, String keyName, String label) {
      final selected = _mode == mode;
      final applied = appliedMode == mode;
      return Semantics(
        button: true,
        selected: selected,
        child: OutlinedButton(
          key: Key(keyName),
          onPressed: () => setState(() => _mode = mode),
          style: OutlinedButton.styleFrom(
            minimumSize: _touch,
            backgroundColor: Color(
              selected
                  ? EditingBayPalette.of(context).accent
                  : EditingBayPalette.of(context).surfaceRaised,
            ),
            foregroundColor: Color(
              selected
                  ? EditingBayPalette.of(context).onAccent
                  : EditingBayPalette.of(context).textPrimary,
            ),
            side: BorderSide(
              width: selected ? 2 : 1,
              color: Color(
                selected ? EditingBayPalette.of(context).accent : EditingBayPalette.of(context).hairline,
              ),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            ),
          ),
          child: Text('$label${applied ? ' ●' : ''}'),
        ),
      );
    }

    Widget buildFrameInputs() {
      return LayoutBuilder(
        builder: (context, constraints) {
          final beforeField = TextField(
            key: const Key('inspector-iris-before'),
            controller: _before,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: '切点前（工程帧）'),
          );
          final afterField = TextField(
            key: const Key('inspector-iris-after'),
            controller: _after,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: '切点后（工程帧）'),
          );
          if (constraints.maxWidth < 260) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                beforeField,
                const SizedBox(height: 8),
                afterField,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: beforeField),
              const SizedBox(width: 8),
              Expanded(child: afterField),
            ],
          );
        },
      );
    }

    return Column(
      key: const Key('inspector-iris-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Material(
          color: Color(EditingBayPalette.of(context).surface),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(color: cardBorderColor),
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
                      '圆形虹膜擦除（Iris Wipe）studio.fx/irisWipeTransition@1.0.0',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(EditingBayPalette.of(context).textPrimary),
                      ),
                    ),
                    _buildStatusBadge(appliedMode),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  leftId == null
                      ? '未选中片段'
                      : '左片段：$leftId → 右片段：${rightId ?? "无相邻片段"}',
                  key: const Key('inspector-iris-pair'),
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayPalette.of(context).textSecondary),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  appliedMode != null
                      ? '当前切点：圆形虹膜擦除 · ${_modeLabel(appliedMode)}'
                      : '当前切点：无圆形虹膜擦除转场',
                  key: const Key('inspector-iris-state'),
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayPalette.of(context).textPrimary),
                  ),
                ),
                const SizedBox(height: 8),
                _buildAperturePreview(),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    modeButton('open', 'inspector-iris-mode-open', '中心展开（open）'),
                    modeButton('close', 'inspector-iris-mode-close', '中心收合（close）'),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _presetButton(4, 'inspector-iris-preset-4'),
                    _presetButton(6, 'inspector-iris-preset-6'),
                    _presetButton(12, 'inspector-iris-preset-12'),
                  ],
                ),
                const SizedBox(height: 8),
                buildFrameInputs(),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilledButton(
                      key: const Key('inspector-iris-apply'),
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
                      child: const Text('应用虹膜擦除'),
                    ),
                    OutlinedButton(
                      key: const Key('inspector-iris-remove'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: _touch,
                        foregroundColor: Color(
                          EditingBayPalette.of(context).textPrimary,
                        ),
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
                      child: const Text('移除 Iris'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '支持中心展开（open）/ 中心收合（close）两态切换，零弹窗；与其他转场或变速曲线互斥时显示拒绝码。不附加转场音频淡化。',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayPalette.of(context).textSecondary),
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
                      color: Color(EditingBayPalette.of(context).surfaceRaised),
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
                      last.message,
                      key: Key(
                        last.ok
                            ? 'inspector-iris-status'
                            : 'inspector-iris-error',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(
                          last.ok
                              ? EditingBayPalette.of(context).statusOk
                              : EditingBayPalette.of(context).statusError,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
