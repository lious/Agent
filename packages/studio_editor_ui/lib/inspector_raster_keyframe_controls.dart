/// P0-C UI Batch 27: Inline reversible `crop` & `colorBasic` raster keyframe
/// controls mounted in [ProfessionalInspector]. Pure Flutter Web-safe; uses
/// [EditingBayTokens], `>= 48x48dp` targets, zero modal popups, and dispatches
/// `SetRasterEffectKeyframe` / `RemoveRasterEffectKeyframe` through
/// `doc.applyEdit`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class InspectorRasterKeyframeControls extends StatefulWidget {
  const InspectorRasterKeyframeControls({
    super.key,
    required this.controller,
    required this.effectType,
  }) : assert(effectType == 'crop' || effectType == 'colorBasic');

  final ProfessionalWorkbenchController controller;
  final String effectType;

  static const Key cropPanelKey = Key('p0c-raster-kf-panel-crop');
  static const Key colorBasicPanelKey = Key('p0c-raster-kf-panel-colorBasic');

  static Key addButtonKey(String effectType) =>
      Key('p0c-raster-kf-add-$effectType');
  static Key removeButtonKey(String effectType) =>
      Key('p0c-raster-kf-remove-$effectType');

  @override
  State<InspectorRasterKeyframeControls> createState() =>
      _InspectorRasterKeyframeControlsState();
}

class _InspectorRasterKeyframeControlsState
    extends State<InspectorRasterKeyframeControls> {
  static const List<String> _cropParams = <String>[
    'left',
    'top',
    'right',
    'bottom',
  ];
  static const List<String> _colorBasicParams = <String>[
    'exposureStops',
    'contrast',
    'saturation',
  ];

  late String _selectedParam;
  String _interpolation = 'linear';
  double _value = 0.1;
  String? _inlineFeedback;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _selectedParam = _params.first;
    _value = _defaultSampleValue(_selectedParam);
  }

  List<String> get _params =>
      widget.effectType == 'crop' ? _cropParams : _colorBasicParams;

  double _defaultSampleValue(String param) => switch (param) {
    'exposureStops' => 0.5,
    'contrast' => 1.2,
    'saturation' => 1.2,
    _ => 0.1,
  };

  double _minFor(String param) => switch (param) {
    'exposureStops' => -8.0,
    _ => 0.0,
  };

  double _maxFor(String param) => switch (param) {
    'exposureStops' => 8.0,
    'contrast' || 'saturation' => 2.0,
    _ => 1.0,
  };

  String? _resolveVideoClipId(doc.ProjectDocument document) {
    final seq = (document.toJson()['sequences'] as List?)?.first as Map?;
    if (seq == null) return null;
    for (final t in seq['tracks'] as List? ?? const []) {
      final track = t as Map;
      if (track['kind'] != 'video') continue;
      for (final item in track['items'] as List? ?? const []) {
        final clip = item as Map;
        if (clip['source'] != null && clip['id'] is String) {
          return clip['id'] as String;
        }
      }
    }
    return null;
  }

  doc.Q _quantizedLocalTime(doc.ProjectDocument document) {
    final seq = (document.toJson()['sequences'] as List?)?.first as Map?;
    final fr = seq?['frameRate'] as Map?;
    final fps = doc.FrameRate(
      (fr?['n'] as num?)?.toInt() ?? 30,
      (fr?['d'] as num?)?.toInt() ?? 1,
    );
    return fps.quantize(doc.Q.of(0), doc.Rounding.tiesToEven);
  }

  void _addKeyframe() {
    final document = widget.controller.nleDocument;
    final clipId = _resolveVideoClipId(document);
    if (clipId == null) {
      setState(() {
        _isError = true;
        _inlineFeedback = 'CLIP_NOT_FOUND：当前序列无可用视频片段';
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetRasterEffectKeyframe(
        clipId,
        widget.effectType,
        _quantizedLocalTime(document),
        _selectedParam,
        _value,
        interpolation: _interpolation,
      ),
      okMessage: '已写入 ${widget.effectType}.$_selectedParam 关键帧',
      idPrefix: 'pro-raster-kf',
    );
    setState(() {
      _isError = !outcome.ok;
      _inlineFeedback = outcome.message;
    });
  }

  void _removeKeyframe() {
    final document = widget.controller.nleDocument;
    final clipId = _resolveVideoClipId(document);
    if (clipId == null) {
      setState(() {
        _isError = true;
        _inlineFeedback = 'CLIP_NOT_FOUND：当前序列无可用视频片段';
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.RemoveRasterEffectKeyframe(
        clipId,
        widget.effectType,
        _quantizedLocalTime(document),
        _selectedParam,
      ),
      okMessage: '已移除 ${widget.effectType}.$_selectedParam 关键帧',
      idPrefix: 'pro-raster-kf',
    );
    setState(() {
      _isError = !outcome.ok;
      _inlineFeedback = outcome.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final panelKey = widget.effectType == 'crop'
        ? InspectorRasterKeyframeControls.cropPanelKey
        : InspectorRasterKeyframeControls.colorBasicPanelKey;
    final title = widget.effectType == 'crop'
        ? '裁剪光栅关键帧（crop）'
        : '基础调色光栅关键帧（colorBasic）';

    return Container(
      key: panelKey,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.canvas),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in _params)
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  child: InkWell(
                    onTap: () => setState(() {
                      _selectedParam = p;
                      _value = _defaultSampleValue(p);
                    }),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _selectedParam == p
                            ? const Color(EditingBayTokens.surfaceRaised)
                            : const Color(EditingBayTokens.surface),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _selectedParam == p
                              ? const Color(EditingBayTokens.accent)
                              : const Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: Text(
                        p,
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: _value.clamp(
                    _minFor(_selectedParam),
                    _maxFor(_selectedParam),
                  ),
                  min: _minFor(_selectedParam),
                  max: _maxFor(_selectedParam),
                  onChanged: (v) => setState(() => _value = v),
                ),
              ),
              Text(
                _value.toStringAsFixed(2),
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in const <String>['linear', 'hold'])
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  child: OutlinedButton(
                    onPressed: () => setState(() => _interpolation = mode),
                    child: Text(mode == 'linear' ? '线性' : '定格'),
                  ),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: ElevatedButton(
                  key: InspectorRasterKeyframeControls.addButtonKey(
                    widget.effectType,
                  ),
                  onPressed: _addKeyframe,
                  child: const Text('写入关键帧'),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: OutlinedButton(
                  key: InspectorRasterKeyframeControls.removeButtonKey(
                    widget.effectType,
                  ),
                  onPressed: _removeKeyframe,
                  child: const Text('移除关键帧'),
                ),
              ),
            ],
          ),
          if (_inlineFeedback != null) ...[
            const SizedBox(height: 6),
            Text(
              _inlineFeedback!,
              style: TextStyle(
                color: _isError
                    ? const Color(EditingBayTokens.statusError)
                    : const Color(EditingBayTokens.statusOk),
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
