/// P0-C UI Batch 27, Slice A14 & Slice A25: Inline reversible audio clip volume
/// keyframe controls mounted in [ProfessionalInspector] '混音' tab. Strictly
/// reuses `doc.SetGainKeyframe` / `doc.RemoveGainKeyframe`
/// (`clip_gain_edit.dart`), aligns frame-quantized playhead local time to the
/// 48kHz audio sample grid via `doc.quantizeAudioSample`, fails closed on
/// out-of-clip playhead or multi-selected audio clips, and never touches audio
/// track mute/solo, official Limiter export gate, or voice cloning.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class InspectorAudioGainKeyframeControls extends StatefulWidget {
  const InspectorAudioGainKeyframeControls({
    super.key,
    required this.controller,
    this.onSummaryCopied,
  });

  final ProfessionalWorkbenchController controller;
  final ValueChanged<String>? onSummaryCopied;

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
  static const Key statusBadgeKey = Key('p0c-audio-gain-kf-status-badge');
  static const Key copySummaryKey = Key('p0c-audio-gain-kf-copy-summary');
  static const Key copiedNoticeKey = Key('p0c-audio-gain-kf-copied-notice');
  static const Key prevKeyframeKey = Key('a35-audio-gain-kf-prev');
  static const Key nextKeyframeKey = Key('a35-audio-gain-kf-next');
  static const Key clearAllKeyframesKey = Key('a35-audio-gain-kf-clear-all');
  static const Key keyframePositionBadgeKey = Key('a35-audio-gain-kf-position-badge');

  static const List<String> permanentHonestyLocks = <String>[
    'audioSampleGrid48kHz=true',
    'trackMuteSoloUntouched=true',
    'syncModeUntouched=true',
    'i023Closed=false',
    'defaultExportUsesLimiter=false',
    'verifiedOnCloudLinuxOnly=true',
  ];

  static String buildDeterministicGainSummary(
    doc.ProjectDocument document, {
    required List<String> selectedClipIds,
    required int playheadUs,
    required double gainDb,
    required String interpolation,
  }) {
    final resolution = _resolveAudioTargetForDocument(
      document,
      selectedClipIds: selectedClipIds,
    );
    final target = resolution.target;
    final localTime = target == null
        ? null
        : _quantizePlayheadLocalTimeForDocument(
            document,
            target,
            playheadUs: playheadUs,
          );
    final badge = _resolveStatusBadge(
      resolution: resolution,
      localTime: localTime,
    );
    final localLabel =
        localTime == null ? 'out_of_clip' : _formatSecondsStatic(localTime);
    final lines = <String>[
      'status=${badge.label}',
      'targetClipId=${target?.id ?? 'none'}',
      'playheadUs=$playheadUs',
      'localTime=$localLabel',
      'keyframeCount=${target?.keyframeCount ?? 0}',
      'gainDb=${gainDb.toStringAsFixed(1)}',
      'interpolation=$interpolation',
      ...permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

  @override
  State<InspectorAudioGainKeyframeControls> createState() =>
      _InspectorAudioGainKeyframeControlsState();
}

final class _GainKeyframeEntry {
  const _GainKeyframeEntry({
    required this.localTime,
    required this.valueDb,
    required this.interpolation,
  });

  final doc.Q localTime;
  final double valueDb;
  final String interpolation;
}

final class _KeyframeNavState {
  const _KeyframeNavState({
    required this.matchedIndex,
    required this.total,
    this.matchedKeyframe,
    this.prevKeyframe,
    this.nextKeyframe,
  });

  final int matchedIndex;
  final int total;
  final _GainKeyframeEntry? matchedKeyframe;
  final _GainKeyframeEntry? prevKeyframe;
  final _GainKeyframeEntry? nextKeyframe;
}

final class _ResolvedAudioClip {
  const _ResolvedAudioClip({
    required this.id,
    required this.startQ,
    required this.durationQ,
    required this.keyframes,
  });

  final String id;
  final doc.Q startQ;
  final doc.Q durationQ;
  final List<_GainKeyframeEntry> keyframes;
  int get keyframeCount => keyframes.length;
}

final class _AudioSelectionResolution {
  const _AudioSelectionResolution({
    this.target,
    this.ambiguous = false,
    this.isFallbackToFirst = false,
  });

  final _ResolvedAudioClip? target;
  final bool ambiguous;
  final bool isFallbackToFirst;
}

final class _GainStatusBadge {
  const _GainStatusBadge({
    required this.label,
    required this.colorValue,
  });

  final String label;
  final int colorValue;
}

List<_GainKeyframeEntry> _extractGainKeyframesInRawDoc(
  Map<String, dynamic> rawDoc,
  Map clip,
) {
  final effectIds = (clip['effectIds'] as List?) ?? const [];
  if (effectIds.isEmpty) return const <_GainKeyframeEntry>[];
  final effects = (rawDoc['effects'] as List?) ?? const [];
  final entries = <_GainKeyframeEntry>[];
  for (final id in effectIds) {
    for (final rawEffect in effects) {
      final effect = rawEffect as Map;
      if (effect['id'] == id && effect['type'] == 'gain') {
        for (final rawKf in (effect['keyframes'] as List?) ?? const []) {
          final kf = rawKf as Map;
          final rawTime = kf['localTime'] ?? kf['time'];
          if (rawTime is! Map) continue;
          final q = doc.Q.fromJson(Map<String, dynamic>.from(rawTime));
          final db = ((kf['value'] ?? kf['valueDb']) as num?)?.toDouble() ?? 0.0;
          final interp = kf['interpolation'] == 'hold' ? 'hold' : 'linear';
          entries.add(
            _GainKeyframeEntry(
              localTime: q,
              valueDb: db,
              interpolation: interp,
            ),
          );
        }
      }
    }
  }
  entries.sort((a, b) => a.localTime.compareTo(b.localTime));
  return List<_GainKeyframeEntry>.unmodifiable(entries);
}

int _timelineUsForKeyframe(_ResolvedAudioClip target, doc.Q localTime) {
  final absQ = target.startQ + localTime;
  final scaled = absQ.n * BigInt.from(1000000);
  final half = absQ.d ~/ BigInt.two;
  final us = ((scaled + half) ~/ absQ.d).toInt();
  return us < 0 ? 0 : us;
}

_KeyframeNavState _resolveKeyframeNavState(
  _ResolvedAudioClip target, {
  required int playheadUs,
}) {
  final kfs = target.keyframes;
  if (kfs.isEmpty) {
    return const _KeyframeNavState(matchedIndex: -1, total: 0);
  }
  final playheadQ = doc.Q(BigInt.from(playheadUs), BigInt.from(1000000));
  final rawLocalQ = playheadQ - target.startQ;
  if (rawLocalQ < doc.Q.of(0)) {
    return _KeyframeNavState(
      matchedIndex: -1,
      total: kfs.length,
      nextKeyframe: kfs.first,
    );
  }
  if (rawLocalQ > target.durationQ) {
    return _KeyframeNavState(
      matchedIndex: -1,
      total: kfs.length,
      prevKeyframe: kfs.last,
    );
  }
  final audioSampleLocalQ = doc.quantizeAudioSample(
    rawLocalQ,
    doc.Rounding.tiesToEven,
  );
  var matchedIndex = -1;
  _GainKeyframeEntry? matched;
  _GainKeyframeEntry? prevKf;
  _GainKeyframeEntry? nextKf;
  for (var i = 0; i < kfs.length; i++) {
    final kf = kfs[i];
    if (kf.localTime == audioSampleLocalQ) {
      matchedIndex = i;
      matched = kf;
    } else if (kf.localTime < audioSampleLocalQ) {
      prevKf = kf;
    } else if (nextKf == null && kf.localTime > audioSampleLocalQ) {
      nextKf = kf;
    }
  }
  return _KeyframeNavState(
    matchedIndex: matchedIndex,
    total: kfs.length,
    matchedKeyframe: matched,
    prevKeyframe: prevKf,
    nextKeyframe: nextKf,
  );
}

_AudioSelectionResolution _resolveAudioTargetForDocument(
  doc.ProjectDocument document, {
  required Iterable<String> selectedClipIds,
}) {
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
          keyframes: _extractGainKeyframesInRawDoc(rawDoc, clip),
        );
        byId[resolved.id] = resolved;
        ordered.add(resolved);
      }
      cursor = cursor + durQ;
    }
  }

  final selectedMatches = <_ResolvedAudioClip>[];
  for (final selectedId in selectedClipIds) {
    final match = byId[selectedId];
    if (match != null) selectedMatches.add(match);
  }
  if (selectedMatches.length > 1) {
    return const _AudioSelectionResolution(ambiguous: true);
  }
  if (selectedMatches.length == 1) {
    return _AudioSelectionResolution(target: selectedMatches.single);
  }
  if (ordered.isEmpty) return const _AudioSelectionResolution();
  return _AudioSelectionResolution(target: ordered.first, isFallbackToFirst: true);
}

doc.Q? _quantizePlayheadLocalTimeForDocument(
  doc.ProjectDocument document,
  _ResolvedAudioClip target, {
  required int playheadUs,
}) {
  final playheadQ = doc.Q(
    BigInt.from(playheadUs),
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

String _formatSecondsStatic(doc.Q q) =>
    '${(q.n.toDouble() / q.d.toDouble()).toStringAsFixed(2)}s';

_GainStatusBadge _resolveStatusBadge({
  required _AudioSelectionResolution resolution,
  required doc.Q? localTime,
}) {
  if (resolution.ambiguous) {
    return const _GainStatusBadge(
      label: '状态：多选歧义（请单选音频片段）',
      colorValue: EditingBayTokens.statusError,
    );
  }
  final target = resolution.target;
  if (target == null) {
    return const _GainStatusBadge(
      label: '状态：无可用音频片段',
      colorValue: EditingBayTokens.textSecondary,
    );
  }
  if (localTime == null) {
    return const _GainStatusBadge(
      label: '状态：播放头超出片段范围',
      colorValue: EditingBayTokens.statusWarn,
    );
  }
  if (target.keyframeCount > 0) {
    return _GainStatusBadge(
      label: '状态：已打点 ${target.keyframeCount} 个（就绪）',
      colorValue: EditingBayTokens.statusOk,
    );
  }
  return const _GainStatusBadge(
    label: '状态：待打点（就绪）',
    colorValue: EditingBayTokens.statusInfo,
  );
}

class _InspectorAudioGainKeyframeControlsState
    extends State<InspectorAudioGainKeyframeControls> {
  double _gainDb = -6.0;
  String _interpolation = 'linear';
  String? _inlineFeedback;
  bool _isError = false;
  bool _summaryCopied = false;
  String? _lastObservedContextKey;

  static const List<(double, String, Key)> _gainPresets =
      <(double, String, Key)>[
    (0.0, '0 dB 复原', InspectorAudioGainKeyframeControls.preset0Key),
    (-6.0, '-6 dB', InspectorAudioGainKeyframeControls.presetNeg6Key),
    (-12.0, '-12 dB', InspectorAudioGainKeyframeControls.presetNeg12Key),
    (-96.0, '-96 dB 静音', InspectorAudioGainKeyframeControls.presetNeg96Key),
  ];

  @override
  void initState() {
    super.initState();
    _lastObservedContextKey = _computeContextKey();
    widget.controller.session.addListener(_onSessionChanged);
  }

  @override
  void didUpdateWidget(
    covariant InspectorAudioGainKeyframeControls oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onSessionChanged);
      widget.controller.session.addListener(_onSessionChanged);
      _summaryCopied = false;
      _inlineFeedback = null;
      _isError = false;
      _lastObservedContextKey = _computeContextKey();
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onSessionChanged);
    super.dispose();
  }

  String _computeContextKey() {
    final document = widget.controller.nleDocument;
    final selectedIds = widget.controller.session.selected
        .map((c) => c.id)
        .toList(growable: false);
    final resolution = _resolveAudioTargetForDocument(
      document,
      selectedClipIds: selectedIds,
    );
    final target = resolution.target;
    return '${resolution.ambiguous}|${target?.id ?? ''}|'
        '${target?.keyframeCount ?? 0}|${widget.controller.session.playheadUs}';
  }

  void _onSessionChanged() {
    final nextKey = _computeContextKey();
    if (nextKey != _lastObservedContextKey) {
      _lastObservedContextKey = nextKey;
      if (_summaryCopied && mounted) {
        setState(() {
          _summaryCopied = false;
        });
      }
    }
  }

  _AudioSelectionResolution _resolveAudioTarget(doc.ProjectDocument document) {
    return _resolveAudioTargetForDocument(
      document,
      selectedClipIds: widget.controller.session.selected.map((c) => c.id),
    );
  }

  doc.Q? _quantizedPlayheadLocalTime(
    doc.ProjectDocument document,
    _ResolvedAudioClip target,
  ) {
    return _quantizePlayheadLocalTimeForDocument(
      document,
      target,
      playheadUs: widget.controller.session.playheadUs,
    );
  }

  String _formatSeconds(doc.Q q) => _formatSecondsStatic(q);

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
        _summaryCopied = false;
        _inlineFeedback =
            'AMBIGUOUS_AUDIO_SELECTION：已选中多个音频片段，请单选一条音频片段';
      });
      return;
    }
    final target = resolution.target;
    if (target == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = 'CLIP_NOT_FOUND：当前序列无可用音频片段';
      });
      return;
    }
    final nav = _resolveKeyframeNavState(
      target,
      playheadUs: widget.controller.session.playheadUs,
    );
    final localTime =
        nav.matchedKeyframe?.localTime ?? _quantizedPlayheadLocalTime(document, target);
    if (localTime == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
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
      _summaryCopied = false;
      _inlineFeedback = outcome.message;
    });
  }

  void _removeGainKeyframe() {
    final document = widget.controller.nleDocument;
    final resolution = _resolveAudioTarget(document);
    if (resolution.ambiguous) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback =
            'AMBIGUOUS_AUDIO_SELECTION：已选中多个音频片段，请单选一条音频片段';
      });
      return;
    }
    final target = resolution.target;
    if (target == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = 'CLIP_NOT_FOUND：当前序列无可用音频片段';
      });
      return;
    }
    final nav = _resolveKeyframeNavState(
      target,
      playheadUs: widget.controller.session.playheadUs,
    );
    final localTime =
        nav.matchedKeyframe?.localTime ?? _quantizedPlayheadLocalTime(document, target);
    if (localTime == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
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
      _summaryCopied = false;
      _inlineFeedback = outcome.message;
    });
  }

  void _jumpToKeyframe(_ResolvedAudioClip target, _GainKeyframeEntry kf) {
    final targetUs = _timelineUsForKeyframe(target, kf.localTime);
    widget.controller.session.scrubTo(targetUs);
    setState(() {
      _gainDb = kf.valueDb;
      _interpolation = kf.interpolation;
      _isError = false;
      _summaryCopied = false;
      _inlineFeedback =
          '已定位至关键帧（${target.id} @ ${_formatSeconds(kf.localTime)}，${kf.valueDb.toStringAsFixed(1)} dB）';
    });
  }

  void _clearAllGainKeyframes() {
    final document = widget.controller.nleDocument;
    final resolution = _resolveAudioTarget(document);
    if (resolution.ambiguous) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback =
            'AMBIGUOUS_AUDIO_SELECTION：已选中多个音频片段，请单选一条音频片段';
      });
      return;
    }
    if (resolution.isFallbackToFirst || resolution.target == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = 'SELECTION_REQUIRED：请先在时间线显式单选目标音频片段再清空关键帧';
      });
      return;
    }
    final target = resolution.target!;
    if (target.keyframes.isEmpty) {
      setState(() {
        _isError = false;
        _summaryCopied = false;
        _inlineFeedback = '当前音频片段暂无可清空的音量关键帧';
      });
      return;
    }
    final compound = doc.CompoundEditOperation(
      [
        for (final kf in target.keyframes)
          doc.RemoveGainKeyframe(target.id, kf.localTime),
      ],
      label: 'a35-clear-gain-keyframes',
    );
    final outcome = widget.controller.applyDocumentEditOperation(
      compound,
      okMessage: '已清空 ${target.id} 全部 ${target.keyframes.length} 个音量关键帧（支持单步撤销）',
      idPrefix: 'pro-gain-kf-clear',
    );
    setState(() {
      _isError = !outcome.ok;
      _summaryCopied = false;
      _inlineFeedback = outcome.message;
    });
  }

  void _copySummary() {
    final document = widget.controller.nleDocument;
    final selectedIds = widget.controller.session.selected
        .map((c) => c.id)
        .toList(growable: false);
    final summary =
        InspectorAudioGainKeyframeControls.buildDeterministicGainSummary(
      document,
      selectedClipIds: selectedIds,
      playheadUs: widget.controller.session.playheadUs,
      gainDb: _gainDb,
      interpolation: _interpolation,
    );
    Clipboard.setData(ClipboardData(text: summary));
    widget.onSummaryCopied?.call(summary);
    setState(() {
      _summaryCopied = true;
    });
  }

  String _buildSummaryText(
    doc.ProjectDocument document,
    _AudioSelectionResolution resolution,
    doc.Q? localTime,
  ) {
    if (resolution.ambiguous) {
      return '状态：已多选多个音频片段，请单选一条音频片段';
    }
    final target = resolution.target;
    if (target == null) {
      return '状态：当前序列无可用音频片段';
    }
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
        final resolution = _resolveAudioTarget(document);
        final target = resolution.target;
        final localTime = target == null
            ? null
            : _quantizedPlayheadLocalTime(document, target);
        final navState = target == null
            ? const _KeyframeNavState(matchedIndex: -1, total: 0)
            : _resolveKeyframeNavState(
                target,
                playheadUs: widget.controller.session.playheadUs,
              );
        final canClearAll = !resolution.ambiguous &&
            !resolution.isFallbackToFirst &&
            target != null &&
            target.keyframes.isNotEmpty;
        final canPrev = !resolution.ambiguous &&
            target != null &&
            navState.prevKeyframe != null;
        final canNext = !resolution.ambiguous &&
            target != null &&
            navState.nextKeyframe != null;
        final positionBadgeLabel = resolution.ambiguous
            ? '关键帧定位：多选歧义已禁用'
            : target == null || navState.total == 0
                ? '关键帧定位：暂无关键帧'
                : navState.matchedKeyframe != null
                    ? '命中第 ${navState.matchedIndex + 1}/${navState.total} 个关键帧（${navState.matchedKeyframe!.valueDb.toStringAsFixed(1)} dB · ${navState.matchedKeyframe!.interpolation == 'hold' ? '阶梯' : '线性'}）'
                    : '当前播放头未命中关键帧（共 ${navState.total} 个）';
        final badge = _resolveStatusBadge(
          resolution: resolution,
          localTime: localTime,
        );
        final canCopySummary = !resolution.ambiguous && target != null;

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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  const Text(
                    '音频片段音量关键帧（SetGainKeyframe，[-96, 12] dB）',
                    style: TextStyle(
                      color: Color(EditingBayTokens.textPrimary),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: InspectorAudioGainKeyframeControls.statusBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surfaceRaised),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Color(badge.colorValue),
                        ),
                      ),
                      child: Text(
                        badge.label,
                        style: TextStyle(
                          color: Color(badge.colorValue),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (canCopySummary)
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        selected: _summaryCopied,
                        enabled: true,
                        child: OutlinedButton(
                          key:
                              InspectorAudioGainKeyframeControls.copySummaryKey,
                          style: _buttonStyle(active: _summaryCopied),
                          onPressed: _copySummary,
                          child: Text(_summaryCopied ? '已复制摘要' : '复制摘要'),
                        ),
                      ),
                    ),
                ],
              ),
              if (_summaryCopied) ...[
                const SizedBox(height: 4),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    '已复制音频关键帧确定性摘要（零时钟）',
                    key: InspectorAudioGainKeyframeControls.copiedNoticeKey,
                    style: const TextStyle(
                      color: Color(EditingBayTokens.statusOk),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Semantics(
                liveRegion: true,
                child: Text(
                  _buildSummaryText(document, resolution, localTime),
                  key: InspectorAudioGainKeyframeControls.summaryKey,
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 11,
                  ),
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
                      onChanged: (v) => setState(() {
                        _gainDb = v;
                        _summaryCopied = false;
                      }),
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
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        selected: (_gainDb - preset.$1).abs() < 0.05,
                        enabled: true,
                        child: OutlinedButton(
                          key: preset.$3,
                          style: _buttonStyle(
                            active: (_gainDb - preset.$1).abs() < 0.05,
                          ),
                          onPressed: () => setState(() {
                            _gainDb = preset.$1;
                            _summaryCopied = false;
                          }),
                          child: Text(preset.$2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      selected: _interpolation == 'linear',
                      enabled: true,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.interpLinearKey,
                        style: _buttonStyle(active: _interpolation == 'linear'),
                        onPressed: () => setState(() {
                          _interpolation = 'linear';
                          _summaryCopied = false;
                        }),
                        child: const Text('线性'),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      selected: _interpolation == 'hold',
                      enabled: true,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.interpHoldKey,
                        style: _buttonStyle(active: _interpolation == 'hold'),
                        onPressed: () => setState(() {
                          _interpolation = 'hold';
                          _summaryCopied = false;
                        }),
                        child: const Text('定格'),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      child: ElevatedButton(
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
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.removeButtonKey,
                        style: _buttonStyle(active: false),
                        onPressed: _removeGainKeyframe,
                        child: const Text('移除音量关键帧'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Semantics(
                key: InspectorAudioGainKeyframeControls.keyframePositionBadgeKey,
                liveRegion: true,
                child: Text(
                  positionBadgeLabel,
                  style: TextStyle(
                    color: navState.matchedKeyframe != null
                        ? const Color(EditingBayTokens.statusOk)
                        : const Color(EditingBayTokens.textSecondary),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: canPrev,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.prevKeyframeKey,
                        style: _buttonStyle(active: false),
                        onPressed: canPrev
                            ? () => _jumpToKeyframe(
                                  target,
                                  navState.prevKeyframe!,
                                )
                            : null,
                        child: const Text('‹ 上一个关键帧'),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: canNext,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.nextKeyframeKey,
                        style: _buttonStyle(active: false),
                        onPressed: canNext
                            ? () => _jumpToKeyframe(
                                  target,
                                  navState.nextKeyframe!,
                                )
                            : null,
                        child: const Text('下一个关键帧 ›'),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: canClearAll,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls
                            .clearAllKeyframesKey,
                        style: _buttonStyle(active: false),
                        onPressed: canClearAll ? _clearAllGainKeyframes : null,
                        child: const Text('清空全部关键帧'),
                      ),
                    ),
                  ),
                ],
              ),
              if (_inlineFeedback != null) ...[
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _inlineFeedback!,
                    style: TextStyle(
                      color: _isError
                          ? const Color(EditingBayTokens.statusError)
                          : const Color(EditingBayTokens.statusOk),
                      fontSize: 11,
                    ),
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
