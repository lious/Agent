/// Slice A6 + A15: Jianying-aligned inline audio fade envelope, master bus
/// mixer, selected audio clip priority (with multi-select fail-closed), and
/// read-only loudness diagnostics strip with deterministic summary copy.
///
/// Pure Web-safe widget built strictly with EditingBayTokens and official
/// document operations:
/// - `doc.CompoundEditOperation` wrapping `doc.SetGainKeyframe` /
///   `doc.RemoveGainKeyframe` so every fade-in / fade-out / clear action is a
///   single atomic 1-step Undo/Redo transaction.
/// - `doc.SetMasterAudio` for master bus gain, pan, mute, and solo.
/// - Read-only `EditorLoudnessMeterController` observation with 5 permanent
///   honesty locks (`defaultExportUsesLimiter == false`,
///   `v024OfficialGateFlipped == false`, `i060Claimed == false`,
///   `i023Closed == false`, `physicalPresentationVerified == false`).
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/audio_envelope_v024_i18n.dart';
import 'package:studio_editor_ui/audio_final_3panels_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

class PlannedFadeKeyframe {
  const PlannedFadeKeyframe({
    required this.localTime,
    required this.valueDb,
  });

  final doc.Q localTime;
  final double valueDb;
}

class SymmetricFadePlan {
  const SymmetricFadePlan({
    required this.points,
    required this.clampedForOverlap,
    required this.effectiveFadeIn,
    required this.effectiveFadeOut,
  });

  final List<PlannedFadeKeyframe> points;
  final bool clampedForOverlap;
  final doc.Q effectiveFadeIn;
  final doc.Q effectiveFadeOut;
}

class AudioEnvelopeLoudnessStrip extends StatefulWidget {
  const AudioEnvelopeLoudnessStrip({
    super.key,
    required this.controller,
    this.loudnessController,
    this.onSummaryCopied,
  });

  final ProfessionalWorkbenchController controller;
  final EditorLoudnessMeterController? loudnessController;
  final ValueChanged<String>? onSummaryCopied;

  static const Key statusBadgeKey = Key('a26-envelope-status-badge');

  static const fadeIn500msKey = Key('a6-fade-in-500ms');
  static const fadeIn1000msKey = Key('a6-fade-in-1000ms');
  static const fadeIn2000msKey = Key('a6-fade-in-2000ms');
  static const fadeOut500msKey = Key('a6-fade-out-500ms');
  static const fadeOut1000msKey = Key('a6-fade-out-1000ms');
  static const fadeOut2000msKey = Key('a6-fade-out-2000ms');
  static const clearEnvelopeKey = Key('a6-clear-envelope');

  static const int customFadeMinMs = 100;
  static const int customFadeMaxMs = 10000;
  static const int customFadeStepMs = 100;
  static const int defaultCustomFadeMs = 500;

  static const customFadeMinusKey = Key('a36-custom-fade-minus');
  static const customFadeValueKey = Key('a36-custom-fade-value');
  static const customFadePlusKey = Key('a36-custom-fade-plus');
  static const applyCustomFadeInKey = Key('a36-apply-custom-fade-in');
  static const applyCustomFadeOutKey = Key('a36-apply-custom-fade-out');
  static const applySymmetricFadeKey = Key('a36-apply-symmetric-fade');

  static const masterGainMinusKey = Key('a6-master-gain-minus');
  static const masterGainResetKey = Key('a6-master-gain-reset');
  static const masterGainPlusKey = Key('a6-master-gain-plus');
  static const masterPanLeftKey = Key('a6-master-pan-left');
  static const masterPanCenterKey = Key('a6-master-pan-center');
  static const masterPanRightKey = Key('a6-master-pan-right');
  static const masterMuteKey = Key('a6-master-mute');
  static const masterSoloKey = Key('a6-master-solo');

  static const targetBadgeKey = Key('a15-envelope-target-badge');
  static const copySummaryKey = Key('a15-copy-audio-summary');
  static const copiedBadgeKey = Key('a15-copied-audio-summary-badge');

  static Key trackChipKey(String trackId) => Key('a6-track-chip-$trackId');

  static const List<String> permanentHonestyLocks = <String>[
    'defaultExportUsesLimiter == false',
    'v024OfficialGateFlipped == false',
    'i060Claimed == false',
    'i023Closed == false',
    'physicalPresentationVerified == false',
  ];

  /// Pure deterministic audio diagnostics summary (zero timestamps, zero I/O).
  static String buildDeterministicDiagnosticsSummary({
    required String trackId,
    required String trackName,
    required String trackKind,
    required bool syncLock,
    required String? targetClipId,
    required String? targetClipName,
    required bool ambiguousSelection,
    required int selectedAudioClipCount,
    required int keyframeCount,
    required double masterGainDb,
    required double masterPan,
    required bool masterMuted,
    required bool masterSolo,
    double? integratedLufs,
    double? truePeakDbTp,
    double? maxGainReductionDb,
  }) {
    final targetLine = ambiguousSelection
        ? 'AMBIGUOUS_AUDIO_SELECTION (selectedAudioClipCount=$selectedAudioClipCount)'
        : '${targetClipName ?? 'none'} (id=${targetClipId ?? 'none'})';
    final loudnessLine = integratedLufs == null && truePeakDbTp == null
        ? 'unmeasured'
        : 'integratedLufs=${integratedLufs?.toStringAsFixed(1) ?? '--'}; '
            'truePeakDbTp=${truePeakDbTp?.toStringAsFixed(1) ?? '--'}; '
            'maxGainReductionDb=${(maxGainReductionDb ?? 0.0).toStringAsFixed(1)}';
    final buffer = StringBuffer()
      ..writeln('Studio Audio Envelope & Loudness Diagnostics (Slice A15)')
      ..writeln(
        'track: $trackName (id=$trackId, kind=$trackKind, syncLock=$syncLock)',
      )
      ..writeln(
        'targetClip: $targetLine; gainKeyframes=$keyframeCount',
      )
      ..writeln(
        'masterBus: gainDb=${masterGainDb.toStringAsFixed(1)}, '
        'pan=${masterPan.toStringAsFixed(1)}, '
        'muted=$masterMuted, solo=$masterSolo',
      )
      ..writeln('loudness: $loudnessLine')
      ..writeln('honestyLocks: ${permanentHonestyLocks.join('; ')}')
      ..write('syncLockUntouched=true; sixPlatformVerified=false');
    return buffer.toString();
  }

  /// Pure rational planner for symmetric / dual-end audio fade keyframes.
  ///
  /// When `fadeIn + fadeOut > clipDuration`, both durations are scaled
  /// proportionally so their sum equals `clipDuration` without crossing, and
  /// coincident 0.0 dB peak timestamps after 48kHz quantization are merged into
  /// a single peak keyframe.
  static SymmetricFadePlan planSymmetricFadeKeyframes({
    required doc.Q clipDuration,
    required doc.Q fadeIn,
    required doc.Q fadeOut,
  }) {
    final zero = doc.Q(BigInt.zero, BigInt.one);
    if (clipDuration <= zero) {
      return SymmetricFadePlan(
        points: const <PlannedFadeKeyframe>[],
        clampedForOverlap: false,
        effectiveFadeIn: zero,
        effectiveFadeOut: zero,
      );
    }
    final reqIn = fadeIn > zero ? fadeIn : zero;
    final reqOut = fadeOut > zero ? fadeOut : zero;
    final total = reqIn + reqOut;
    if (total <= zero) {
      return SymmetricFadePlan(
        points: const <PlannedFadeKeyframe>[],
        clampedForOverlap: false,
        effectiveFadeIn: zero,
        effectiveFadeOut: zero,
      );
    }

    final bool clampedForOverlap = total > clipDuration;
    final doc.Q effectiveIn;
    final doc.Q effectiveOut;
    if (clampedForOverlap) {
      effectiveIn = (clipDuration * reqIn) / total;
      effectiveOut = clipDuration - effectiveIn;
    } else {
      effectiveIn = reqIn;
      effectiveOut = reqOut;
    }

    final t0 = doc.quantizeAudioSample(zero);
    final tEnd = doc.quantizeAudioSample(clipDuration);
    if (tEnd <= t0) {
      return SymmetricFadePlan(
        points: const <PlannedFadeKeyframe>[],
        clampedForOverlap: clampedForOverlap,
        effectiveFadeIn: effectiveIn,
        effectiveFadeOut: effectiveOut,
      );
    }

    final tInRaw = doc.quantizeAudioSample(effectiveIn);
    final tIn = tInRaw < t0 ? t0 : (tInRaw > tEnd ? tEnd : tInRaw);
    final outStart = clipDuration - effectiveOut;
    final tOutRaw = doc.quantizeAudioSample(outStart > zero ? outStart : zero);
    final tOut = tOutRaw < tIn ? tIn : (tOutRaw > tEnd ? tEnd : tOutRaw);

    final points = <PlannedFadeKeyframe>[];
    void addPoint(doc.Q time, double valueDb) {
      if (points.isNotEmpty && points.last.localTime == time) {
        return;
      }
      points.add(PlannedFadeKeyframe(localTime: time, valueDb: valueDb));
    }

    if (effectiveIn > zero) {
      addPoint(t0, -60.0);
      if (tIn > t0 && tIn < tEnd) {
        addPoint(tIn, 0.0);
      } else if (tIn == tEnd && effectiveOut == zero) {
        addPoint(tEnd, 0.0);
      }
    } else {
      addPoint(t0, 0.0);
    }

    if (effectiveOut > zero) {
      if (tOut > t0 && tOut < tEnd) {
        addPoint(tOut, 0.0);
      }
      addPoint(tEnd, -60.0);
    } else if (points.last.localTime < tEnd) {
      addPoint(tEnd, 0.0);
    }

    return SymmetricFadePlan(
      points: List<PlannedFadeKeyframe>.unmodifiable(points),
      clampedForOverlap: clampedForOverlap,
      effectiveFadeIn: effectiveIn,
      effectiveFadeOut: effectiveOut,
    );
  }

  @override
  State<AudioEnvelopeLoudnessStrip> createState() =>
      _AudioEnvelopeLoudnessStripState();
}

class _ResolvedAudioTarget {
  const _ResolvedAudioTarget({
    required this.effectiveTrack,
    required this.clip,
    required this.ambiguousSelection,
    required this.selectedAudioClipCount,
  });

  final Map<String, dynamic> effectiveTrack;
  final Map<String, dynamic>? clip;
  final bool ambiguousSelection;
  final int selectedAudioClipCount;
}

class _AudioEnvelopeLoudnessStripState
    extends State<AudioEnvelopeLoudnessStrip> {
  String? _selectedTrackId;
  String? _feedbackText;
  String Function(AudioFinal3PanelsI18n)? _feedbackResolver;
  bool _feedbackIsError = false;
  bool _copiedSummary = false;
  EditingBayPalette _palette = EditingBayPalette.resolve(skinMode: EditingBaySkinMode.darkPro, accentPreset: EditingBayAccentPreset.iceBlue);
  AudioEnvelopeV024Strings _strings = AudioEnvelopeV024Strings.forLocale(StudioUiLocale.zhHans);
  int _customFadeMs = AudioEnvelopeLoudnessStrip.defaultCustomFadeMs;

  @override
  void initState() {
    super.initState();
    widget.controller.session.addListener(_onExternalChange);
    widget.loudnessController?.addListener(_onExternalChange);
  }

  @override
  void didUpdateWidget(covariant AudioEnvelopeLoudnessStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onExternalChange);
      widget.controller.session.addListener(_onExternalChange);
      _selectedTrackId = null;
      _feedbackText = null;
      _feedbackIsError = false;
      _copiedSummary = false;
      _customFadeMs = AudioEnvelopeLoudnessStrip.defaultCustomFadeMs;
    }
    if (oldWidget.loudnessController != widget.loudnessController) {
      oldWidget.loudnessController?.removeListener(_onExternalChange);
      widget.loudnessController?.addListener(_onExternalChange);
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onExternalChange);
    widget.loudnessController?.removeListener(_onExternalChange);
    super.dispose();
  }

  void _onExternalChange() {
    if (_copiedSummary && mounted) {
      setState(() {
        _copiedSummary = false;
      });
    }
  }

  void _setFeedback(
    String message, {
    bool isError = false,
    String Function(AudioFinal3PanelsI18n)? resolver,
  }) {
    setState(() {
      _feedbackText = message;
      _feedbackResolver = resolver;
      _feedbackIsError = isError;
      _copiedSummary = false;
    });
  }

  void _setLocalizedFeedback(
    String Function(AudioFinal3PanelsI18n) resolver, {
    bool isError = false,
  }) {
    _setFeedback(
      resolver(AudioFinal3PanelsI18n.of(context)),
      isError: isError,
      resolver: resolver,
    );
  }

  List<Map<String, dynamic>> _tracks(doc.ProjectDocument document) {
    final sequences = document.toJson()['sequences'] as List;
    if (sequences.isEmpty) return const [];
    final tracks = (sequences.first as Map)['tracks'] as List;
    return tracks.map((t) => Map<String, dynamic>.from(t as Map)).toList();
  }

  Map<String, dynamic>? _resolveSelectedTrack(
    List<Map<String, dynamic>> tracks,
  ) {
    if (tracks.isEmpty) return null;
    if (_selectedTrackId != null) {
      for (final t in tracks) {
        if (t['id'] == _selectedTrackId) return t;
      }
    }
    for (final t in tracks) {
      if (t['kind'] == 'audio') return t;
    }
    return tracks.first;
  }

  Map<String, dynamic>? _firstClipOfTrack(Map<String, dynamic> track) {
    final items = (track['items'] as List?) ?? const [];
    for (final item in items) {
      if (item is Map && item['id'] is String) {
        return Map<String, dynamic>.from(item);
      }
    }
    return null;
  }

  _ResolvedAudioTarget _resolveAudioTarget(
    List<Map<String, dynamic>> tracks,
    Map<String, dynamic> selectedTrack,
  ) {
    final kind = selectedTrack['kind'] as String? ?? '';
    if (kind != 'audio') {
      return _ResolvedAudioTarget(
        effectiveTrack: selectedTrack,
        clip: _firstClipOfTrack(selectedTrack),
        ambiguousSelection: false,
        selectedAudioClipCount: 0,
      );
    }

    final audioClipById =
        <String, ({Map<String, dynamic> track, Map<String, dynamic> clip})>{};
    for (final track in tracks) {
      if (track['kind'] != 'audio') continue;
      final items = (track['items'] as List?) ?? const [];
      for (final item in items) {
        if (item is Map && item['id'] is String) {
          final clipMap = Map<String, dynamic>.from(item);
          audioClipById[clipMap['id'] as String] = (
            track: track,
            clip: clipMap,
          );
        }
      }
    }

    final matched =
        <({Map<String, dynamic> track, Map<String, dynamic> clip})>[];
    final seenIds = <String>{};
    for (final selectedClip in widget.controller.session.selected) {
      final entry = audioClipById[selectedClip.id];
      if (entry != null && seenIds.add(selectedClip.id)) {
        matched.add(entry);
      }
    }

    if (matched.length > 1) {
      return _ResolvedAudioTarget(
        effectiveTrack: selectedTrack,
        clip: null,
        ambiguousSelection: true,
        selectedAudioClipCount: matched.length,
      );
    }
    if (matched.length == 1) {
      return _ResolvedAudioTarget(
        effectiveTrack: matched.first.track,
        clip: matched.first.clip,
        ambiguousSelection: false,
        selectedAudioClipCount: 1,
      );
    }
    return _ResolvedAudioTarget(
      effectiveTrack: selectedTrack,
      clip: _firstClipOfTrack(selectedTrack),
      ambiguousSelection: false,
      selectedAudioClipCount: 0,
    );
  }

  doc.Q _qInt(int n, [int d = 1]) => doc.Q(BigInt.from(n), BigInt.from(d));

  doc.Q _parseQ(Map<String, dynamic>? raw, {doc.Q? fallback}) {
    final fb = fallback ?? _qInt(0);
    if (raw == null) return fb;
    final nRaw = raw['n'];
    final dRaw = raw['d'];
    final n = nRaw is BigInt
        ? nRaw
        : BigInt.tryParse(nRaw?.toString() ?? '') ?? BigInt.zero;
    final d = dRaw is BigInt
        ? dRaw
        : BigInt.tryParse(dRaw?.toString() ?? '') ?? BigInt.one;
    if (d == BigInt.zero) return fb;
    return doc.Q(n, d);
  }

  List<Map<String, dynamic>> _gainKeyframes(
    doc.ProjectDocument document,
    String clipId,
  ) {
    final effects = (document.toJson()['effects'] as List).cast<Map>();
    for (final e in effects) {
      final owner = e['owner'] as Map?;
      if (e['type'] == 'gain' &&
          owner != null &&
          owner['kind'] == 'clip' &&
          owner['id'] == clipId) {
        final kfs = (e['keyframes'] as List?) ?? const [];
        return kfs.map((k) => Map<String, dynamic>.from(k as Map)).toList();
      }
    }
    return const [];
  }

  Map<String, dynamic>? _masterBus(doc.ProjectDocument document) {
    final json = document.toJson();
    final sequences = json['sequences'] as List;
    if (sequences.isEmpty) return null;
    final masterId = (sequences.first as Map)['masterBusId'] as String?;
    if (masterId == null) return null;
    final buses = (json['audioBuses'] as List).cast<Map>();
    for (final b in buses) {
      if (b['id'] == masterId) {
        return Map<String, dynamic>.from(b);
      }
    }
    return null;
  }

  bool _applyAtomicOperation(
    doc.EditOperation operation, {
    required String Function(AudioFinal3PanelsI18n) okMessageBuilder,
    required String idPrefix,
  }) {
    final currentI18n = AudioFinal3PanelsI18n.of(context);
    final outcome = widget.controller.applyDocumentEditOperation(
      operation,
      okMessage: okMessageBuilder(currentI18n),
      idPrefix: idPrefix,
    );
    final isNoChange = outcome.ok && AudioFinal3PanelsI18n.isBackendNoChange(outcome.message);
    _setFeedback(
      outcome.message,
      isError: !outcome.ok,
      resolver: outcome.ok
          ? (a49) => isNoChange
              ? '${okMessageBuilder(a49)}${a49.noChangeSuffix}'
              : okMessageBuilder(a49)
          : null,
    );
    return outcome.ok;
  }

  bool _hasFadeNetChange(
    List<Map<String, dynamic>> existing,
    List<({doc.Q time, double valueDb, String interpolation})> targets,
  ) {
    final existingMap = <String, ({double valueDb, String interpolation})>{};
    for (final kf in existing) {
      final t = _parseQ(
        ((kf['localTime'] ?? kf['time']) as Map?)?.cast<String, dynamic>(),
      );
      final rawVal = kf['value'] ?? kf['valueDb'] ?? 0.0;
      final val = rawVal is num ? rawVal.toDouble() : 0.0;
      final interp = kf['interpolation'] as String? ?? 'linear';
      existingMap['${t.n}/${t.d}'] = (valueDb: val, interpolation: interp);
    }
    for (final target in targets) {
      final key = '${target.time.n}/${target.time.d}';
      final cur = existingMap[key];
      if (cur == null ||
          (cur.valueDb - target.valueDb).abs() > 1e-6 ||
          cur.interpolation != target.interpolation) {
        return true;
      }
    }
    return false;
  }

  void _applyFadePreset({
    required doc.ProjectDocument document,
    required List<Map<String, dynamic>> tracks,
    required Map<String, dynamic> track,
    required bool isFadeIn,
    required int durationMs,
  }) {
    final kind = track['kind'] as String? ?? '';
    if (kind != 'audio') {
_setLocalizedFeedback((a49) => a49.fadeUnsupportedTrack(kind), isError: true);
      return;
    }
    final resolved = _resolveAudioTarget(tracks, track);
    if (resolved.ambiguousSelection) {
_setLocalizedFeedback((a49) => a49.fadeAmbiguous(resolved.selectedAudioClipCount), isError: true);
      return;
    }
    if (resolved.effectiveTrack['locked'] == true) {
_setLocalizedFeedback((a49) => a49.fadeTrackLocked, isError: true);
      return;
    }
    final clip = resolved.clip;
    if (clip == null) {
      _setLocalizedFeedback((a49) => a49.fadeNoClip, isError: true);
      return;
    }
    if (_isManualGainLocked(clip)) {
_setLocalizedFeedback((a49) => a49.fadeClipGainLocked, isError: true);
      return;
    }
    final clipId = clip['id'] as String;
    final range = (clip['timelineRange'] as Map?)?.cast<String, dynamic>();
    final localStart = _qInt(0);
    final duration = _parseQ(
      (range?['duration'] as Map?)?.cast<String, dynamic>(),
      fallback: _qInt(3),
    );
    final requested = _qInt(durationMs, 1000);
    final clamped = requested < duration ? requested : duration;

    final doc.Q t0;
    final doc.Q t1;
    final double v0;
    final double v1;
    if (isFadeIn) {
      t0 = doc.quantizeAudioSample(localStart);
      t1 = doc.quantizeAudioSample(clamped);
      v0 = -60.0;
      v1 = 0.0;
    } else {
      final fadeStart = duration - clamped;
      t0 = doc.quantizeAudioSample(
        fadeStart > localStart ? fadeStart : localStart,
      );
      t1 = doc.quantizeAudioSample(duration);
      v0 = 0.0;
      v1 = -60.0;
    }

    final ops = <doc.EditOperation>[
      doc.SetGainKeyframe(clipId, t0, v0, interpolation: 'linear'),
      if (t1 != t0)
        doc.SetGainKeyframe(clipId, t1, v1, interpolation: 'linear'),
    ];
    final a49 = AudioFinal3PanelsI18n.of(context);
    final label = a49.fadeLabel(
      isFadeIn: isFadeIn,
      secText: (durationMs / 1000).toStringAsFixed(1),
    );
    if (!_hasFadeNetChange(
      _gainKeyframes(document, clipId),
      <({doc.Q time, double valueDb, String interpolation})>[
        (time: t0, valueDb: v0, interpolation: 'linear'),
        if (t1 != t0) (time: t1, valueDb: v1, interpolation: 'linear'),
      ],
    )) {
      _setLocalizedFeedback((i18n) => i18n.fadeAlreadyApplied(i18n.fadeLabel(isFadeIn: isFadeIn, secText: (durationMs / 1000).toStringAsFixed(1))), isError: false);
      return;
    }
    _applyAtomicOperation(
      doc.CompoundEditOperation(ops, label: label),
      okMessageBuilder: (i18n) => i18n.fadeAppliedOk(i18n.fadeLabel(isFadeIn: isFadeIn, secText: (durationMs / 1000).toStringAsFixed(1))),
      idPrefix: isFadeIn ? 'a6-fade-in' : 'a6-fade-out',
    );
  }

  bool _isManualGainLocked(Map<String, dynamic> clip) {
    final lockedFields = clip['lockedFields'];
    if (lockedFields is List) {
      return lockedFields.contains('gain');
    }
    return false;
  }

  void _stepCustomFade(int deltaMs) {
    final next = (_customFadeMs + deltaMs).clamp(
      AudioEnvelopeLoudnessStrip.customFadeMinMs,
      AudioEnvelopeLoudnessStrip.customFadeMaxMs,
    );
    if (next == _customFadeMs) {
_setLocalizedFeedback((a49) => a49.fadeDurationBound(isMin: next == AudioEnvelopeLoudnessStrip.customFadeMinMs), isError: false);
      return;
    }
    setState(() {
      _customFadeMs = next;
      _copiedSummary = false;
    });
  }

  void _applySymmetricFade({
    required doc.ProjectDocument document,
    required List<Map<String, dynamic>> tracks,
    required Map<String, dynamic> track,
  }) {
    final kind = track['kind'] as String? ?? '';
    if (kind != 'audio') {
_setLocalizedFeedback((a49) => a49.symFadeUnsupportedTrack(kind), isError: true);
      return;
    }
    final resolved = _resolveAudioTarget(tracks, track);
    if (resolved.ambiguousSelection) {
_setLocalizedFeedback((a49) => a49.symFadeAmbiguous(resolved.selectedAudioClipCount), isError: true);
      return;
    }
    if (resolved.effectiveTrack['locked'] == true) {
_setLocalizedFeedback((a49) => a49.symFadeTrackLocked, isError: true);
      return;
    }
    final clip = resolved.clip;
    if (clip == null) {
      _setLocalizedFeedback((a49) => a49.symFadeNoClip, isError: true);
      return;
    }
    if (_isManualGainLocked(clip)) {
_setLocalizedFeedback((a49) => a49.symFadeClipGainLocked, isError: true);
      return;
    }
    final clipId = clip['id'] as String;
    final range = (clip['timelineRange'] as Map?)?.cast<String, dynamic>();
    final duration = _parseQ(
      (range?['duration'] as Map?)?.cast<String, dynamic>(),
      fallback: _qInt(3),
    );
    final reqFade = _qInt(_customFadeMs, 1000);
    final plan = AudioEnvelopeLoudnessStrip.planSymmetricFadeKeyframes(
      clipDuration: duration,
      fadeIn: reqFade,
      fadeOut: reqFade,
    );
    if (plan.points.isEmpty) {
      _setLocalizedFeedback((a49) => a49.symFadeClipTooShort, isError: true);
      return;
    }
    final ops = <doc.EditOperation>[
      for (final pt in plan.points)
        doc.SetGainKeyframe(
          clipId,
          pt.localTime,
          pt.valueDb,
          interpolation: 'linear',
        ),
    ];
    final secLabel = '${(_customFadeMs / 1000).toStringAsFixed(1)}s';
    final a49 = AudioFinal3PanelsI18n.of(context);
    final label = a49.symFadeLabel(secLabel);
    if (!_hasFadeNetChange(
      _gainKeyframes(document, clipId),
      <({doc.Q time, double valueDb, String interpolation})>[
        for (final pt in plan.points)
          (time: pt.localTime, valueDb: pt.valueDb, interpolation: 'linear'),
      ],
    )) {
      _setLocalizedFeedback((i18n) => i18n.fadeAlreadyApplied(i18n.symFadeLabel(secLabel)), isError: false);
      return;
    }
    _applyAtomicOperation(
      doc.CompoundEditOperation(ops, label: label),
      okMessageBuilder: (i18n) => i18n.symFadeAppliedOk(i18n.symFadeLabel(secLabel), plan.clampedForOverlap ? i18n.symFadeClampNote : ''),
      idPrefix: 'a36-symmetric-fade',
    );
  }

  void _clearBoundaryKeyframes({
    required doc.ProjectDocument document,
    required List<Map<String, dynamic>> tracks,
    required Map<String, dynamic> track,
  }) {
    final kind = track['kind'] as String? ?? '';
    if (kind != 'audio') {
_setLocalizedFeedback((a49) => a49.clearUnsupportedTrack(kind), isError: true);
      return;
    }
    final resolved = _resolveAudioTarget(tracks, track);
    if (resolved.ambiguousSelection) {
_setLocalizedFeedback((a49) => a49.clearAmbiguous(resolved.selectedAudioClipCount), isError: true);
      return;
    }
    if (resolved.effectiveTrack['locked'] == true) {
_setLocalizedFeedback((a49) => a49.clearTrackLocked, isError: true);
      return;
    }
    final clip = resolved.clip;
    if (clip == null) {
      _setLocalizedFeedback((a49) => a49.clearNoClip, isError: false);
      return;
    }
    final clipId = clip['id'] as String;
    final keyframes = _gainKeyframes(document, clipId);
    if (keyframes.isEmpty) {
      _setLocalizedFeedback((a49) => a49.clearNoKeyframes, isError: false);
      return;
    }
    final ops = <doc.EditOperation>[
      for (final kf in keyframes)
        doc.RemoveGainKeyframe(
          clipId,
          _parseQ(
            ((kf['localTime'] ?? kf['time']) as Map?)?.cast<String, dynamic>(),
          ),
        ),
    ];
    _applyAtomicOperation(
      doc.CompoundEditOperation(ops, label: AudioFinal3PanelsI18n.of(context).clearOpLabel),
      okMessageBuilder: (a49) => a49.clearOk(ops.length),
      idPrefix: 'a6-clear-env',
    );
  }

  void _updateMasterBus(
    doc.ProjectDocument document, {
    double? gainDb,
    double? pan,
    bool? muted,
    bool? solo,
    required String Function(AudioFinal3PanelsI18n) okMessageBuilder,
  }) {
    final bus = _masterBus(document);
    if (bus == null) {
      _setLocalizedFeedback((a49) => a49.masterBusMissing, isError: true);
      return;
    }
    final nextGain = (gainDb ?? (bus['gainDb'] as num).toDouble())
        .clamp(-96.0, 12.0);
    final nextPan = (pan ?? (bus['pan'] as num).toDouble()).clamp(-1.0, 1.0);
    final nextMuted = muted ?? (bus['muted'] as bool);
    final nextSolo = solo ?? (bus['solo'] as bool);
    _applyAtomicOperation(
      doc.SetMasterAudio(
        gainDb: nextGain,
        pan: nextPan,
        muted: nextMuted,
        solo: nextSolo,
      ),
      okMessageBuilder: okMessageBuilder,
      idPrefix: 'a6-master',
    );
  }

  void _copyDiagnosticsSummary(String summaryText) {
    Clipboard.setData(ClipboardData(text: summaryText));
    widget.onSummaryCopied?.call(summaryText);
    setState(() {
      _copiedSummary = true;
    });
  }

  Widget _touchButton({
    required Key key,
    required String label,
    required VoidCallback onPressed,
    bool active = false,
    bool danger = false,
  }) {
    final bg = active
        ? Color(_palette.accent)
        : danger
            ? Color(_palette.statusError)
            : Color(_palette.surfaceRaised);
    final fg = (active || danger)
        ? Color(_palette.onAccent)
        : Color(_palette.textPrimary);
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: active,
        enabled: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: TextButton(
            key: key,
            onPressed: onPressed,
            style: TextButton.styleFrom(
              backgroundColor: bg,
              foregroundColor: fg,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              minimumSize: const Size(
                EditingBayTokens.minTouch,
                EditingBayTokens.minTouch,
              ),
              shape: RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(EditingBayTokens.cardRadius),
                side: BorderSide(color: Color(_palette.hairline)),
              ),
            ),
            child: Text(label, softWrap: false),
          ),
        ),
      ),
    );
  }

  Widget _badge(
    String text, {
    Key? key,
    required int colorToken,
    bool liveRegion = false,
  }) {
    final badge = Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(colorToken)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: Color(colorToken),
        ),
      ),
    );
    if (!liveRegion) return badge;
    return Semantics(liveRegion: true, child: badge);
  }

  Widget _buildLoudnessCard({required String diagnosticsSummary}) {
    final lc = widget.loudnessController;
    final reading = lc?.lastReading;
    final report = lc?.lastReport;
    final summary = reading == null
        ? _strings.loudnessUnmeasured
        : '${_strings.loudnessMeasuredPrefix}Integrated ${reading.integratedLufs?.toStringAsFixed(1) ?? '--'} LUFS · '
            'True Peak ${reading.truePeakDbTp?.toStringAsFixed(1) ?? '--'} dBTP · '
            'GR ${(report?.maxGainReductionDb ?? 0.0).toStringAsFixed(1)} dB';

    return Material(
      color: Color(_palette.surfaceRaised),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(_palette.hairline)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _strings.loudnessCardTitle,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(_palette.textPrimary),
                ),
              ),
              Directionality(
                key: const Key('a49_envelope_loudness_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  '[-96, 12] dB · LUFS / dBTP',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(_palette.textSecondary),
                  ),
                ),
              ),
              _touchButton(
                key: AudioEnvelopeLoudnessStrip.copySummaryKey,
                label: _strings.copyAudioSummary,
                onPressed: () => _copyDiagnosticsSummary(diagnosticsSummary),
              ),
              if (_copiedSummary)
                _badge(
                  _strings.copiedAudioSummary,
                  key: AudioEnvelopeLoudnessStrip.copiedBadgeKey,
                  colorToken: _palette.statusOk,
                  liveRegion: true,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            summary,
            style: TextStyle(
              fontSize: 12,
              color: Color(_palette.textSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Directionality(
            key: const Key('a42-envelope-technical-ltr'),
            textDirection: TextDirection.ltr,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final lock in AudioEnvelopeLoudnessStrip.permanentHonestyLocks)
                  _badge(lock, colorToken: _palette.statusWarn),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _palette = EditingBayPalette.of(context);
    _strings = AudioEnvelopeV024Strings.of(context);
    final listenables = <Listenable>[
      widget.controller.session,
      if (widget.loudnessController != null) widget.loudnessController!,
    ];

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final document = widget.controller.nleDocument;
        final tracks = _tracks(document);
        final selectedTrack = _resolveSelectedTrack(tracks);
        final resolved = selectedTrack == null
            ? null
            : _resolveAudioTarget(tracks, selectedTrack);
        final effectiveTrack = resolved?.effectiveTrack ?? selectedTrack;
        final targetClip = resolved?.clip;
        final targetClipId = targetClip?['id'] as String?;
        final targetClipName = targetClip?['name'] as String?;
        final ambiguousSelection = resolved?.ambiguousSelection ?? false;
        final selectedAudioClipCount = resolved?.selectedAudioClipCount ?? 0;
        final keyframeCount = targetClipId == null
            ? 0
            : _gainKeyframes(document, targetClipId).length;
        final masterBus = _masterBus(document);
        final masterGainDb =
            masterBus == null ? 0.0 : (masterBus['gainDb'] as num).toDouble();
        final masterPan =
            masterBus == null ? 0.0 : (masterBus['pan'] as num).toDouble();
        final masterMuted =
            masterBus == null ? false : (masterBus['muted'] as bool);
        final masterSolo =
            masterBus == null ? false : (masterBus['solo'] as bool);

        final lc = widget.loudnessController;
        final diagnosticsSummary =
            AudioEnvelopeLoudnessStrip.buildDeterministicDiagnosticsSummary(
          trackId: effectiveTrack?['id'] as String? ?? 'none',
          trackName: effectiveTrack?['name'] as String? ?? 'none',
          trackKind: effectiveTrack?['kind'] as String? ?? 'none',
          syncLock: effectiveTrack?['syncLock'] == true,
          targetClipId: targetClipId,
          targetClipName: targetClipName,
          ambiguousSelection: ambiguousSelection,
          selectedAudioClipCount: selectedAudioClipCount,
          keyframeCount: keyframeCount,
          masterGainDb: masterGainDb,
          masterPan: masterPan,
          masterMuted: masterMuted,
          masterSolo: masterSolo,
          integratedLufs: lc?.lastReading?.integratedLufs,
          truePeakDbTp: lc?.lastReading?.truePeakDbTp,
          maxGainReductionDb: lc?.lastReport?.maxGainReductionDb,
        );

        final badgeLabel = _strings.targetBadge(
          ambiguous: ambiguousSelection,
          selectedCount: selectedAudioClipCount,
          clipName: targetClipName,
          keyframeCount: keyframeCount,
          masterGainDb: masterGainDb,
        );
        final badgeColorToken = ambiguousSelection
            ? _palette.statusError
            : _palette.accent;

        final String statusLabel;
        final int statusColorToken;
        if (ambiguousSelection) {
          statusLabel = _strings.statusAmbiguous;
          statusColorToken = _palette.statusError;
        } else if (masterMuted) {
          statusLabel = _strings.statusMasterMuted;
          statusColorToken = _palette.statusWarn;
        } else if (masterGainDb > 0.0 ||
            (lc?.lastReading?.truePeakDbTp ?? -99.0) > -1.0) {
          statusLabel = _strings.statusMasterLevelWarn;
          statusColorToken = _palette.statusWarn;
        } else if (targetClipId == null) {
          statusLabel = _strings.statusNoClip;
          statusColorToken = _palette.textSecondary;
        } else if (keyframeCount > 0) {
          statusLabel = _strings.statusEnvelopeReady(keyframeCount);
          statusColorToken = _palette.statusOk;
        } else {
          statusLabel = _strings.statusPendingEnvelope;
          statusColorToken = _palette.statusInfo;
        }

        return Material(
          color: Color(_palette.surface),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(color: Color(_palette.hairline)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    _strings.envelopeTitle,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(_palette.textPrimary),
                    ),
                  ),
                  _badge(
                    statusLabel,
                    key: AudioEnvelopeLoudnessStrip.statusBadgeKey,
                    colorToken: statusColorToken,
                    liveRegion: true,
                  ),
                  _badge(
                    badgeLabel,
                    key: AudioEnvelopeLoudnessStrip.targetBadgeKey,
                    colorToken: badgeColorToken,
                    liveRegion: true,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final track in tracks)
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.trackChipKey(
                        track['id'] as String,
                      ),
                      label:
                          '${track['name']} (${track['kind']}${track['locked'] == true ? _strings.trackLockedSuffix : ''})',
                      active: selectedTrack != null &&
                          selectedTrack['id'] == track['id'],
                      onPressed: () {
                        setState(() {
                          _selectedTrackId = track['id'] as String;
                          _copiedSummary = false;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                effectiveTrack == null
                    ? _strings.noAvailableTrack
                    : _strings.targetSummaryLine(
                        trackName: '${effectiveTrack['name']}',
                        clipName: targetClipName,
                        ambiguous: ambiguousSelection,
                        selectedCount: selectedAudioClipCount,
                        keyframeCount: keyframeCount,
                        syncLock: effectiveTrack['syncLock'],
                      ),
                style: TextStyle(
                  fontSize: 12,
                  color: Color(_palette.textSecondary),
                ),
              ),
              const SizedBox(height: 8),
              if (selectedTrack != null)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeIn500msKey,
                      label: '${_strings.fadeInLabel} 0.5s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                        isFadeIn: true,
                        durationMs: 500,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeIn1000msKey,
                      label: '${_strings.fadeInLabel} 1.0s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                        isFadeIn: true,
                        durationMs: 1000,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeIn2000msKey,
                      label: '${_strings.fadeInLabel} 2.0s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                        isFadeIn: true,
                        durationMs: 2000,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeOut500msKey,
                      label: '${_strings.fadeOutLabel} 0.5s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                        isFadeIn: false,
                        durationMs: 500,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeOut1000msKey,
                      label: '${_strings.fadeOutLabel} 1.0s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                        isFadeIn: false,
                        durationMs: 1000,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeOut2000msKey,
                      label: '${_strings.fadeOutLabel} 2.0s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                        isFadeIn: false,
                        durationMs: 2000,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.clearEnvelopeKey,
                      label: _strings.clearBoundaryKeyframes,
                      danger: keyframeCount > 0,
                      onPressed: () => _clearBoundaryKeyframes(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Text(
                _strings.masterBusSummary(
                  gainDb: masterGainDb,
                  pan: masterPan,
                  muted: masterMuted,
                  solo: masterSolo,
                ),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(_palette.textPrimary),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterGainMinusKey,
                    label: _strings.masterMinus3,
                    onPressed: () => _updateMasterBus(
                      document,
                      gainDb: masterGainDb - 3.0,
                      okMessageBuilder: (a49) => a49.masterGainAdjusted((masterGainDb - 3.0).clamp(-96.0, 12.0).toStringAsFixed(1)),
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterGainResetKey,
                    label: _strings.masterZero,
                    active: masterGainDb == 0.0,
                    onPressed: () => _updateMasterBus(
                      document,
                      gainDb: 0.0,
                      okMessageBuilder: (a49) => a49.masterGainResetZero,
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterGainPlusKey,
                    label: _strings.masterPlus3,
                    onPressed: () => _updateMasterBus(
                      document,
                      gainDb: masterGainDb + 3.0,
                      okMessageBuilder: (a49) => a49.masterGainAdjusted((masterGainDb + 3.0).clamp(-96.0, 12.0).toStringAsFixed(1)),
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterPanLeftKey,
                    label: _strings.panLeft,
                    active: masterPan < 0,
                    onPressed: () => _updateMasterBus(
                      document,
                      pan: -0.5,
                      okMessageBuilder: (a49) => a49.masterPanLeft,
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterPanCenterKey,
                    label: _strings.panCenter,
                    active: masterPan == 0.0,
                    onPressed: () => _updateMasterBus(
                      document,
                      pan: 0.0,
                      okMessageBuilder: (a49) => a49.masterPanCenter,
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterPanRightKey,
                    label: _strings.panRight,
                    active: masterPan > 0,
                    onPressed: () => _updateMasterBus(
                      document,
                      pan: 0.5,
                      okMessageBuilder: (a49) => a49.masterPanRight,
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterMuteKey,
                    label: masterMuted ? _strings.unmuteM : _strings.muteM,
                    active: masterMuted,
                    onPressed: () => _updateMasterBus(
                      document,
                      muted: !masterMuted,
                      okMessageBuilder: (a49) => a49.masterMuteToggled(muted: !masterMuted),
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterSoloKey,
                    label: masterSolo ? _strings.unsoloS : _strings.soloS,
                    active: masterSolo,
                    onPressed: () => _updateMasterBus(
                      document,
                      solo: !masterSolo,
                      okMessageBuilder: (a49) => a49.masterSoloToggled(solo: !masterSolo),
                    ),
                  ),
                ],
              ),
              if (_feedbackText != null) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Color(_palette.surfaceRaised),
                      borderRadius:
                          BorderRadius.circular(EditingBayTokens.cardRadius),
                      border: Border.all(
                        color: Color(
                          _feedbackIsError
                              ? _palette.statusError
                              : _palette.statusOk,
                        ),
                      ),
                    ),
                    child: Text(
                      _feedbackResolver != null
                          ? _feedbackResolver!(AudioFinal3PanelsI18n.of(context))
                          : _strings.localizeEnvelopeFeedback(_feedbackText!),
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(
                          _feedbackIsError
                              ? _palette.statusError
                              : _palette.statusOk,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _buildLoudnessCard(diagnosticsSummary: diagnosticsSummary),
              if (selectedTrack != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _badge(
                      '${_strings.customFadeDurationPrefix}${(_customFadeMs / 1000).toStringAsFixed(1)}s',
                      key: AudioEnvelopeLoudnessStrip.customFadeValueKey,
                      colorToken: _palette.statusInfo,
                      liveRegion: true,
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.customFadeMinusKey,
                      label: '-0.1s',
                      onPressed: () => _stepCustomFade(
                        -AudioEnvelopeLoudnessStrip.customFadeStepMs,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.customFadePlusKey,
                      label: '+0.1s',
                      onPressed: () => _stepCustomFade(
                        AudioEnvelopeLoudnessStrip.customFadeStepMs,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.applyCustomFadeInKey,
                      label: _strings.applyCustomFadeIn,
                      onPressed: () => _applyFadePreset(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                        isFadeIn: true,
                        durationMs: _customFadeMs,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.applyCustomFadeOutKey,
                      label: _strings.applyCustomFadeOut,
                      onPressed: () => _applyFadePreset(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                        isFadeIn: false,
                        durationMs: _customFadeMs,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.applySymmetricFadeKey,
                      label: _strings.applySymmetricFade,
                      onPressed: () => _applySymmetricFade(
                        document: document,
                        tracks: tracks,
                        track: selectedTrack,
                      ),
                    ),
                  ],
                ),
              ],
            ],
            ),
          ),
        );
      },
    );
  }
}
