// Batch 4 Slice 1: inline "圆形虹膜擦除" (G9 irisWipe) Inspector controls.
// Web-safe pure Flutter/Dart UI: zero dart:io, zero dart:ffi, zero modals.
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';

const _touch = Size(48, 48);
final _touchStyle = OutlinedButton.styleFrom(minimumSize: _touch);

String _modeLabel(String mode) =>
    mode == 'close' ? '中心收合（close）' : '中心展开（open）';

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

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final scheme = Theme.of(context).colorScheme;
    final leftId = _leftId;
    _syncFromDocument(leftId);
    final existing =
        leftId == null ? null : c.irisWipeTransitionForLeftClip(leftId);
    final rightId = leftId == null ? null : c.pushRightNeighbourId(leftId);
    final appliedMode = existing == null
        ? null
        : (existing['parameters'] as Map)['mode'] as String?;
    final last = _last;

    Widget modeButton(String mode, String keyName, String label) {
      final selected = _mode == mode;
      final applied = appliedMode == mode;
      return OutlinedButton(
        key: Key(keyName),
        onPressed: () => setState(() => _mode = mode),
        style: OutlinedButton.styleFrom(
          minimumSize: _touch,
          backgroundColor: selected ? scheme.primaryContainer : null,
          side: BorderSide(
            width: selected ? 2 : 1,
            color: selected ? scheme.primary : scheme.outline,
          ),
        ),
        child: Text('$label${applied ? ' ●' : ''}'),
      );
    }

    return Column(
      key: const Key('inspector-iris-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        const Text(
          '圆形虹膜擦除（Iris Wipe）studio.fx/irisWipeTransition@1.0.0',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        Text(
          leftId == null
              ? '未选中片段'
              : '左片段：$leftId → 右片段：${rightId ?? "无相邻片段"}',
          key: const Key('inspector-iris-pair'),
        ),
        Text(
          appliedMode != null
              ? '当前切点：圆形虹膜擦除 · ${_modeLabel(appliedMode)}'
              : '当前切点：无圆形虹膜擦除转场',
          key: const Key('inspector-iris-state'),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            modeButton('open', 'inspector-iris-mode-open', '中心展开（open）'),
            modeButton('close', 'inspector-iris-mode-close', '中心收合（close）'),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('inspector-iris-before'),
                controller: _before,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '切点前（工程帧）'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('inspector-iris-after'),
                controller: _after,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '切点后（工程帧）'),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton(
              key: const Key('inspector-iris-apply'),
              style: FilledButton.styleFrom(minimumSize: _touch),
              onPressed: _apply,
              child: const Text('应用虹膜擦除'),
            ),
            OutlinedButton(
              key: const Key('inspector-iris-remove'),
              style: _touchStyle,
              onPressed: existing == null ? null : _remove,
              child: const Text('移除 Iris'),
            ),
          ],
        ),
        const Text(
          '支持中心展开（open）/ 中心收合（close）两态切换，零弹窗；与其他转场或变速曲线互斥时显示拒绝码。不附加转场音频淡化。',
          style: TextStyle(fontSize: 12),
        ),
        if (last != null)
          Text(
            last.message,
            key: Key(
              last.ok ? 'inspector-iris-status' : 'inspector-iris-error',
            ),
          ),
      ],
    );
  }
}
