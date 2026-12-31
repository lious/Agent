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
import 'package:studio_editor_ui/preview_workbench_4bars_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/studio_document.dart' as doc;

enum _BgValidationErrorKind {
  outOfRange,
  opaqueOnly,
}

final class _OpaqueBgPreset {
  const _OpaqueBgPreset({
    required this.keyId,
    required this.rgba,
  });

  final String keyId;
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
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  Color get _bgSurface => Color(_palette.canvas);
  Color get _bgCard => Color(_palette.surface);
  Color get _borderColor => Color(_palette.hairline);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentBlocked => Color(_palette.statusError);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textMuted => Color(_palette.textSecondary);

  static const List<_OpaqueBgPreset> _presets = <_OpaqueBgPreset>[
    _OpaqueBgPreset(
      keyId: 'black',
      rgba: <num>[0.0, 0.0, 0.0, 1.0],
    ),
    _OpaqueBgPreset(
      keyId: 'cinema-gray',
      rgba: <num>[18 / 255, 21 / 255, 28 / 255, 1.0],
    ),
    _OpaqueBgPreset(
      keyId: 'white',
      rgba: <num>[1.0, 1.0, 1.0, 1.0],
    ),
    _OpaqueBgPreset(
      keyId: 'chroma-green',
      rgba: <num>[0.0, 1.0, 0.0, 1.0],
    ),
    _OpaqueBgPreset(
      keyId: 'chroma-blue',
      rgba: <num>[0.0, 0.0, 1.0, 1.0],
    ),
  ];

  late final TextEditingController _rController;
  late final TextEditingController _gController;
  late final TextEditingController _bController;

  late String _sequenceId;
  late List<num> _currentRgba;
  _BgValidationErrorKind? _validationErrorKind;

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
    _validationErrorKind = null;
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
        _validationErrorKind = _BgValidationErrorKind.outOfRange;
      } else {
        _validationErrorKind = null;
      }
    });
  }

  void _emitOpaqueRgba(List<num> rgba) {
    if (doc.parseOpaqueSequenceBackgroundRgba(rgba) == null) {
      setState(() {
        _validationErrorKind = _BgValidationErrorKind.opaqueOnly;
      });
      return;
    }
    setState(() {
      _currentRgba = List<num>.unmodifiable(rgba);
      _rController.text = _formatChannel(rgba[0]);
      _gController.text = _formatChannel(rgba[1]);
      _bController.text = _formatChannel(rgba[2]);
      _validationErrorKind = null;
    });
    widget.onEmitOperation(
      doc.SetSequenceBackgroundRgba(_sequenceId, rgba),
    );
  }

  void _applyCustomRgb() {
    final parsed = _parseDraftOpaqueRgba();
    if (parsed == null) {
      setState(() {
        _validationErrorKind = _BgValidationErrorKind.outOfRange;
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
    final i18n = PreviewWorkbench4BarsI18n.of(context);
    final draftRgba = _parseDraftOpaqueRgba();
    final validationError = switch (_validationErrorKind) {
      null => null,
      _BgValidationErrorKind.outOfRange => i18n.bgValidationOutOfRange(),
      _BgValidationErrorKind.opaqueOnly => i18n.bgValidationOpaqueOnly(),
    };
    final canSubmit = draftRgba != null && _validationErrorKind == null;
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
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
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
              Text(
                i18n.bgStripTitle(_sequenceId),
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                i18n.bgCurrentReadout(
                  _formatChannel(_currentRgba[0]),
                  _formatChannel(_currentRgba[1]),
                  _formatChannel(_currentRgba[2]),
                ),
                style: TextStyle(color: _textMuted, fontSize: 12),
              ),
              Directionality(
                key: const Key('a50_sequence_bg_rgba_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  'RGBA #RRGGBBAA',
                  style: TextStyle(color: _textMuted, fontSize: 11),
                ),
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
                          Flexible(
                            child: Text(
                              i18n.bgPresetLabel(preset.keyId),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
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
                  style: TextStyle(color: _textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'R (0.0–1.0)',
                    labelStyle: TextStyle(color: _textMuted, fontSize: 12),
                    filled: true,
                    fillColor: _bgCard,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('seq-bg-input-g'),
                  controller: _gController,
                  onChanged: _onChannelChanged,
                  style: TextStyle(color: _textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'G (0.0–1.0)',
                    labelStyle: TextStyle(color: _textMuted, fontSize: 12),
                    filled: true,
                    fillColor: _bgCard,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('seq-bg-input-b'),
                  controller: _bController,
                  onChanged: _onChannelChanged,
                  style: TextStyle(color: _textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'B (0.0–1.0)',
                    labelStyle: TextStyle(color: _textMuted, fontSize: 12),
                    filled: true,
                    fillColor: _bgCard,
                    border: const OutlineInputBorder(),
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
                  child: Text(i18n.bgApplyButton()),
                ),
              ),
            ],
          ),
          if (validationError != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _accentBlocked.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accentBlocked),
              ),
              child: Text(
                validationError,
                style: TextStyle(
                  color: _accentBlocked,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            i18n.bgFooterHonesty(),
            style: TextStyle(color: _textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
