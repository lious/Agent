/// Slice A5 + Slice A16: Jianying/CapCut-aligned multi-track audio mixer & I-009
/// volume keyframes strip with timeline selection sync, multi-select fail-closed
/// guard, track category filter chips, and deterministic mixer summary copy.
///
/// Pure Web-safe Flutter widget using only `material_ui`, `flutter/services`,
/// and `EditingBayTokens`.
/// Single source of truth is `ProfessionalWorkbenchController.nleDocument`.
/// Audio, video and caption track mute/solo route through the same
/// setTrackMuteSolo command as the track header (inline, zero dialog).
/// This mixer strip never changes syncLock, and official
/// limiter admission (`defaultExportUsesLimiter == false`) is untouched.
/// The professional timeline track header provides 同步锁（SL）.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/audio_workbench_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

enum _MixerTrackFilter { all, audio, visual }

class _MixerTrackRow {
  const _MixerTrackRow({
    required this.id,
    required this.kind,
    required this.name,
    required this.muted,
    required this.solo,
    required this.locked,
  });

  final String id;
  final String kind;
  final String name;
  final bool muted;
  final bool solo;
  final bool locked;
}

class _AudioClipEntry {
  const _AudioClipEntry({
    required this.id,
    required this.trackName,
    required this.trackLocked,
    required this.manualGainLocked,
    required this.label,
    required this.start,
    required this.duration,
    required this.staticGainDb,
    required this.keyframes,
  });

  final String id;
  final String trackName;
  final bool trackLocked;
  final bool manualGainLocked;
  final String label;
  final doc.Q start;
  final doc.Q duration;
  final double staticGainDb;
  final List<_GainKeyframeEntry> keyframes;
}

class _GainKeyframeEntry {
  const _GainKeyframeEntry({
    required this.localTime,
    required this.valueDb,
    required this.interpolation,
  });

  final doc.Q localTime;
  final double valueDb;
  final String interpolation;
}

class _ResolvedMixerTarget {
  const _ResolvedMixerTarget({
    required this.clip,
    required this.ambiguousSelection,
    required this.selectedAudioClipIds,
  });

  final _AudioClipEntry? clip;
  final bool ambiguousSelection;
  final List<String> selectedAudioClipIds;
}

class MixerTrackResetCandidate {
  const MixerTrackResetCandidate({
    required this.id,
    required this.kind,
    required this.muted,
    required this.solo,
    required this.locked,
  });

  final String id;
  final String kind;
  final bool muted;
  final bool solo;
  final bool locked;
}

class MixerBatchTrackResetPlan {
  const MixerBatchTrackResetPlan({
    required this.targetTrackIds,
    required this.skippedLockedTrackIds,
  });

  final List<String> targetTrackIds;
  final List<String> skippedLockedTrackIds;
}

class MixerKeyframeSample {
  const MixerKeyframeSample({
    required this.localTime,
    required this.valueDb,
    required this.interpolation,
  });

  final doc.Q localTime;
  final double valueDb;
  final String interpolation;
}

class MixerBatchKeyframeOffsetPlan {
  const MixerBatchKeyframeOffsetPlan({
    required this.shifted,
    required this.hasNetChange,
    this.clampedCount = 0,
  });

  final List<MixerKeyframeSample> shifted;
  final bool hasNetChange;
  final int clampedCount;
}

class MixerBatchKeyframeInterpolationPlan {
  const MixerBatchKeyframeInterpolationPlan({
    required this.updated,
    required this.hasNetChange,
  });

  final List<MixerKeyframeSample> updated;
  final bool hasNetChange;
}

class MixerBatchKeyframeZeroResetPlan {
  const MixerBatchKeyframeZeroResetPlan({
    required this.updated,
    required this.hasNetChange,
  });

  final List<MixerKeyframeSample> updated;
  final bool hasNetChange;
}

class MixerBatchKeyframeClearPlan {
  const MixerBatchKeyframeClearPlan({
    required this.localTimes,
    required this.hasNetChange,
  });

  final List<doc.Q> localTimes;
  final bool hasNetChange;
}

/// Standalone multi-track audio mixer & I-009 volume keyframe control strip.
class AudioMixerKeyframesStrip extends StatefulWidget {
  const AudioMixerKeyframesStrip({
    super.key,
    required this.controller,
    this.onSummaryCopied,
  });

  final ProfessionalWorkbenchController controller;
  final ValueChanged<String>? onSummaryCopied;

  static const Key stripKey = ValueKey<String>('audio-mixer-keyframes-strip');
  static const Key feedbackBannerKey =
      ValueKey<String>('audio-mixer-feedback-banner');
  static const Key statusBadgeKey =
      ValueKey<String>('a16-mixer-status-badge');
  static const Key copySummaryKey =
      ValueKey<String>('a16-copy-mixer-summary');
  static const Key copiedBadgeKey =
      ValueKey<String>('a16-copied-mixer-summary-badge');
  static const Key filterAllKey = ValueKey<String>('a16-mixer-filter-all');
  static const Key filterAudioKey = ValueKey<String>('a16-mixer-filter-audio');
  static const Key filterVisualKey =
      ValueKey<String>('a16-mixer-filter-visual');

  static const Key unmuteAllAudioKey =
      ValueKey<String>('a37-mixer-unmute-all-audio');
  static const Key clearAllSoloKey =
      ValueKey<String>('a37-mixer-clear-all-solo');
  static const Key batchOffsetMinus3DbKey =
      ValueKey<String>('a37-mixer-batch-offset-minus-3db');
  static const Key batchOffsetPlus3DbKey =
      ValueKey<String>('a37-mixer-batch-offset-plus-3db');
  static const Key batchInterpLinearKey =
      ValueKey<String>('a39-kf-batch-interp-linear');
  static const Key batchInterpHoldKey =
      ValueKey<String>('a39-kf-batch-interp-hold');
  static const Key batchResetZeroDbKey =
      ValueKey<String>('a39-kf-batch-reset-0db');
  static const Key batchClearAllKey =
      ValueKey<String>('a39-kf-batch-clear-all');

  static MixerBatchKeyframeInterpolationPlan planBatchKeyframeInterpolation(
    List<MixerKeyframeSample> keyframes, {
    required String interpolation,
  }) {
    if (interpolation != 'linear' && interpolation != 'hold') {
      return const MixerBatchKeyframeInterpolationPlan(
        updated: <MixerKeyframeSample>[],
        hasNetChange: false,
      );
    }
    final updated = <MixerKeyframeSample>[];
    for (final kf in keyframes) {
      if (kf.interpolation != interpolation) {
        updated.add(
          MixerKeyframeSample(
            localTime: kf.localTime,
            valueDb: kf.valueDb,
            interpolation: interpolation,
          ),
        );
      }
    }
    return MixerBatchKeyframeInterpolationPlan(
      updated: updated,
      hasNetChange: updated.isNotEmpty,
    );
  }

  static MixerBatchKeyframeZeroResetPlan planBatchKeyframeZeroReset(
    List<MixerKeyframeSample> keyframes,
  ) {
    final updated = <MixerKeyframeSample>[];
    for (final kf in keyframes) {
      if (kf.valueDb != 0.0) {
        updated.add(
          MixerKeyframeSample(
            localTime: kf.localTime,
            valueDb: 0.0,
            interpolation: kf.interpolation,
          ),
        );
      }
    }
    return MixerBatchKeyframeZeroResetPlan(
      updated: updated,
      hasNetChange: updated.isNotEmpty,
    );
  }

  static MixerBatchKeyframeClearPlan planBatchKeyframeClear(
    List<MixerKeyframeSample> keyframes,
  ) {
    final times = <doc.Q>[for (final kf in keyframes) kf.localTime];
    return MixerBatchKeyframeClearPlan(
      localTimes: times,
      hasNetChange: times.isNotEmpty,
    );
  }

  static const double minGainDb = -96.0;
  static const double maxGainDb = 12.0;

  /// Pure planner selecting only unlocked audio tracks that need mute/solo cleared.
  /// Video and caption tracks are never touched.
  static MixerBatchTrackResetPlan planBatchAudioTrackReset(
    List<MixerTrackResetCandidate> tracks, {
    required bool clearMute,
    required bool clearSolo,
  }) {
    final targets = <String>[];
    final skippedLocked = <String>[];
    for (final tr in tracks) {
      if (tr.kind != 'audio') continue;
      final needsReset =
          (clearMute && tr.muted) || (clearSolo && tr.solo);
      if (!needsReset) continue;
      if (tr.locked) {
        skippedLocked.add(tr.id);
      } else {
        targets.add(tr.id);
      }
    }
    return MixerBatchTrackResetPlan(
      targetTrackIds: List<String>.unmodifiable(targets),
      skippedLockedTrackIds: List<String>.unmodifiable(skippedLocked),
    );
  }

  /// Pure planner shifting all volume keyframes by `deltaDb` while preserving
  /// relative shape, timestamps, and interpolation modes, clamped to
  /// `[minDb, maxDb]`.
  static MixerBatchKeyframeOffsetPlan planBatchKeyframeOffset(
    List<MixerKeyframeSample> keyframes, {
    required double deltaDb,
    double minDb = minGainDb,
    double maxDb = maxGainDb,
  }) {
    if (keyframes.isEmpty || deltaDb == 0.0) {
      return MixerBatchKeyframeOffsetPlan(
        shifted: List<MixerKeyframeSample>.unmodifiable(keyframes),
        hasNetChange: false,
      );
    }
    final shifted = <MixerKeyframeSample>[];
    var changed = false;
    var clampedCount = 0;
    for (final kf in keyframes) {
      final raw = kf.valueDb + deltaDb;
      final clamped = raw.clamp(minDb, maxDb).toDouble();
      if ((clamped - raw).abs() > 1e-9) {
        clampedCount += 1;
      }
      if ((clamped - kf.valueDb).abs() > 1e-9) {
        changed = true;
      }
      shifted.add(
        MixerKeyframeSample(
          localTime: kf.localTime,
          valueDb: clamped,
          interpolation: kf.interpolation,
        ),
      );
    }
    return MixerBatchKeyframeOffsetPlan(
      shifted: List<MixerKeyframeSample>.unmodifiable(shifted),
      hasNetChange: changed,
      clampedCount: clampedCount,
    );
  }
  static const Key filterEmptyKey = ValueKey<String>('a16-mixer-filter-empty');
  static const Key addKeyframeKey =
      ValueKey<String>('audio-mixer-kf-add');
  static const Key removeKeyframeKey =
      ValueKey<String>('audio-mixer-kf-remove');
  static const Key timeStepMinusKey =
      ValueKey<String>('audio-mixer-kf-time-minus');
  static const Key timeStepPlusKey =
      ValueKey<String>('audio-mixer-kf-time-plus');
  static const Key gainStepMinusKey =
      ValueKey<String>('audio-mixer-kf-gain-minus');
  static const Key gainStepPlusKey =
      ValueKey<String>('audio-mixer-kf-gain-plus');
  static const Key interpLinearKey =
      ValueKey<String>('audio-mixer-kf-interp-linear');
  static const Key interpHoldKey =
      ValueKey<String>('audio-mixer-kf-interp-hold');
  static const Key prevKeyframeKey = ValueKey<String>('a34-kf-prev');
  static const Key nextKeyframeKey = ValueKey<String>('a34-kf-next');
  static const Key snapToPlayheadKey = ValueKey<String>('a34-kf-snap-playhead');
  static const Key resetGain0DbKey = ValueKey<String>('a34-kf-gain-reset-0db');
  static const Key keyframeMatchBadgeKey = ValueKey<String>('a34-kf-match-badge');
  static Key keyframeRowKey(int index) => ValueKey<String>('a34-kf-row-$index');

  static const List<String> permanentHonestyLocks = <String>[
    'defaultExportUsesLimiter == false',
    'v024OfficialGateFlipped == false',
    'i060Claimed == false',
    'i023Closed == false',
    'physicalPresentationVerified == false',
  ];

  static Key muteKey(String trackId) =>
      ValueKey<String>('audio-mixer-mute-$trackId');
  static Key soloKey(String trackId) =>
      ValueKey<String>('audio-mixer-solo-$trackId');
  static Key clipChipKey(String clipId) =>
      ValueKey<String>('audio-mixer-clip-$clipId');
  static Key gainPresetKey(int gainDb) =>
      ValueKey<String>('audio-mixer-gain-preset-$gainDb');
  static Key keyframeChipKey(int index) =>
      ValueKey<String>('audio-mixer-kf-chip-$index');

  /// Pure deterministic audio mixer summary (zero timestamps, zero I/O).
  static String buildDeterministicMixerSummary({
    required int audioTrackCount,
    required int mutedAudioTrackCount,
    required int soloAudioTrackCount,
    required int visualCaptionTrackCount,
    required String activeFilterLabel,
    required String? targetClipLabel,
    required bool ambiguousSelection,
    required double? staticGainDb,
    required int keyframeCount,
  }) {
    final targetDesc = ambiguousSelection
        ? 'AMBIGUOUS_AUDIO_SELECTION'
        : (targetClipLabel ?? 'none');
    final gainDesc =
        staticGainDb == null ? 'n/a' : '${staticGainDb.toStringAsFixed(1)} dB';
    final buffer = StringBuffer()
      ..writeln('Studio Audio Mixer Summary (Slice A16)')
      ..writeln(
        'tracks: audio=$audioTrackCount (muted=$mutedAudioTrackCount, solo=$soloAudioTrackCount), visualCaption=$visualCaptionTrackCount, filter=$activeFilterLabel',
      )
      ..writeln(
        'targetClip: $targetDesc, staticGain=$gainDesc, keyframes=$keyframeCount',
      )
      ..writeln('honestyLocks: ${permanentHonestyLocks.join('; ')}')
      ..write('syncLockUntouched=true; sixPlatformVerified=false');
    return buffer.toString();
  }

  @override
  State<AudioMixerKeyframesStrip> createState() =>
      _AudioMixerKeyframesStripState();
}

class _AudioMixerKeyframesStripState extends State<AudioMixerKeyframesStrip> {
  String? _selectedClipId;
  String _lastSelectionSignature = '';
  _MixerTrackFilter _trackFilter = _MixerTrackFilter.all;
  doc.Q _keyframeTime = doc.Q.of(0);
  double _keyframeGainDb = 0.0;
  String _interpolation = 'linear';
  String? _feedbackMessage;
  bool _feedbackIsError = false;
  bool _copiedSummary = false;

  String _selectionSignatureOf(ProfessionalWorkbenchController controller) {
    final ids = controller.session.selected.map((c) => c.id).toList()..sort();
    return ids.join(',');
  }

  @override
  void initState() {
    super.initState();
    _lastSelectionSignature = _selectionSignatureOf(widget.controller);
    widget.controller.session.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant AudioMixerKeyframesStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onControllerChanged);
      _lastSelectionSignature = _selectionSignatureOf(widget.controller);
      _selectedClipId = null;
      _copiedSummary = false;
      widget.controller.session.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final nextSig = _selectionSignatureOf(widget.controller);
    final selectionChanged = nextSig != _lastSelectionSignature;
    setState(() {
      _copiedSummary = false;
      if (selectionChanged) {
        _lastSelectionSignature = nextSig;
        _selectedClipId = null;
      }
    });
  }

  List<_MixerTrackRow> _readTracks(doc.ProjectDocument document) {
    final json = document.toJson();
    final sequences = json['sequences'] as List?;
    if (sequences == null || sequences.isEmpty) return const [];
    final rawTracks = (sequences.first as Map)['tracks'] as List? ?? const [];
    return [
      for (final item in rawTracks)
        if (item is Map)
          _MixerTrackRow(
            id: item['id'] as String? ?? '',
            kind: item['kind'] as String? ?? 'unknown',
            name: item['name'] as String? ?? (item['id'] as String? ?? ''),
            muted: item['muted'] == true,
            solo: item['solo'] == true,
            locked: item['locked'] == true,
          ),
    ];
  }

  List<_AudioClipEntry> _readAudioClips(doc.ProjectDocument document) {
    final json = document.toJson();
    final sequences = json['sequences'] as List?;
    if (sequences == null || sequences.isEmpty) return const [];
    final rawTracks = (sequences.first as Map)['tracks'] as List? ?? const [];
    final effects = (json['effects'] as List? ?? const []).whereType<Map>();

    final clips = <_AudioClipEntry>[];
    for (final track in rawTracks.whereType<Map>()) {
      if (track['kind'] != 'audio') continue;
      final trackName = track['name'] as String? ?? '音频轨';
      final items = track['items'] as List? ?? const [];
      for (final clip in items.whereType<Map>()) {
        if (clip['source'] == null) continue;
        final clipId = clip['id'] as String? ?? '';
        final timelineRange = clip['timelineRange'] as Map?;
        final startJson = timelineRange?['start'] as Map?;
        final start = startJson != null
            ? doc.Q.fromJson(Map<String, dynamic>.from(startJson))
            : doc.Q.of(0);
        final durationJson = timelineRange?['duration'] as Map?;
        final duration = durationJson != null
            ? doc.Q.fromJson(Map<String, dynamic>.from(durationJson))
            : doc.Q.of(0);

        double staticGainDb = 0.0;
        final keyframes = <_GainKeyframeEntry>[];
        for (final eff in effects) {
          final owner = eff['owner'] as Map?;
          if (eff['type'] == 'gain' &&
              owner != null &&
              owner['kind'] == 'clip' &&
              owner['id'] == clipId) {
            final params = eff['parameters'] as Map?;
            staticGainDb = (params?['gainDb'] as num?)?.toDouble() ?? 0.0;
            final rawKfs = eff['keyframes'] as List? ?? const [];
            for (final kf in rawKfs.whereType<Map>()) {
              final lt = kf['localTime'] as Map?;
              if (lt == null) continue;
              keyframes.add(
                _GainKeyframeEntry(
                  localTime: doc.Q.fromJson(Map<String, dynamic>.from(lt)),
                  valueDb: (kf['value'] as num?)?.toDouble() ?? 0.0,
                  interpolation: kf['interpolation'] as String? ?? 'linear',
                ),
              );
            }
            break;
          }
        }
        keyframes.sort((a, b) => a.localTime.compareTo(b.localTime));

        final lockedFields = clip['lockedFields'];
        final manualGainLocked =
            lockedFields is List && lockedFields.contains('gain');
        clips.add(
          _AudioClipEntry(
            id: clipId,
            trackName: trackName,
            trackLocked: track['locked'] == true,
            manualGainLocked: manualGainLocked,
            label: clip['name'] as String? ??
                (clipId.length > 8 ? clipId.substring(0, 8) : clipId),
            start: start,
            duration: duration,
            staticGainDb: staticGainDb,
            keyframes: keyframes,
          ),
        );
      }
    }
    return clips;
  }

  _ResolvedMixerTarget _resolveTarget(List<_AudioClipEntry> audioClips) {
    if (audioClips.isEmpty) {
      return const _ResolvedMixerTarget(
        clip: null,
        ambiguousSelection: false,
        selectedAudioClipIds: <String>[],
      );
    }

    if (_selectedClipId != null) {
      for (final clip in audioClips) {
        if (clip.id == _selectedClipId) {
          return _ResolvedMixerTarget(
            clip: clip,
            ambiguousSelection: false,
            selectedAudioClipIds: <String>[clip.id],
          );
        }
      }
    }

    final selectedIds = widget.controller.session.selected.map((c) => c.id).toSet();
    final matched = <_AudioClipEntry>[
      for (final clip in audioClips)
        if (selectedIds.contains(clip.id)) clip,
    ];

    if (matched.length > 1) {
      return _ResolvedMixerTarget(
        clip: matched.first,
        ambiguousSelection: true,
        selectedAudioClipIds: <String>[for (final c in matched) c.id],
      );
    }
    if (matched.length == 1) {
      return _ResolvedMixerTarget(
        clip: matched.first,
        ambiguousSelection: false,
        selectedAudioClipIds: <String>[matched.first.id],
      );
    }

    return _ResolvedMixerTarget(
      clip: audioClips.first,
      ambiguousSelection: false,
      selectedAudioClipIds: const <String>[],
    );
  }

  String _filterLabel(
    _MixerTrackFilter filter,
    AudioWorkbenchStrings i18n,
  ) => switch (filter) {
        _MixerTrackFilter.all => i18n.filterAll,
        _MixerTrackFilter.audio => i18n.filterAudio,
        _MixerTrackFilter.visual => i18n.filterVisual,
      };

  List<_MixerTrackRow> _applyTrackFilter(List<_MixerTrackRow> tracks) {
    return switch (_trackFilter) {
      _MixerTrackFilter.all => tracks,
      _MixerTrackFilter.audio =>
        tracks.where((t) => t.kind == 'audio').toList(),
      _MixerTrackFilter.visual =>
        tracks.where((t) => t.kind != 'audio').toList(),
    };
  }

  void _setFeedback(String message, {required bool isError}) {
    setState(() {
      _feedbackMessage = message;
      _feedbackIsError = isError;
      _copiedSummary = false;
    });
  }

  void _toggleTrackMuteSolo(
    _MixerTrackRow track, {
    required bool toggleMute,
  }) {
    final nextMuted = toggleMute ? !track.muted : track.muted;
    final nextSolo = toggleMute ? track.solo : !track.solo;
    widget.controller.setTrackMuteSolo(
      track.id,
      muted: nextMuted,
      solo: nextSolo,
    );
    final current = widget.controller.session.tracks
        .where((t) => t.id == track.id)
        .firstOrNull;
    final applied = current != null &&
        current.muted == nextMuted &&
        current.solo == nextSolo;
    _setFeedback(
      widget.controller.session.editMessage ?? '已更新轨道静音或独奏',
      isError: !applied,
    );
  }

  void _applyStaticGain(
    _ResolvedMixerTarget target,
    double gainDb,
  ) {
    if (target.ambiguousSelection || target.clip == null) {
      _setFeedback(
        'AMBIGUOUS_AUDIO_SELECTION：当前多选了 ${target.selectedAudioClipIds.length} 条音频片段，请先单选或在下方点选唯一目标片段。',
        isError: true,
      );
      return;
    }
    final clamped = gainDb.clamp(-96.0, 12.0);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetClipGain(target.clip!.id, clamped),
      okMessage: '已设置片段增益 ${clamped.toStringAsFixed(1)} dB',
      idPrefix: 'a5-clip-gain',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  doc.Q _clampedQuantizedTime(doc.Q candidate, doc.Q maxDuration) {
    var clamped = candidate;
    if (clamped < doc.Q.of(0)) {
      clamped = doc.Q.of(0);
    } else if (clamped > maxDuration) {
      clamped = maxDuration;
    }
    return doc.quantizeAudioSample(clamped);
  }

  void _stepTime(int halfSecondDelta, doc.Q maxDuration) {
    final step = doc.Q(BigInt.from(halfSecondDelta), BigInt.from(2));
    setState(() {
      _keyframeTime = _clampedQuantizedTime(_keyframeTime + step, maxDuration);
      _copiedSummary = false;
    });
  }

  void _stepGain(double deltaDb) {
    setState(() {
      _keyframeGainDb = (_keyframeGainDb + deltaDb).clamp(-96.0, 12.0);
      _copiedSummary = false;
    });
  }

  void _resetGainToZeroDb() {
    setState(() {
      _keyframeGainDb = 0.0;
      _copiedSummary = false;
    });
  }

  _GainKeyframeEntry? _findPrevKeyframe(_AudioClipEntry clip) {
    _GainKeyframeEntry? candidate;
    for (final kf in clip.keyframes) {
      if (kf.localTime < _keyframeTime) {
        candidate = kf;
      } else {
        break;
      }
    }
    return candidate;
  }

  _GainKeyframeEntry? _findNextKeyframe(_AudioClipEntry clip) {
    for (final kf in clip.keyframes) {
      if (kf.localTime > _keyframeTime) {
        return kf;
      }
    }
    return null;
  }

  _GainKeyframeEntry? _findMatchedKeyframe(_AudioClipEntry clip) {
    for (final kf in clip.keyframes) {
      if (kf.localTime == _keyframeTime) {
        return kf;
      }
    }
    return null;
  }

  void _jumpToKeyframe(_ResolvedMixerTarget target, _GainKeyframeEntry? kf) {
    if (target.ambiguousSelection || target.clip == null) {
      _setFeedback(
        'AMBIGUOUS_AUDIO_SELECTION：当前多选了 ${target.selectedAudioClipIds.length} 条音频片段，请先单选目标片段。',
        isError: true,
      );
      return;
    }
    if (kf == null) return;
    setState(() {
      _keyframeTime = kf.localTime;
      _keyframeGainDb = kf.valueDb;
      _interpolation = kf.interpolation;
      _copiedSummary = false;
      _feedbackMessage =
          '已跳转至关键帧 @ ${_formatQSeconds(kf.localTime)} (${kf.valueDb.toStringAsFixed(1)} dB, ${kf.interpolation})';
      _feedbackIsError = false;
    });
  }

  void _snapToPlayhead(_ResolvedMixerTarget target) {
    if (target.ambiguousSelection || target.clip == null) {
      _setFeedback(
        'AMBIGUOUS_AUDIO_SELECTION：当前多选了 ${target.selectedAudioClipIds.length} 条音频片段，无法对齐播放头。',
        isError: true,
      );
      return;
    }
    final clip = target.clip!;
    final playheadQ = doc.Q(
      BigInt.from(widget.controller.session.playheadUs),
      BigInt.from(1000000),
    );
    final rawLocal = playheadQ - clip.start;
    final bool clampedStart = rawLocal < doc.Q.of(0);
    final bool clampedEnd = rawLocal > clip.duration;
    final quantized = _clampedQuantizedTime(rawLocal, clip.duration);

    _GainKeyframeEntry? matched;
    for (final kf in clip.keyframes) {
      if (kf.localTime == quantized) {
        matched = kf;
        break;
      }
    }

    setState(() {
      _keyframeTime = quantized;
      if (matched != null) {
        _keyframeGainDb = matched.valueDb;
        _interpolation = matched.interpolation;
      }
      _copiedSummary = false;
      if (clampedStart) {
        _feedbackMessage = '播放头早于片段起点，已安全夹紧至 0.00s';
      } else if (clampedEnd) {
        _feedbackMessage =
            '播放头晚于片段终点，已安全夹紧至 ${_formatQSeconds(quantized)}';
      } else if (matched != null) {
        _feedbackMessage =
            '已对齐播放头并载入既有关键帧 @ ${_formatQSeconds(quantized)} (${matched.valueDb.toStringAsFixed(1)} dB)';
      } else {
        _feedbackMessage = '已对齐当前播放头 @ ${_formatQSeconds(quantized)}';
      }
      _feedbackIsError = false;
    });
  }

  void _addOrUpdateKeyframe(_ResolvedMixerTarget target) {
    if (target.ambiguousSelection || target.clip == null) {
      _setFeedback(
        'AMBIGUOUS_AUDIO_SELECTION：当前多选了 ${target.selectedAudioClipIds.length} 条音频片段，拒绝静默写入关键帧。',
        isError: true,
      );
      return;
    }
    final clip = target.clip!;
    final quantized = _clampedQuantizedTime(_keyframeTime, clip.duration);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetGainKeyframe(
        clip.id,
        quantized,
        _keyframeGainDb,
        interpolation: _interpolation,
      ),
      okMessage:
          '已写入音量关键帧 @ ${_formatQSeconds(quantized)} (${_keyframeGainDb.toStringAsFixed(1)} dB, $_interpolation)',
      idPrefix: 'a5-kf-set',
    );
    setState(() {
      _keyframeTime = quantized;
      _feedbackMessage = outcome.message;
      _feedbackIsError = !outcome.ok;
      _copiedSummary = false;
    });
  }

  void _removeKeyframe(_ResolvedMixerTarget target) {
    if (target.ambiguousSelection || target.clip == null) {
      _setFeedback(
        'AMBIGUOUS_AUDIO_SELECTION：当前多选了 ${target.selectedAudioClipIds.length} 条音频片段，拒绝静默删除关键帧。',
        isError: true,
      );
      return;
    }
    final clip = target.clip!;
    final quantized = _clampedQuantizedTime(_keyframeTime, clip.duration);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.RemoveGainKeyframe(clip.id, quantized),
      okMessage: '已删除音量关键帧 @ ${_formatQSeconds(quantized)}',
      idPrefix: 'a5-kf-del',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  void _copyMixerSummary(String summaryText) {
    Clipboard.setData(ClipboardData(text: summaryText));
    widget.onSummaryCopied?.call(summaryText);
    setState(() {
      _copiedSummary = true;
    });
  }

  String _formatQSeconds(doc.Q q) {
    final seconds = q.n.toDouble() / q.d.toDouble();
    return '${seconds.toStringAsFixed(2)}s';
  }

  String _kindLabel(String kind) => switch (kind) {
        'audio' => '音频轨',
        'video' => '视频轨',
        'caption' => '字幕轨',
        _ => kind,
      };

  Widget _badge({
    Key? key,
    required String label,
    required int colorToken,
    bool liveRegion = false,
  }) {
    final palette = EditingBayPalette.of(context);
    final badge = Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Color(colorToken)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Color(colorToken),
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
    if (!liveRegion) return badge;
    return Semantics(liveRegion: true, child: badge);
  }

  Widget _touchButton({
    required Key key,
    required String label,
    required VoidCallback? onPressed,
    required Color background,
    required Color foreground,
    Color? borderColor,
    bool active = false,
  }) {
    final palette = EditingBayPalette.of(context);
    final isEnabled = onPressed != null;
    final isSelected = isEnabled &&
        (active ||
            background == Color(palette.accent) ||
            background == Color(palette.statusError) ||
            background == Color(palette.statusWarn) ||
            borderColor == Color(palette.accent));
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: isSelected,
        enabled: isEnabled,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: OutlinedButton(
            key: key,
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(
                EditingBayTokens.minTouch,
                EditingBayTokens.minTouch,
              ),
              backgroundColor: background,
              foregroundColor: foreground,
              side: BorderSide(
                color: borderColor ?? Color(palette.hairline),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }

  void _batchResetAudioTracks(
    List<_MixerTrackRow> tracks, {
    required bool clearMute,
    required bool clearSolo,
  }) {
    final plan = AudioMixerKeyframesStrip.planBatchAudioTrackReset(
      <MixerTrackResetCandidate>[
        for (final tr in tracks)
          MixerTrackResetCandidate(
            id: tr.id,
            kind: tr.kind,
            muted: tr.muted,
            solo: tr.solo,
            locked: tr.locked,
          ),
      ],
      clearMute: clearMute,
      clearSolo: clearSolo,
    );
    final actionName = clearMute ? '取消全部静音' : '取消全部独奏';
    if (plan.targetTrackIds.isEmpty) {
      if (plan.skippedLockedTrackIds.isNotEmpty) {
        _setFeedback(
          'FIELD_LOCKED：仅锁定音频轨处于${clearMute ? '静音' : '独奏'}状态，拒绝改写',
          isError: true,
        );
      } else {
        _setFeedback(
          '当前无${clearMute ? '静音' : '独奏'}中的音频轨，无需重置',
          isError: false,
        );
      }
      return;
    }

    final trackById = <String, _MixerTrackRow>{
      for (final tr in tracks) tr.id: tr,
    };
    final ops = <doc.EditOperation>[
      for (final trackId in plan.targetTrackIds)
        doc.SetAudioTrackState(
          trackId,
          muted: clearMute ? false : (trackById[trackId]?.muted ?? false),
          solo: clearSolo ? false : (trackById[trackId]?.solo ?? false),
        ),
    ];
    final skippedNote = plan.skippedLockedTrackIds.isEmpty
        ? ''
        : '（已跳过 ${plan.skippedLockedTrackIds.length} 条锁定音频轨）';
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops, label: actionName),
      okMessage: '已对 ${plan.targetTrackIds.length} 条音频轨$actionName$skippedNote（1 步可撤销）',
      idPrefix: clearMute ? 'a37-unmute-all' : 'a37-clear-solo',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  void _applyBatchKeyframeOffset(
    _ResolvedMixerTarget target, {
    required double deltaDb,
  }) {
    if (target.ambiguousSelection) {
      _setFeedback(
        'AMBIGUOUS_AUDIO_SELECTION：当前多选了 ${target.selectedAudioClipIds.length} 条音频片段，请先单选 1 条音频片段后再整体偏移关键帧，未写入文档',
        isError: true,
      );
      return;
    }
    final clip = target.clip;
    if (clip == null) {
      _setFeedback('当前无可用音频片段，未写入关键帧偏移', isError: true);
      return;
    }
    if (clip.trackLocked || clip.manualGainLocked) {
      _setFeedback(
        'FIELD_LOCKED：目标音频轨或片段增益字段已锁定，拒绝整体偏移关键帧',
        isError: true,
      );
      return;
    }
    if (clip.keyframes.isEmpty) {
      _setFeedback('当前片段暂无音量关键帧，无需整体偏移', isError: false);
      return;
    }

    final plan = AudioMixerKeyframesStrip.planBatchKeyframeOffset(
      <MixerKeyframeSample>[
        for (final kf in clip.keyframes)
          MixerKeyframeSample(
            localTime: kf.localTime,
            valueDb: kf.valueDb,
            interpolation: kf.interpolation,
          ),
      ],
      deltaDb: deltaDb,
    );
    if (!plan.hasNetChange) {
      _setFeedback('关键帧已达增益边界，无净变化，未写入撤销栈', isError: false);
      return;
    }

    final ops = <doc.EditOperation>[
      for (final kf in plan.shifted)
        doc.SetGainKeyframe(
          clip.id,
          kf.localTime,
          kf.valueDb,
          interpolation: kf.interpolation,
        ),
    ];
    final sign = deltaDb >= 0 ? '+' : '';
    final label = '关键帧整体偏移 $sign${deltaDb.toStringAsFixed(1)} dB';
    final clampNotice = plan.clampedCount > 0
        ? '（其中 ${plan.clampedCount} 枚已触及边界 ${AudioMixerKeyframesStrip.minGainDb.toStringAsFixed(0)}..+${AudioMixerKeyframesStrip.maxGainDb.toStringAsFixed(0)} dB 并被钳制）'
        : '';
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops, label: label),
      okMessage: '已对 ${plan.shifted.length} 枚关键帧应用$label（1 步可撤销）$clampNotice',
      idPrefix: deltaDb >= 0 ? 'a37-offset-plus' : 'a37-offset-minus',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  _AudioClipEntry? _guardExplicitAudioClipForBatchEnvelope(
    _ResolvedMixerTarget target,
    String actionName,
  ) {
    if (target.ambiguousSelection) {
      _setFeedback(
        'AMBIGUOUS_AUDIO_SELECTION：当前多选了 ${target.selectedAudioClipIds.length} 条音频片段，请先单选 1 条音频片段后再$actionName，未写入文档',
        isError: true,
      );
      return null;
    }
    final clip = target.clip;
    if (clip == null || target.selectedAudioClipIds.isEmpty) {
      _setFeedback(
        '请先选中目标音频片段后再执行$actionName，未写入文档',
        isError: true,
      );
      return null;
    }
    if (clip.trackLocked || clip.manualGainLocked) {
      _setFeedback(
        'FIELD_LOCKED：目标音频轨或片段增益字段已锁定，拒绝$actionName',
        isError: true,
      );
      return null;
    }
    if (clip.keyframes.isEmpty) {
      _setFeedback('当前音频片段暂无音量关键帧，无需$actionName', isError: false);
      return null;
    }
    return clip;
  }

  List<MixerKeyframeSample> _samplesOf(_AudioClipEntry clip) => <MixerKeyframeSample>[
        for (final kf in clip.keyframes)
          MixerKeyframeSample(
            localTime: kf.localTime,
            valueDb: kf.valueDb,
            interpolation: kf.interpolation,
          ),
      ];

  void _applyBatchKeyframeInterpolation(
    _ResolvedMixerTarget target, {
    required String interpolation,
  }) {
    final modeLabel = interpolation == 'hold' ? '保持' : '线性';
    final clip = _guardExplicitAudioClipForBatchEnvelope(
      target,
      '全部设为$modeLabel',
    );
    if (clip == null) return;
    final plan = AudioMixerKeyframesStrip.planBatchKeyframeInterpolation(
      _samplesOf(clip),
      interpolation: interpolation,
    );
    if (!plan.hasNetChange) {
      _setFeedback('全部关键帧均已为$modeLabel模式，无需重复修改', isError: false);
      return;
    }
    final ops = <doc.EditOperation>[
      for (final kf in plan.updated)
        doc.SetGainKeyframe(
          clip.id,
          kf.localTime,
          kf.valueDb,
          interpolation: kf.interpolation,
        ),
    ];
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops, label: '关键帧全部设为$modeLabel'),
      okMessage: '已将 ${plan.updated.length} 枚关键帧设为$modeLabel（1 步可撤销）',
      idPrefix: interpolation == 'hold' ? 'a39-interp-hold' : 'a39-interp-linear',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  void _applyBatchKeyframeZeroReset(_ResolvedMixerTarget target) {
    final clip = _guardExplicitAudioClipForBatchEnvelope(
      target,
      '全部归零 0 dB',
    );
    if (clip == null) return;
    final plan = AudioMixerKeyframesStrip.planBatchKeyframeZeroReset(
      _samplesOf(clip),
    );
    if (!plan.hasNetChange) {
      _setFeedback('全部关键帧增益均已为 0.0 dB，无需重复归零', isError: false);
      return;
    }
    final ops = <doc.EditOperation>[
      for (final kf in plan.updated)
        doc.SetGainKeyframe(
          clip.id,
          kf.localTime,
          kf.valueDb,
          interpolation: kf.interpolation,
        ),
    ];
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops, label: '关键帧全部归零 0 dB'),
      okMessage: '已将 ${plan.updated.length} 枚关键帧重置为 0.0 dB（1 步可撤销）',
      idPrefix: 'a39-reset-0db',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  void _applyBatchKeyframeClear(_ResolvedMixerTarget target) {
    final clip = _guardExplicitAudioClipForBatchEnvelope(
      target,
      '清空全部关键帧',
    );
    if (clip == null) return;
    final plan = AudioMixerKeyframesStrip.planBatchKeyframeClear(
      _samplesOf(clip),
    );
    if (!plan.hasNetChange) {
      _setFeedback('当前音频片段暂无音量关键帧，无需清空', isError: false);
      return;
    }
    final ops = <doc.EditOperation>[
      for (final localTime in plan.localTimes)
        doc.RemoveGainKeyframe(clip.id, localTime),
    ];
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops, label: '清空全部音量关键帧'),
      okMessage: '已清空 ${plan.localTimes.length} 枚音量关键帧（1 步可撤销）',
      idPrefix: 'a39-clear-all',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AudioWorkbenchStrings.of(context);
    final palette = EditingBayPalette.of(context);
    final document = widget.controller.nleDocument;
    final tracks = _readTracks(document);
    final visibleTracks = _applyTrackFilter(tracks);
    final audioClips = _readAudioClips(document);
    final target = _resolveTarget(audioClips);
    final selectedClip = target.clip;

    final audioTrackCount = tracks.where((t) => t.kind == 'audio').length;
    final mutedAudioCount =
        tracks.where((t) => t.kind == 'audio' && t.muted).length;
    final soloAudioCount =
        tracks.where((t) => t.kind == 'audio' && t.solo).length;
    final visualCaptionCount = tracks.length - audioTrackCount;

    final statusSummary = target.ambiguousSelection
        ? '音频轨 M$mutedAudioCount/S$soloAudioCount · 多选歧义 (${target.selectedAudioClipIds.length})'
        : selectedClip == null
            ? '音频轨 M$mutedAudioCount/S$soloAudioCount · 无音频片段'
            : '音频轨 M$mutedAudioCount/S$soloAudioCount · ${selectedClip.label} · ${selectedClip.keyframes.length} 关键帧';

    final deterministicSummary =
        AudioMixerKeyframesStrip.buildDeterministicMixerSummary(
      audioTrackCount: audioTrackCount,
      mutedAudioTrackCount: mutedAudioCount,
      soloAudioTrackCount: soloAudioCount,
      visualCaptionTrackCount: visualCaptionCount,
      activeFilterLabel: _filterLabel(_trackFilter, i18n),
      targetClipLabel: selectedClip?.label,
      ambiguousSelection: target.ambiguousSelection,
      staticGainDb: target.ambiguousSelection ? null : selectedClip?.staticGainDb,
      keyframeCount: target.ambiguousSelection
          ? 0
          : (selectedClip?.keyframes.length ?? 0),
    );

    return Material(
      key: AudioMixerKeyframesStrip.stripKey,
      color: Color(palette.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(palette.hairline)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '多轨混音与音量关键帧',
                style: TextStyle(
                  color: Color(palette.textPrimary),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Directionality(
                key: const Key('a41-mixer-technical-ltr'),
                textDirection: TextDirection.ltr,
                child: _badge(
                key: AudioMixerKeyframesStrip.statusBadgeKey,
                label: statusSummary,
                colorToken: target.ambiguousSelection
                    ? palette.statusWarn
                    : palette.statusInfo,
                liveRegion: true,
              ),
              ),
              _touchButton(
                key: AudioMixerKeyframesStrip.copySummaryKey,
                label: i18n.copyMixSummary,
                onPressed: () => _copyMixerSummary(deterministicSummary),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.textPrimary),
              ),
              if (_copiedSummary)
                _badge(
                  key: AudioMixerKeyframesStrip.copiedBadgeKey,
                  label: i18n.copiedMixSummary,
                  colorToken: palette.statusOk,
                  liveRegion: true,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '音频轨走 SetAudioTrackState / I-009 关键帧（1 步撤销）；'
            '视频/字幕轨静音独奏与轨道头使用同一命令，锁定轨道拒绝修改；'
            '本混音面板不改写 syncLock（可在专业时间线轨道头的「同步锁（SL）」切换）；导出默认不启用限幅器。',
            key: Key('audio-mixer-honesty-note'),
            style: TextStyle(
              color: Color(palette.textSecondary),
              fontSize: 12,
            ),
          ),
          if (_feedbackMessage != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Container(
              key: AudioMixerKeyframesStrip.feedbackBannerKey,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Color(palette.surfaceRaised),
                borderRadius:
                    BorderRadius.circular(EditingBayTokens.cardRadius),
                border: Border.all(
                  color: Color(
                    _feedbackIsError
                        ? palette.statusError
                        : palette.statusOk,
                  ),
                ),
              ),
              child: Text(
                i18n.localizeFeedback(_feedbackMessage!),
                style: TextStyle(
                  color: Color(
                    _feedbackIsError
                        ? palette.statusError
                        : palette.statusOk,
                  ),
                  fontSize: 12,
                ),
              ),
            ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '轨道混音（M 静音 / S 独奏）',
                style: TextStyle(
                  color: Color(palette.textPrimary),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final entry in <(_MixerTrackFilter, Key, String)>[
                (_MixerTrackFilter.all, AudioMixerKeyframesStrip.filterAllKey, i18n.filterAll),
                (
                  _MixerTrackFilter.audio,
                  AudioMixerKeyframesStrip.filterAudioKey,
                  i18n.filterAudio,
                ),
                (
                  _MixerTrackFilter.visual,
                  AudioMixerKeyframesStrip.filterVisualKey,
                  i18n.filterVisual,
                ),
              ])
                _touchButton(
                  key: entry.$2,
                  label: entry.$3,
                  onPressed: () {
                    setState(() {
                      _trackFilter = entry.$1;
                      _copiedSummary = false;
                    });
                  },
                  background: _trackFilter == entry.$1
                      ? Color(palette.accent)
                      : Color(palette.surfaceRaised),
                  foreground: _trackFilter == entry.$1
                      ? Color(palette.onAccent)
                      : Color(palette.textPrimary),
                  borderColor: _trackFilter == entry.$1
                      ? Color(palette.accent)
                      : Color(palette.hairline),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (visibleTracks.isEmpty)
            Semantics(
              liveRegion: true,
              child: Container(
              key: AudioMixerKeyframesStrip.filterEmptyKey,
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(palette.surfaceRaised),
                borderRadius:
                    BorderRadius.circular(EditingBayTokens.cardRadius),
                border: Border.all(
                  color: Color(palette.hairline),
                ),
              ),
              child: Text(
                i18n.emptyFilterState(_filterLabel(_trackFilter, i18n)),
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 12,
                ),
              ),
            ),
            )
          else
            for (final track in visibleTracks) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Color(palette.surfaceRaised),
                  borderRadius:
                      BorderRadius.circular(EditingBayTokens.cardRadius),
                  border: Border.all(
                    color: Color(palette.hairline),
                  ),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${track.name} · ${_kindLabel(track.kind)}',
                      style: TextStyle(
                        color: Color(palette.textPrimary),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (track.locked)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: Color(palette.statusWarn),
                          ),
                        ),
                        child: Text(
                          '已锁定',
                          style: TextStyle(
                            color: Color(palette.statusWarn),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    _touchButton(
                      key: AudioMixerKeyframesStrip.muteKey(track.id),
                      label: track.muted ? i18n.muteActive : i18n.muteIdle,
                      onPressed: () =>
                          _toggleTrackMuteSolo(track, toggleMute: true),
                      background: track.muted
                          ? Color(palette.statusWarn)
                          : Color(palette.surface),
                      foreground: track.muted
                          ? Color(palette.onAccent)
                          : Color(palette.textPrimary),
                      borderColor: track.muted
                          ? Color(palette.statusWarn)
                          : Color(palette.hairline),
                    ),
                    _touchButton(
                      key: AudioMixerKeyframesStrip.soloKey(track.id),
                      label: track.solo ? i18n.soloActive : i18n.soloIdle,
                      onPressed: () =>
                          _toggleTrackMuteSolo(track, toggleMute: false),
                      background: track.solo
                          ? Color(palette.accent)
                          : Color(palette.surface),
                      foreground: track.solo
                          ? Color(palette.onAccent)
                          : Color(palette.textPrimary),
                      borderColor: track.solo
                          ? Color(palette.accent)
                          : Color(palette.hairline),
                    ),
                  ],
                ),
              ),
            ],
          const SizedBox(height: 8),
          Text(
            '音频片段增益与 I-009 音量关键帧',
            style: TextStyle(
              color: Color(palette.textPrimary),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          if (selectedClip == null)
            Text(
              '当前时间线暂无音频片段，请先添加音频素材。',
              style: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 12,
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final clip in audioClips)
                  _touchButton(
                    key: AudioMixerKeyframesStrip.clipChipKey(clip.id),
                    label: '${clip.trackName} · ${clip.label}',
                    onPressed: () {
                      setState(() {
                        _selectedClipId = clip.id;
                        _copiedSummary = false;
                        _keyframeTime = _clampedQuantizedTime(
                          _keyframeTime,
                          clip.duration,
                        );
                      });
                    },
                    background: !target.ambiguousSelection &&
                            clip.id == selectedClip.id
                        ? Color(palette.accent)
                        : Color(palette.surfaceRaised),
                    foreground: !target.ambiguousSelection &&
                            clip.id == selectedClip.id
                        ? Color(palette.onAccent)
                        : Color(palette.textPrimary),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              target.ambiguousSelection
                  ? 'AMBIGUOUS_AUDIO_SELECTION：已多选 ${target.selectedAudioClipIds.length} 条音频片段，请单选或点击上方片段芯片指定目标。'
                  : '静态片段增益：${selectedClip.staticGainDb.toStringAsFixed(1)} dB（时长 ${_formatQSeconds(selectedClip.duration)}）',
              style: TextStyle(
                color: Color(
                  target.ambiguousSelection
                      ? palette.statusWarn
                      : palette.textSecondary,
                ),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in const [-6, 0, 3])
                  _touchButton(
                    key: AudioMixerKeyframesStrip.gainPresetKey(preset),
                    label: '${preset >= 0 ? '+' : ''}$preset dB',
                    onPressed: () =>
                        _applyStaticGain(target, preset.toDouble()),
                    background: Color(palette.surfaceRaised),
                    foreground: Color(palette.textPrimary),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final matchedKf = target.ambiguousSelection
                    ? null
                    : _findMatchedKeyframe(selectedClip);
                final prevKf = target.ambiguousSelection
                    ? null
                    : _findPrevKeyframe(selectedClip);
                final nextKf = target.ambiguousSelection
                    ? null
                    : _findNextKeyframe(selectedClip);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '关键帧编辑：时间 ${_formatQSeconds(_keyframeTime)} · 增益 ${_keyframeGainDb.toStringAsFixed(1)} dB · 插值 $_interpolation',
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 12,
                          ),
                        ),
                        _badge(
                          key: AudioMixerKeyframesStrip.keyframeMatchBadgeKey,
                          label: matchedKf != null
                              ? '已命中既有关键帧（保存将更新）'
                              : '新关键帧位置',
                          colorToken: matchedKf != null
                              ? palette.statusOk
                              : palette.statusInfo,
                          liveRegion: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _touchButton(
                          key: AudioMixerKeyframesStrip.prevKeyframeKey,
                          label: i18n.prevKeyframe,
                          onPressed: prevKf == null
                              ? null
                              : () => _jumpToKeyframe(target, prevKf),
                          background: Color(palette.surfaceRaised),
                          foreground: prevKf == null
                              ? Color(palette.textSecondary)
                              : Color(palette.textPrimary),
                        ),
                        _touchButton(
                          key: AudioMixerKeyframesStrip.nextKeyframeKey,
                          label: i18n.nextKeyframe,
                          onPressed: nextKf == null
                              ? null
                              : () => _jumpToKeyframe(target, nextKf),
                          background: Color(palette.surfaceRaised),
                          foreground: nextKf == null
                              ? Color(palette.textSecondary)
                              : Color(palette.textPrimary),
                        ),
                        _touchButton(
                          key: AudioMixerKeyframesStrip.snapToPlayheadKey,
                          label: i18n.alignPlayhead,
                          onPressed: () => _snapToPlayhead(target),
                          background: Color(palette.surfaceRaised),
                          foreground: Color(palette.textPrimary),
                        ),
                        _touchButton(
                          key: AudioMixerKeyframesStrip.resetGain0DbKey,
                          label: i18n.resetZeroDb,
                          onPressed: _resetGainToZeroDb,
                          background: Color(palette.surfaceRaised),
                          foreground: Color(palette.textPrimary),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _touchButton(
                  key: AudioMixerKeyframesStrip.timeStepMinusKey,
                  label: i18n.timeMinusHalfSec,
                  onPressed: () => _stepTime(-1, selectedClip.duration),
                  background: Color(palette.surfaceRaised),
                  foreground: Color(palette.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.timeStepPlusKey,
                  label: i18n.timePlusHalfSec,
                  onPressed: () => _stepTime(1, selectedClip.duration),
                  background: Color(palette.surfaceRaised),
                  foreground: Color(palette.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.gainStepMinusKey,
                  label: i18n.gainMinus3Db,
                  onPressed: () => _stepGain(-3.0),
                  background: Color(palette.surfaceRaised),
                  foreground: Color(palette.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.gainStepPlusKey,
                  label: i18n.gainPlus3Db,
                  onPressed: () => _stepGain(3.0),
                  background: Color(palette.surfaceRaised),
                  foreground: Color(palette.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.interpLinearKey,
                  label: i18n.interpLinearChip,
                  onPressed: () => setState(() {
                    _interpolation = 'linear';
                    _copiedSummary = false;
                  }),
                  background: _interpolation == 'linear'
                      ? Color(palette.accent)
                      : Color(palette.surfaceRaised),
                  foreground: _interpolation == 'linear'
                      ? Color(palette.onAccent)
                      : Color(palette.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.interpHoldKey,
                  label: i18n.interpHoldChip,
                  onPressed: () => setState(() {
                    _interpolation = 'hold';
                    _copiedSummary = false;
                  }),
                  background: _interpolation == 'hold'
                      ? Color(palette.accent)
                      : Color(palette.surfaceRaised),
                  foreground: _interpolation == 'hold'
                      ? Color(palette.onAccent)
                      : Color(palette.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _touchButton(
                  key: AudioMixerKeyframesStrip.addKeyframeKey,
                  label: i18n.addOrUpdateKeyframe,
                  onPressed: () => _addOrUpdateKeyframe(target),
                  background: Color(palette.accent),
                  foreground: Color(palette.onAccent),
                  borderColor: Color(palette.accent),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.removeKeyframeKey,
                  label: i18n.removeCurrentKeyframe,
                  onPressed: () => _removeKeyframe(target),
                  background: Color(palette.surfaceRaised),
                  foreground: Color(palette.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (selectedClip.keyframes.isEmpty)
              Text(
                '当前片段暂无音量关键帧。',
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 12,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < selectedClip.keyframes.length; i++)
                    Builder(
                      builder: (context) {
                        final kf = selectedClip.keyframes[i];
                        final isSelected = kf.localTime == _keyframeTime;
                        return KeyedSubtree(
                          key: AudioMixerKeyframesStrip.keyframeRowKey(i),
                          child: _touchButton(
                          key: AudioMixerKeyframesStrip.keyframeChipKey(i),
                          label:
                              '◆ ${_formatQSeconds(kf.localTime)} · ${kf.valueDb.toStringAsFixed(1)} dB (${kf.interpolation})',
                          onPressed: () {
                            setState(() {
                              _keyframeTime = kf.localTime;
                              _keyframeGainDb = kf.valueDb;
                              _interpolation = kf.interpolation;
                              _copiedSummary = false;
                            });
                          },
                          background: isSelected
                              ? Color(palette.accent)
                              : Color(palette.surfaceRaised),
                          foreground: isSelected
                              ? Color(palette.onAccent)
                              : Color(palette.textPrimary),
                        ),
                        );
                      },
                    ),
                ],
              ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchButton(
                key: AudioMixerKeyframesStrip.unmuteAllAudioKey,
                label: i18n.unmuteAll,
                onPressed: () => _batchResetAudioTracks(
                  tracks,
                  clearMute: true,
                  clearSolo: false,
                ),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.textPrimary),
              ),
              _touchButton(
                key: AudioMixerKeyframesStrip.clearAllSoloKey,
                label: i18n.unsoloAll,
                onPressed: () => _batchResetAudioTracks(
                  tracks,
                  clearMute: false,
                  clearSolo: true,
                ),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.textPrimary),
              ),
              _touchButton(
                key: AudioMixerKeyframesStrip.batchOffsetMinus3DbKey,
                label: i18n.shiftAllMinus3Db,
                onPressed: () => _applyBatchKeyframeOffset(
                  target,
                  deltaDb: -3.0,
                ),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.textPrimary),
              ),
              _touchButton(
                key: AudioMixerKeyframesStrip.batchOffsetPlus3DbKey,
                label: i18n.shiftAllPlus3Db,
                onPressed: () => _applyBatchKeyframeOffset(
                  target,
                  deltaDb: 3.0,
                ),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchButton(
                key: AudioMixerKeyframesStrip.batchInterpLinearKey,
                label: i18n.allLinear,
                onPressed: () => _applyBatchKeyframeInterpolation(
                  target,
                  interpolation: 'linear',
                ),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.textPrimary),
              ),
              _touchButton(
                key: AudioMixerKeyframesStrip.batchInterpHoldKey,
                label: i18n.allHold,
                onPressed: () => _applyBatchKeyframeInterpolation(
                  target,
                  interpolation: 'hold',
                ),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.textPrimary),
              ),
              _touchButton(
                key: AudioMixerKeyframesStrip.batchResetZeroDbKey,
                label: i18n.allZeroDb,
                onPressed: () => _applyBatchKeyframeZeroReset(target),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.textPrimary),
              ),
              _touchButton(
                key: AudioMixerKeyframesStrip.batchClearAllKey,
                label: i18n.clearAllKeyframes,
                onPressed: () => _applyBatchKeyframeClear(target),
                background: Color(palette.surfaceRaised),
                foreground: Color(palette.statusError),
                borderColor: Color(palette.statusError),
              ),
            ],
          ),
        ],
          ),
        ),
      ),
    );
  }
}
