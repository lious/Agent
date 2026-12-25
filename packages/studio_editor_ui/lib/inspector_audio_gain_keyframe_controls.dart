/// P0-C UI Batch 27 & Slice A14: Inline reversible audio clip volume keyframe
/// controls mounted in [ProfessionalInspector] '混音' tab. Strictly reuses
/// `doc.SetGainKeyframe` / `doc.RemoveGainKeyframe` (`clip_gain_edit.dart`),
/// aligns frame-quantized playhead local time to the 48kHz audio sample grid
/// via `doc.quantizeAudioSample`, fails closed on out-of-clip playhead or
/// multi-selected audio clips, and never touches audio track mute/solo,
/// official Limiter export gate, or voice cloning.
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
  static const Key summaryKey = Key('p0c-audio-gain-kf-summary');
  static const Key interpLinearKey = Key('p0c-audio-gain-kf-interp-linear');
  static const Key interpHoldKey = Key('p0c-audio-gain-kf-interp-hold');
  static const Key preset0Key = Key('p0c-audio-gain-kf-preset-0');
  static const Key presetNeg6Key = Key('p0c-audio-gain-kf-preset-neg6');
  static const Key presetNeg12Key = Key('p0c-audio-gain-kf-preset-neg12');
  static const Key presetNeg96Key = Key('p0c-audio-gain-kf-preset-neg96');

  @override
  State<InspectorAudioGainKeyframeControls> createState() =>
      _InspectorAudioGainKeyframeControlsState();
}

final class _ResolvedAudioClip {
  const _ResolvedAudioClip({
    required this.id,
    required this.startQ,
    required this.durationQ,
    required this.keyframeCount,
  });

  final String id;
  final doc.Q startQ;
  final doc.Q durationQ;
  final int keyframeCount;
}

final class _AudioSelectionResolution {
  const _AudioSelectionResolution({
    this.target,
    this.ambiguous = false,
  });

  final _ResolvedAudioClip? target;
  final bool ambiguous;
}

class _InspectorAudioGainKeyframeControlsState
    extends State<InspectorAudioGainKeyframeControls> {
  double _gainDb = -6.0;
  String _interpolation = 'linear';
  String? _inlineFeedback;
  bool _isError = false;

  static const List<(double, String, Key)> _gainPresets = <(double, String, Key)>[
    (0.0, '0 dB 复原', InspectorAudioGainKeyframeControls.preset0Key),
    (-6.0, '-6 dB', InspectorAudioGainKeyframeControls.presetNeg6Key),
    (-12.0, '-12 dB', InspectorAudioGainKeyframeControls.presetNeg12Key),
    (-96.0, '-96 dB 静音', InspectorAudioGainKeyframeControls.presetNeg96Key),
  ];

  int _countGainKeyframes(Map<String, dynamic> rawDoc, Map clip) {
    final effectIds = (clip['effectIds'] as List?) ?? const [];
    if (effectIds.isEmpty) return 0;
    final effects = (rawDoc['effects'] as List?) ?? const [];
    var count = 0;
    for (final id in effectIds) {
      for (final rawEffect in effects) {
        final effect = rawEffect as Map;
        if (effect['id'] == id && effect['type'] == 'gain') {
          count += ((effect['keyframes'] as List?) ?? const []).length;
        }
      }
    }
    return count;
  }

  _AudioSelectionResolution _resolveAudioTarget(doc.ProjectDocument document) {
    final rawDoc = document.toJson();
    final seq = (rawDoc['sequences'] as List?)?.first as Map?;
    if (seq == null) return const _AudioSelectionResolution();

    final byId = <String, _ResolvedAudioClip>{};
    final ordered = <_ResolvedAudioClip>[];
    for (final t in seq['tracks'] as List? ?? const []) {
      final track = t as Map;
      if (track['kind'] != 'audio') continue;
      var cursor = doc.Q.of(0);
      for (final item in track['items'] as List? ?? const []) {
        final clip = item as Map;
        final range = clip['timelineRange'] as Map?;
        final durJson = range?['duration'];
        final durQ = durJson is Map<String, dynamic>
            ? doc.Q.fromJson(durJson)
            : durJson is Map
                ? doc.Q.fromJson(Map<String, dynamic>.from(durJson))
                : doc.Q.of(0);
        if (clip['source'] != null && clip['id'] is String) {
          final resolved = _ResolvedAudioClip(
            id: clip['id'] as String,
            startQ: cursor,
            durationQ: durQ,
            keyframeCount: _countGainKeyframes(rawDoc, clip),
          );
          byId[resolved.id] = resolved;
          ordered.add(resolved);
        }
        cursor = cursor + durQ;
      }
    }

    final selectedMatches = <_ResolvedAudioClip>[];
    for (final selectedClip in widget.controller.session.selected) {
      final match = byId[selectedClip.id];
      if (match != null) selectedMatches.add(match);
    }
    if (selectedMatches.length > 1) {
      return const _AudioSelectionResolution(ambiguous: true);
    }
    if (selectedMatches.length == 1) {
      return _AudioSelectionResolution(target: selectedMatches.single);
    }
    if (ordered.isEmpty) return const _AudioSelectionResolution();
    return _AudioSelectionResolution(target: ordered.first);
  }

  doc.Q? _quantizedPlayheadLocalTime(
    doc.ProjectDocument document,
    _ResolvedAudioClip target,
  ) {
    final playheadQ = doc.Q(
      BigInt.from(widget.controller.session.playheadUs),
      BigInt.from(1000000),
    );
    final localQ = playheadQ - target.startQ;
    if (localQ < doc.Q.of(0) || localQ > target.durationQ) {
      return null;
    }
    final seq = (document.toJson()['sequences'] as List?)?.first as Map?;
    final fr = seq?['frameRate'] as Map?;
    final fps = doc.FrameRate(
      (fr?['n'] as num?)?.toInt() ?? 30,
      (fr?['d'] as num?)?.toInt() ?? 1,
    );
    final frameQuantized = fps.quantize(localQ, doc.Rounding.tiesToEven);
    var sampleQuantized = doc.quantizeAudioSample(
      frameQuantized,
      doc.Rounding.tiesToEven,
    );
    if (sampleQuantized < doc.Q.of(0)) {
      sampleQuantized = doc.Q.of(0);
    } else if (sampleQuantized > target.durationQ) {
      sampleQuantized = doc.quantizeAudioSample(
        target.durationQ,
        doc.Rounding.floor,
      );
    }
    return sampleQuantized;
  }

  String _formatSeconds(doc.Q q) => '${(q.n.toDouble() / q.d.toDouble()).toStringAsFixed(2)}s';

  ButtonStyle _buttonStyle({required bool active}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      backgroundColor: Color(
        active ? EditingBayTokens.accent : EditingBayTokens.surfaceRaised,
      ),
      foregroundColor: Color(
        active ? EditingBayTokens.onAccent : EditingBayTokens.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          active ? EditingBayTokens.accent : EditingBayTokens.hairline,
        ),
      ),
    );
  }

  void _addGainKeyframe() {
    final document = widget.controller.nleDocument;
    final resolution = _resolveAudioTarget(document);
    if (resolution.ambiguous) {
      setState(() {
        _isError = true;
        _inlineFeedback =
            'AMBIGUOUS_AUDIO_SELECTION：已选中多个音频片段，请单选一条音频片段';
      });
      return;
    }
    final target = resolution.target;
    if (target == null) {
      setState(() {
        _isError = true;
        _inlineFeedback = 'CLIP_NOT_FOUND：当前序列无可用音频片段';
      });
      return;
    }
    final localTime = _quantizedPlayheadLocalTime(document, target);
    if (localTime == null) {
      setState(() {
        _isError = true;
        _inlineFeedback =
            'PLAYHEAD_OUT_OF_CLIP：播放头不在目标音频片段范围内，请先将播放头移至该片段内';
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetGainKeyframe(
        target.id,
        localTime,
        _gainDb,
        interpolation: _interpolation,
      ),
      okMessage:
          '已写入音频音量关键帧（${target.id} @ ${_formatSeconds(localTime)}，${_gainDb.toStringAsFixed(1)} dB）',
      idPrefix: 'pro-gain-kf',
    );
    setState(() {
      _isError = !outcome.ok;
      _inlineFeedback = outcome.message;
    });
  }

  void _removeGainKeyframe() {
    final document = widget.controller.nleDocument;
    final resolution = _resolveAudioTarget(document);
    if (resolution.ambiguous) {
      setState(() {
        _isError = true;
        _inlineFeedback =
            'AMBIGUOUS_AUDIO_SELECTION：已选中多个音频片段，请单选一条音频片段';
      });
      return;
    }
    final target = resolution.target;
    if (target == null) {
      setState(() {
        _isError = true;
        _inlineFeedback = 'CLIP_NOT_FOUND：当前序列无可用音频片段';
      });
      return;
    }
    final localTime = _quantizedPlayheadLocalTime(document, target);
    if (localTime == null) {
      setState(() {
        _isError = true;
        _inlineFeedback =
            'PLAYHEAD_OUT_OF_CLIP：播放头不在目标音频片段范围内，请先将播放头移至该片段内';
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.RemoveGainKeyframe(target.id, localTime),
      okMessage:
          '已移除音频音量关键帧（${target.id} @ ${_formatSeconds(localTime)}）',
      idPrefix: 'pro-gain-kf',
    );
    setState(() {
      _isError = !outcome.ok;
      _inlineFeedback = outcome.message;
    });
  }

  String _buildSummaryText(doc.ProjectDocument document) {
    final resolution = _resolveAudioTarget(document);
    if (resolution.ambiguous) {
      return '状态：已多选多个音频片段，请单选一条音频片段';
    }
    final target = resolution.target;
    if (target == null) {
      return '状态：当前序列无可用音频片段';
    }
    final localTime = _quantizedPlayheadLocalTime(document, target);
    final timeLabel = localTime == null
        ? '播放头不在当前片段内'
        : '局部时间 ${_formatSeconds(localTime)}';
    return '目标：${target.id} · $timeLabel · 已打点 ${target.keyframeCount} 个';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller.session,
      builder: (context, _) {
        final document = widget.controller.nleDocument;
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
              const SizedBox(height: 4),
              Text(
                _buildSummaryText(document),
                key: InspectorAudioGainKeyframeControls.summaryKey,
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 11,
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
                  for (final preset in _gainPresets)
                    OutlinedButton(
                      key: preset.$3,
                      style: _buttonStyle(
                        active: (_gainDb - preset.$1).abs() < 0.05,
                      ),
                      onPressed: () => setState(() => _gainDb = preset.$1),
                      child: Text(preset.$2),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: InspectorAudioGainKeyframeControls.interpLinearKey,
                    style: _buttonStyle(active: _interpolation == 'linear'),
                    onPressed: () => setState(() => _interpolation = 'linear'),
                    child: const Text('线性'),
                  ),
                  OutlinedButton(
                    key: InspectorAudioGainKeyframeControls.interpHoldKey,
                    style: _buttonStyle(active: _interpolation == 'hold'),
                    onPressed: () => setState(() => _interpolation = 'hold'),
                    child: const Text('定格'),
                  ),
                  ElevatedButton(
                    key: InspectorAudioGainKeyframeControls.addButtonKey,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: _addGainKeyframe,
                    child: const Text('写入音量关键帧'),
                  ),
                  OutlinedButton(
                    key: InspectorAudioGainKeyframeControls.removeButtonKey,
                    style: _buttonStyle(active: false),
                    onPressed: _removeGainKeyframe,
                    child: const Text('移除音量关键帧'),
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
      },
    );
  }
}
