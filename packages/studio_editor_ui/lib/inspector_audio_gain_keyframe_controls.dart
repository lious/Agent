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
import 'package:studio_editor_ui/audio_keyframes_2panels_i18n.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_editor_ui/audio_workbench_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class AudioEnvelopeKeyframeEntry {
  const AudioEnvelopeKeyframeEntry({
    required this.localTime,
    required this.valueDb,
    required this.interpolation,
  });

  final doc.Q localTime;
  final double valueDb;
  final String interpolation;
}

final class AudioEnvelopePastePlan {
  const AudioEnvelopePastePlan({
    required this.keyframes,
    this.clampedTimeCount = 0,
    this.clampedGainCount = 0,
    this.deduplicatedCount = 0,
  });

  final List<AudioEnvelopeKeyframeEntry> keyframes;
  final int clampedTimeCount;
  final int clampedGainCount;
  final int deduplicatedCount;
}

/// Process-local in-memory clipboard for copying and pasting I-009 audio volume
/// keyframe envelopes across clips without disk I/O or schema changes.
class AudioGainEnvelopeClipboard {
  AudioGainEnvelopeClipboard._();

  static final AudioGainEnvelopeClipboard shared = AudioGainEnvelopeClipboard._();

  String? _sourceClipId;
  List<AudioEnvelopeKeyframeEntry> _keyframes = const <AudioEnvelopeKeyframeEntry>[];

  String? get sourceClipId => _sourceClipId;
  List<AudioEnvelopeKeyframeEntry> get keyframes => _keyframes;
  bool get hasSnapshot => _keyframes.isNotEmpty;

  void copy({
    required String sourceClipId,
    required List<AudioEnvelopeKeyframeEntry> keyframes,
  }) {
    if (keyframes.isEmpty) return;
    _sourceClipId = sourceClipId;
    _keyframes = List<AudioEnvelopeKeyframeEntry>.unmodifiable(keyframes);
  }

  void clear() {
    _sourceClipId = null;
    _keyframes = const <AudioEnvelopeKeyframeEntry>[];
  }

  void resetForTest() => clear();
}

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
  static const Key copyEnvelopeKey = Key('a38-audio-gain-kf-copy-envelope');
  static const Key pasteEnvelopeKey = Key('a38-audio-gain-kf-paste-envelope');
  static const Key inlineFeedbackKey = Key('a38-audio-gain-kf-inline-feedback');

  static const double minGainDb = -96.0;
  static const double maxGainDb = 12.0;

  /// Pure planner preparing copied I-009 volume keyframes for [targetClipDuration].
  /// Preserves exact decimal gain values within `[-96.0, +12.0] dB` (no 0.1 dB
  /// rounding), clamps out-of-range timestamps to `[0, targetClipDuration]` on the
  /// 48kHz audio sample grid, and deterministically keeps the last entry when
  /// clamped timestamps collide.
  static AudioEnvelopePastePlan planEnvelopePaste(
    List<AudioEnvelopeKeyframeEntry> sourceKeyframes, {
    required doc.Q targetClipDuration,
  }) {
    if (sourceKeyframes.isEmpty) {
      return const AudioEnvelopePastePlan(keyframes: <AudioEnvelopeKeyframeEntry>[]);
    }
    final maxAllowedQ = targetClipDuration < doc.Q.of(0)
        ? doc.Q.of(0)
        : doc.quantizeAudioSample(targetClipDuration, doc.Rounding.floor);
    var clampedTimeCount = 0;
    var clampedGainCount = 0;
    var deduplicatedCount = 0;

    final byTime = <doc.Q, AudioEnvelopeKeyframeEntry>{};
    for (final kf in sourceKeyframes) {
      var quantized = doc.quantizeAudioSample(kf.localTime, doc.Rounding.tiesToEven);
      if (quantized < doc.Q.of(0)) {
        quantized = doc.Q.of(0);
        clampedTimeCount += 1;
      } else if (quantized > maxAllowedQ) {
        quantized = maxAllowedQ;
        clampedTimeCount += 1;
      }
      final clampedDb = kf.valueDb.clamp(minGainDb, maxGainDb).toDouble();
      if ((clampedDb - kf.valueDb).abs() > 1e-9) {
        clampedGainCount += 1;
      }
      if (byTime.containsKey(quantized)) {
        deduplicatedCount += 1;
      }
      byTime[quantized] = AudioEnvelopeKeyframeEntry(
        localTime: quantized,
        valueDb: clampedDb,
        interpolation: kf.interpolation == 'hold' ? 'hold' : 'linear',
      );
    }
    final ordered = byTime.values.toList()
      ..sort((a, b) => a.localTime.compareTo(b.localTime));
    return AudioEnvelopePastePlan(
      keyframes: List<AudioEnvelopeKeyframeEntry>.unmodifiable(ordered),
      clampedTimeCount: clampedTimeCount,
      clampedGainCount: clampedGainCount,
      deduplicatedCount: deduplicatedCount,
    );
  }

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
    this.trackLocked = false,
    this.manualGainLocked = false,
  });

  final String id;
  final doc.Q startQ;
  final doc.Q durationQ;
  final List<_GainKeyframeEntry> keyframes;
  final bool trackLocked;
  final bool manualGainLocked;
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

enum _GainStatusTone { error, warn, ok, info, muted }

final class _GainStatusBadge {
  const _GainStatusBadge({required this.label, required this.tone});

  final String label;
  final _GainStatusTone tone;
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
        final lockedFields = (clip['lockedFields'] as List?) ?? const [];
        final resolved = _ResolvedAudioClip(
          id: clip['id'] as String,
          startQ: cursor,
          durationQ: durQ,
          keyframes: _extractGainKeyframesInRawDoc(rawDoc, clip),
          trackLocked: track['locked'] == true,
          manualGainLocked: lockedFields.contains('gain'),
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
  AudioKeyframes2PanelsI18n? a48,
}) {
  final i18n = a48 ?? AudioKeyframes2PanelsI18n.forLocale(StudioUiLocale.zhHans);
  if (resolution.ambiguous) {
    return _GainStatusBadge(
      label: i18n.badgeAmbiguous,
      tone: _GainStatusTone.error,
    );
  }
  final target = resolution.target;
  if (target == null) {
    return _GainStatusBadge(
      label: i18n.badgeNoClip,
      tone: _GainStatusTone.muted,
    );
  }
  if (localTime == null) {
    return _GainStatusBadge(
      label: i18n.badgeOutOfRange,
      tone: _GainStatusTone.warn,
    );
  }
  if (target.keyframeCount > 0) {
    return _GainStatusBadge(
      label: i18n.badgeReadyWithCount(target.keyframeCount),
      tone: _GainStatusTone.ok,
    );
  }
  return _GainStatusBadge(
    label: i18n.badgeReadyEmpty,
    tone: _GainStatusTone.info,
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

  List<(double, String, Key)> _localizedGainPresets(
    AudioKeyframes2PanelsI18n a48,
  ) =>
      <(double, String, Key)>[
        (0.0, a48.preset0Label, InspectorAudioGainKeyframeControls.preset0Key),
        (-6.0, '-6 dB', InspectorAudioGainKeyframeControls.presetNeg6Key),
        (-12.0, '-12 dB', InspectorAudioGainKeyframeControls.presetNeg12Key),
        (
          -96.0,
          a48.presetNeg96Label,
          InspectorAudioGainKeyframeControls.presetNeg96Key,
        ),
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

  ButtonStyle _buttonStyle(
    EditingBayPalette palette, {
    required bool active,
  }) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      backgroundColor: Color(
        active ? palette.accent : palette.surfaceRaised,
      ),
      foregroundColor: Color(
        active ? palette.onAccent : palette.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          active ? palette.accent : palette.hairline,
        ),
      ),
    );
  }

  Color _badgeColorFor(EditingBayPalette palette, _GainStatusTone tone) {
    switch (tone) {
      case _GainStatusTone.error:
        return Color(palette.statusError);
      case _GainStatusTone.warn:
        return Color(palette.statusWarn);
      case _GainStatusTone.ok:
        return Color(palette.statusOk);
      case _GainStatusTone.info:
        return Color(palette.statusInfo);
      case _GainStatusTone.muted:
        return Color(palette.textSecondary);
    }
  }

  void _addGainKeyframe() {
    final document = widget.controller.nleDocument;
    final resolution = _resolveAudioTarget(document);
    if (resolution.ambiguous) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback =
            AudioKeyframes2PanelsI18n.of(context).errAmbiguousSingle;
      });
      return;
    }
    final target = resolution.target;
    if (target == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).errClipNotFound;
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
            AudioKeyframes2PanelsI18n.of(context).errPlayheadOutOfClip;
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
          AudioKeyframes2PanelsI18n.of(context).inspectorWroteKf(target.id, _formatSeconds(localTime), _gainDb.toStringAsFixed(1)),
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
            AudioKeyframes2PanelsI18n.of(context).errAmbiguousSingle;
      });
      return;
    }
    final target = resolution.target;
    if (target == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).errClipNotFound;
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
            AudioKeyframes2PanelsI18n.of(context).errPlayheadOutOfClip;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.RemoveGainKeyframe(target.id, localTime),
      okMessage:
          AudioKeyframes2PanelsI18n.of(context).inspectorRemovedKf(target.id, _formatSeconds(localTime)),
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
          AudioKeyframes2PanelsI18n.of(context).inspectorLocatedKf(target.id, _formatSeconds(kf.localTime), kf.valueDb.toStringAsFixed(1));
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
            AudioKeyframes2PanelsI18n.of(context).errAmbiguousSingle;
      });
      return;
    }
    if (resolution.isFallbackToFirst || resolution.target == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).errSelectionRequiredClear;
      });
      return;
    }
    final target = resolution.target!;
    if (target.keyframes.isEmpty) {
      setState(() {
        _isError = false;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).inspectorNoKfClear;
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
      okMessage: AudioKeyframes2PanelsI18n.of(context).inspectorClearedAll(target.id, target.keyframes.length),
      idPrefix: 'pro-gain-kf-clear',
    );
    setState(() {
      _isError = !outcome.ok;
      _summaryCopied = false;
      _inlineFeedback = outcome.message;
    });
  }

  void _copyEnvelope() {
    final document = widget.controller.nleDocument;
    final resolution = _resolveAudioTarget(document);
    if (resolution.ambiguous) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback =
            AudioKeyframes2PanelsI18n.of(context).errAmbiguousSingle;
      });
      return;
    }
    final target = resolution.target;
    if (target == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).errClipNotFound;
      });
      return;
    }
    if (target.keyframes.isEmpty) {
      setState(() {
        _isError = false;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).inspectorNoKfCopy;
      });
      return;
    }
    AudioGainEnvelopeClipboard.shared.copy(
      sourceClipId: target.id,
      keyframes: <AudioEnvelopeKeyframeEntry>[
        for (final kf in target.keyframes)
          AudioEnvelopeKeyframeEntry(
            localTime: kf.localTime,
            valueDb: kf.valueDb,
            interpolation: kf.interpolation,
          ),
      ],
    );
    setState(() {
      _isError = false;
      _summaryCopied = false;
      _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).inspectorCopiedEnvelope(target.id, target.keyframes.length);
    });
  }

  void _pasteEnvelope() {
    final document = widget.controller.nleDocument;
    final resolution = _resolveAudioTarget(document);
    if (resolution.ambiguous) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback =
            AudioKeyframes2PanelsI18n.of(context).errAmbiguousSingle;
      });
      return;
    }
    if (resolution.isFallbackToFirst || resolution.target == null) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).inspectorSelectPasteTarget;
      });
      return;
    }
    final target = resolution.target!;
    if (target.trackLocked || target.manualGainLocked) {
      setState(() {
        _isError = true;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).inspectorFieldLockedPaste;
      });
      return;
    }
    final clipboard = AudioGainEnvelopeClipboard.shared;
    if (!clipboard.hasSnapshot) {
      setState(() {
        _isError = false;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).inspectorClipboardEmpty;
      });
      return;
    }
    final plan = InspectorAudioGainKeyframeControls.planEnvelopePaste(
      clipboard.keyframes,
      targetClipDuration: target.durationQ,
    );
    if (plan.keyframes.isEmpty) {
      setState(() {
        _isError = false;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).inspectorClipboardNoPasteable;
      });
      return;
    }
    final identical = target.keyframes.length == plan.keyframes.length &&
        List<int>.generate(target.keyframes.length, (i) => i).every((i) {
          final cur = target.keyframes[i];
          final next = plan.keyframes[i];
          return cur.localTime == next.localTime &&
              (cur.valueDb - next.valueDb).abs() <= 1e-9 &&
              cur.interpolation == next.interpolation;
        });
    if (identical) {
      setState(() {
        _isError = false;
        _summaryCopied = false;
        _inlineFeedback = AudioKeyframes2PanelsI18n.of(context).inspectorEnvelopeIdentical;
      });
      return;
    }
    final ops = <doc.EditOperation>[
      for (final existing in target.keyframes)
        doc.RemoveGainKeyframe(target.id, existing.localTime),
      for (final kf in plan.keyframes)
        doc.SetGainKeyframe(
          target.id,
          kf.localTime,
          kf.valueDb,
          interpolation: kf.interpolation,
        ),
    ];
    final notices = <String>[];
    if (plan.clampedTimeCount > 0) {
      notices.add(AudioKeyframes2PanelsI18n.of(context).pasteClampedTime(plan.clampedTimeCount));
    }
    if (plan.deduplicatedCount > 0) {
      notices.add(AudioKeyframes2PanelsI18n.of(context).pasteDedup(plan.deduplicatedCount));
    }
    if (plan.clampedGainCount > 0) {
      notices.add(AudioKeyframes2PanelsI18n.of(context).pasteClampedGain(plan.clampedGainCount));
    }
    final noticeSuffix = AudioKeyframes2PanelsI18n.of(context).pasteNoticeWrapper(notices);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops, label: 'a38-paste-gain-envelope'),
      okMessage:
          AudioKeyframes2PanelsI18n.of(context).inspectorPastedOk(plan.keyframes.length, target.id, noticeSuffix),
      idPrefix: 'pro-gain-kf-paste',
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
    final a48 = AudioKeyframes2PanelsI18n.of(context);
    if (resolution.ambiguous) {
      return a48.summaryAmbiguous;
    }
    final target = resolution.target;
    if (target == null) {
      return a48.summaryNoClip;
    }
    final timeLabel = localTime == null
        ? a48.summaryOutOfClip
        : a48.summaryLocalTime(_formatSeconds(localTime));
    return a48.summaryTargetLine(target.id, timeLabel, target.keyframeCount);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller.session,
      builder: (context, _) {
        final palette = EditingBayPalette.of(context);
        final i18n = AudioWorkbenchStrings.of(context);
        final a48 = AudioKeyframes2PanelsI18n.of(context);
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
            ? a48.navDisabledAmbiguous
            : target == null || navState.total == 0
                ? a48.navEmpty
                : navState.matchedKeyframe != null
                    ? a48.navMatched(
                        navState.matchedIndex + 1,
                        navState.total,
                        navState.matchedKeyframe!.valueDb.toStringAsFixed(1),
                        navState.matchedKeyframe!.interpolation == 'hold',
                      )
                    : a48.navUnmatched(navState.total);
        final badge = _resolveStatusBadge(
          resolution: resolution,
          localTime: localTime,
          a48: a48,
        );
        final canCopySummary = !resolution.ambiguous && target != null;

        return Container(
          key: InspectorAudioGainKeyframeControls.panelKey,
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Color(palette.canvas),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Color(palette.hairline)),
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
                  Text(
                    a48.inspectorTitle,
                    style: TextStyle(
                      color: Color(palette.textPrimary),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Directionality(
                    key: const Key('a48_gain_keyframe_technical_ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      'SetGainKeyframe · [-96, 12] dB',
                      style: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 11,
                      ),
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
                        color: Color(palette.surfaceRaised),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _badgeColorFor(palette, badge.tone),
                        ),
                      ),
                      child: Text(
                        i18n.localizeStatusBadge(badge.label),
                        style: TextStyle(
                          color: _badgeColorFor(palette, badge.tone),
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
                          style: _buttonStyle(palette, active: _summaryCopied),
                          onPressed: _copySummary,
                          child: Text(_summaryCopied ? i18n.copiedSummary : i18n.copySummary),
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
                    a48.copiedDeterministicSummary,
                    key: InspectorAudioGainKeyframeControls.copiedNoticeKey,
                    style: TextStyle(
                      color: Color(palette.statusOk),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Semantics(
                liveRegion: true,
                child: Directionality(
                  key: const Key('a41-inspector-technical-ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    _buildSummaryText(document, resolution, localTime),
                  key: InspectorAudioGainKeyframeControls.summaryKey,
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 11,
                  ),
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
                    style: TextStyle(
                      color: Color(palette.textSecondary),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _localizedGainPresets(a48))
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        selected: (_gainDb - preset.$1).abs() < 0.05,
                        enabled: true,
                        child: OutlinedButton(
                          key: preset.$3,
                          style: _buttonStyle(
                            palette,
                            active: (_gainDb - preset.$1).abs() < 0.05,
                          ),
                          onPressed: () => setState(() {
                            _gainDb = preset.$1;
                            _summaryCopied = false;
                          }),
                          child: Text(i18n.localizePresetLabel(preset.$2)),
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
                        style: _buttonStyle(palette, active: _interpolation == 'linear'),
                        onPressed: () => setState(() {
                          _interpolation = 'linear';
                          _summaryCopied = false;
                        }),
                        child: Text(i18n.interpLinearShort),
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
                        style: _buttonStyle(palette, active: _interpolation == 'hold'),
                        onPressed: () => setState(() {
                          _interpolation = 'hold';
                          _summaryCopied = false;
                        }),
                        child: Text(i18n.interpHoldShort),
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
                        child: Text(i18n.writeGainKeyframe),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.removeButtonKey,
                        style: _buttonStyle(palette, active: false),
                        onPressed: _removeGainKeyframe,
                        child: Text(i18n.removeGainKeyframe),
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
                        ? Color(palette.statusOk)
                        : Color(palette.textSecondary),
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
                        style: _buttonStyle(palette, active: false),
                        onPressed: canPrev
                            ? () => _jumpToKeyframe(
                                  target,
                                  navState.prevKeyframe!,
                                )
                            : null,
                        child: Text(i18n.prevKeyframe),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: canNext,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.nextKeyframeKey,
                        style: _buttonStyle(palette, active: false),
                        onPressed: canNext
                            ? () => _jumpToKeyframe(
                                  target,
                                  navState.nextKeyframe!,
                                )
                            : null,
                        child: Text(i18n.nextKeyframe),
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
                        style: _buttonStyle(palette, active: false),
                        onPressed: canClearAll ? _clearAllGainKeyframes : null,
                        child: Text(i18n.clearAllKeyframes),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.copyEnvelopeKey,
                        style: _buttonStyle(
                          palette,
                          active: AudioGainEnvelopeClipboard.shared.hasSnapshot &&
                              AudioGainEnvelopeClipboard.shared.sourceClipId ==
                                  target?.id,
                        ),
                        onPressed: _copyEnvelope,
                        child: Text(i18n.copyEnvelope),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      child: OutlinedButton(
                        key: InspectorAudioGainKeyframeControls.pasteEnvelopeKey,
                        style: _buttonStyle(palette, active: false),
                        onPressed: _pasteEnvelope,
                        child: Text(i18n.pasteEnvelope),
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
                    key: InspectorAudioGainKeyframeControls.inlineFeedbackKey,
                    style: TextStyle(
                      color: _isError
                          ? Color(palette.statusError)
                          : Color(palette.statusOk),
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
