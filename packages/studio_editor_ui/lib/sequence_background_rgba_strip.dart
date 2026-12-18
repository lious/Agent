/// Pure-Flutter inline opaque sequence canvas background editor strip.
///
/// Directly wires [doc.SetSequenceBackgroundRgba] and
/// [doc.parseOpaqueSequenceBackgroundRgba]. Enforces opaque admission
/// (`a == 1.0`, zero alpha slider), blocks invalid values inline with
/// `TIMELINE_BACKGROUND_UNSUPPORTED`, opens zero modal dialogs, and emits
/// reversible edit operations via [onEmitOperation] without mutating project
/// JSON directly.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/studio_document.dart' as doc;

final class _OpaqueBgPreset {
  const _OpaqueBgPreset({
    required this.keyId,
    required this.label,
    required this.rgba,
  });

  final String keyId;
  final String label;
  final List<num> rgba;
}

class SequenceBackgroundRgbaStrip extends StatefulWidget {
  const SequenceBackgroundRgbaStrip({
    super.key,
    required this.document,
    required this.onEmitOperation,
  });

  final doc.ProjectDocument document;
  final ValueChanged<doc.EditOperation> onEmitOperation;

  @override
  State<SequenceBackgroundRgbaStrip> createState() =>
      _SequenceBackgroundRgbaStripState();
}

class _SequenceBackgroundRgbaStripState
    extends State<SequenceBackgroundRgbaStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  static const List<_OpaqueBgPreset> _presets = <_OpaqueBgPreset>[
    _OpaqueBgPreset(
      keyId: 'black',
      label: '纯黑 #000000',
      rgba: <num>[0.0, 0.0, 0.0, 1.0],
    ),
    _OpaqueBgPreset(
      keyId: 'cinema-gray',
      label: '影院深灰 #12151C',
      rgba: <num>[18 / 255, 21 / 255, 28 / 255, 1.0],
    ),
    _OpaqueBgPreset(
      keyId: 'white',
      label: '纯白 #FFFFFF',
      rgba: <num>[1.0, 1.0, 1.0, 1.0],
    ),
    _OpaqueBgPreset(
      keyId: 'chroma-green',
      label: '绿幕 #00FF00',
      rgba: <num>[0.0, 1.0, 0.0, 1.0],
    ),
    _OpaqueBgPreset(
      keyId: 'chroma-blue',
      label: '蓝幕 #0000FF',
      rgba: <num>[0.0, 0.0, 1.0, 1.0],
    ),
  ];

  late final TextEditingController _rController;
  late final TextEditingController _gController;
  late final TextEditingController _bController;

  late String _sequenceId;
  late List<num> _currentRgba;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _rController = TextEditingController();
    _gController = TextEditingController();
    _bController = TextEditingController();
    _syncFromDocument();
  }

  @override
  void didUpdateWidget(covariant SequenceBackgroundRgbaStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document != widget.document) {
      _syncFromDocument();
    }
  }

  @override
  void dispose() {
    _rController.dispose();
    _gController.dispose();
    _bController.dispose();
    super.dispose();
  }

  void _syncFromDocument() {
    final raw = widget.document.toJson();
    final sequences = raw['sequences'] as List;
    final seq = sequences.first as Map<String, dynamic>;
    _sequenceId = seq['id'] as String;
    final rawBg = seq['backgroundRGBA'];
    if (doc.parseOpaqueSequenceBackgroundRgba(rawBg) != null && rawBg is List) {
      _currentRgba = <num>[
        (rawBg[0] as num).toDouble(),
        (rawBg[1] as num).toDouble(),
        (rawBg[2] as num).toDouble(),
        1.0,
      ];
    } else {
      _currentRgba = const <num>[0.0, 0.0, 0.0, 1.0];
    }
    _rController.text = _formatChannel(_currentRgba[0]);
    _gController.text = _formatChannel(_currentRgba[1]);
    _bController.text = _formatChannel(_currentRgba[2]);
    _validationError = null;
  }

  String _formatChannel(num value) {
    final d = value.toDouble();
    if (d == d.roundToDouble()) {
      return d.toStringAsFixed(1);
    }
    return d.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');
  }

  List<num>? _parseDraftOpaqueRgba() {
    final r = double.tryParse(_rController.text.trim());
    final g = double.tryParse(_gController.text.trim());
    final b = double.tryParse(_bController.text.trim());
    if (r == null || g == null || b == null) {
      return null;
    }
    final candidate = <num>[r, g, b, 1.0];
    if (doc.parseOpaqueSequenceBackgroundRgba(candidate) == null) {
      return null;
    }
    return candidate;
  }

  void _onChannelChanged(String _) {
    final parsed = _parseDraftOpaqueRgba();
    setState(() {
      if (parsed == null) {
        _validationError =
            'TIMELINE_BACKGROUND_UNSUPPORTED：RGB 必须为 0.0–1.0 有限数值，且 Alpha 固定为 a = 1.0（不支持透明序列背景）。';
      } else {
        _validationError = null;
      }
    });
  }

  void _emitOpaqueRgba(List<num> rgba) {
    if (doc.parseOpaqueSequenceBackgroundRgba(rgba) == null) {
      setState(() {
        _validationError =
            'TIMELINE_BACKGROUND_UNSUPPORTED：仅允许不透明 RGB（0.0–1.0）与固定 a = 1.0。';
      });
      return;
    }
    setState(() {
      _currentRgba = List<num>.unmodifiable(rgba);
      _rController.text = _formatChannel(rgba[0]);
      _gController.text = _formatChannel(rgba[1]);
      _bController.text = _formatChannel(rgba[2]);
      _validationError = null;
    });
    widget.onEmitOperation(
      doc.SetSequenceBackgroundRgba(_sequenceId, rgba),
    );
  }

  void _applyCustomRgb() {
    final parsed = _parseDraftOpaqueRgba();
    if (parsed == null) {
      setState(() {
        _validationError =
            'TIMELINE_BACKGROUND_UNSUPPORTED：RGB 必须为 0.0–1.0 有限数值，且 Alpha 固定为 a = 1.0（不支持透明序列背景）。';
      });
      return;
    }
    _emitOpaqueRgba(parsed);
  }

  Color _previewColor(List<num> rgba) {
    final parsed8 = doc.parseOpaqueSequenceBackgroundRgba(rgba);
    if (parsed8 == null) {
      return const Color(0xFF000000); // data-swatch: default opaque black sequence canvas
    }
    return Color.fromARGB(255, parsed8[0], parsed8[1], parsed8[2]);
  }

  @override
  Widget build(BuildContext context) {
    final draftRgba = _parseDraftOpaqueRgba();
    final canSubmit = draftRgba != null && _validationError == null;
    final previewRgba = draftRgba ?? _currentRgba;

    return Container(
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: _previewColor(previewRgba),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _textMuted),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '序列画布不透明背景色（$_sequenceId）',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '当前：[${_formatChannel(_currentRgba[0])}, ${_formatChannel(_currentRgba[1])}, ${_formatChannel(_currentRgba[2])}, 1.0] · 固定 a = 1.0',
                style: const TextStyle(color: _textMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in _presets)
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 112,
                    minHeight: 48,
                  ),
                  child: InkWell(
                    key: Key('seq-bg-preset-${preset.keyId}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _emitOpaqueRgba(preset.rgba),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _bgCard,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: _previewColor(preset.rgba),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: _textMuted),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            preset.label,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('seq-bg-input-r'),
                  controller: _rController,
                  onChanged: _onChannelChanged,
                  style: const TextStyle(color: _textPrimary, fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'R (0.0–1.0)',
                    labelStyle: TextStyle(color: _textMuted, fontSize: 12),
                    filled: true,
                    fillColor: _bgCard,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('seq-bg-input-g'),
                  controller: _gController,
                  onChanged: _onChannelChanged,
                  style: const TextStyle(color: _textPrimary, fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'G (0.0–1.0)',
                    labelStyle: TextStyle(color: _textMuted, fontSize: 12),
                    filled: true,
                    fillColor: _bgCard,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('seq-bg-input-b'),
                  controller: _bController,
                  onChanged: _onChannelChanged,
                  style: const TextStyle(color: _textPrimary, fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'B (0.0–1.0)',
                    labelStyle: TextStyle(color: _textMuted, fontSize: 12),
                    filled: true,
                    fillColor: _bgCard,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 112, minHeight: 48),
                child: ElevatedButton(
                  key: const Key('seq-bg-apply-btn'),
                  onPressed: canSubmit ? _applyCustomRgb : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accentReady,
                    foregroundColor: _bgSurface,
                    disabledBackgroundColor: _bgCard,
                    disabledForegroundColor: _textMuted,
                    minimumSize: const Size(112, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('应用背景色'),
                ),
              ),
            ],
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _accentBlocked.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accentBlocked),
              ),
              child: Text(
                _validationError!,
                style: const TextStyle(
                  color: _accentBlocked,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            '固定不透明通道 a = 1.0，变更走 SetSequenceBackgroundRgba 可逆命令栈（支持撤销/重做），绝不放行透明背景。',
            style: TextStyle(color: _textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
