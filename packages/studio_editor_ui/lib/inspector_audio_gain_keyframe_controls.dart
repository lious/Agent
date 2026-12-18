/// P0-C UI Batch 27: Inline reversible audio clip volume keyframe controls
/// mounted in [ProfessionalInspector] '混音' tab. Strictly reuses existing
/// `doc.SetGainKeyframe` / `doc.RemoveGainKeyframe` (`clip_gain_edit.dart`),
/// preserves `SetAudioTrackState`, and never touches `syncLock`, official
/// Limiter export gate, or voice cloning.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class InspectorAudioGainKeyframeControls extends StatefulWidget {
  const InspectorAudioGainKeyframeControls({
    super.key,
    required this.controller,
  });

  final ProfessionalWorkbenchController controller;

  static const Key panelKey = Key('p0c-audio-gain-kf-panel');
  static const Key addButtonKey = Key('p0c-audio-gain-kf-add');
  static const Key removeButtonKey = Key('p0c-audio-gain-kf-remove');

  @override
  State<InspectorAudioGainKeyframeControls> createState() =>
      _InspectorAudioGainKeyframeControlsState();
}

class _InspectorAudioGainKeyframeControlsState
    extends State<InspectorAudioGainKeyframeControls> {
  double _gainDb = -6.0;
  String _interpolation = 'linear';
  String? _inlineFeedback;
  bool _isError = false;

  String? _resolveAudioClipId(doc.ProjectDocument document) {
    final seq = (document.toJson()['sequences'] as List?)?.first as Map?;
    if (seq == null) return null;
    for (final t in seq['tracks'] as List? ?? const []) {
      final track = t as Map;
      if (track['kind'] != 'audio') continue;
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

  void _addGainKeyframe() {
    final document = widget.controller.nleDocument;
    final clipId = _resolveAudioClipId(document);
    if (clipId == null) {
      setState(() {
        _isError = true;
        _inlineFeedback = 'CLIP_NOT_FOUND：当前序列无可用音频片段';
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetGainKeyframe(
        clipId,
        _quantizedLocalTime(document),
        _gainDb,
        interpolation: _interpolation,
      ),
      okMessage: '已写入音频音量关键帧（${_gainDb.toStringAsFixed(1)} dB）',
      idPrefix: 'pro-gain-kf',
    );
    setState(() {
      _isError = !outcome.ok;
      _inlineFeedback = outcome.message;
    });
  }

  void _removeGainKeyframe() {
    final document = widget.controller.nleDocument;
    final clipId = _resolveAudioClipId(document);
    if (clipId == null) {
      setState(() {
        _isError = true;
        _inlineFeedback = 'CLIP_NOT_FOUND：当前序列无可用音频片段';
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.RemoveGainKeyframe(clipId, _quantizedLocalTime(document)),
      okMessage: '已移除音频音量关键帧',
      idPrefix: 'pro-gain-kf',
    );
    setState(() {
      _isError = !outcome.ok;
      _inlineFeedback = outcome.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: InspectorAudioGainKeyframeControls.panelKey,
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
          const Text(
            '音频片段音量关键帧（SetGainKeyframe，[-96, 12] dB）',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: _gainDb.clamp(-96.0, 12.0),
                  min: -96.0,
                  max: 12.0,
                  onChanged: (v) => setState(() => _gainDb = v),
                ),
              ),
              Text(
                '${_gainDb.toStringAsFixed(1)} dB',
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
                  key: InspectorAudioGainKeyframeControls.addButtonKey,
                  onPressed: _addGainKeyframe,
                  child: const Text('写入音量关键帧'),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: OutlinedButton(
                  key: InspectorAudioGainKeyframeControls.removeButtonKey,
                  onPressed: _removeGainKeyframe,
                  child: const Text('移除音量关键帧'),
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
