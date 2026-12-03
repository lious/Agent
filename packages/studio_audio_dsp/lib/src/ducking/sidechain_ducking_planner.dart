/// Deterministic sidechain ducking envelope and FFmpeg 7.1.5 filter-
/// graph compiler. Web-safe: no dart:io.
library;

import 'auto_ducking_spec.dart';
import 'ducking_envelope_segment.dart';
import 'ducking_speech_region.dart';
import 'ducking_units.dart';

/// Compiled auto-ducking plan: a continuous envelope covering the
/// music bed plus two deterministic FFmpeg 7.1.5 filter graphs.
final class SidechainDuckingPlan {
  SidechainDuckingPlan({
    required this.spec,
    required this.musicDurationSec,
    required this.speechRegions,
    required this.mergedSpeechRegions,
    required this.envelope,
    required this.sidechainFilterGraph,
    required this.volumeFilterGraph,
    required this.sidechainMixFilterGraph,
  }) {
    requireFinite(musicDurationSec, 'musicDurationSec');
    requireNonEmpty(sidechainFilterGraph, 'sidechainFilterGraph');
    requireNonEmpty(volumeFilterGraph, 'volumeFilterGraph');
    requireNonEmpty(sidechainMixFilterGraph, 'sidechainMixFilterGraph');
    if (envelope.isEmpty) {
      throw ArgumentError.value(envelope, 'envelope', 'must not be empty');
    }
  }

  static const schemaVersion = '1';
  static const kind = 'sidechain-ducking-plan';

  static const jsonKeys = <String>[
    'schemaVersion',
    'kind',
    'spec',
    'musicDurationSec',
    'speechRegions',
    'mergedSpeechRegions',
    'envelope',
    'sidechainFilterGraph',
    'volumeFilterGraph',
    'sidechainMixFilterGraph',
  ];

  final AutoDuckingSpec spec;
  final double musicDurationSec;

  /// Validated input regions, sorted by start then end (unmerged).
  final List<DuckingSpeechRegion> speechRegions;

  /// Input regions after overlap / sub-hold-gap merges.
  final List<DuckingSpeechRegion> mergedSpeechRegions;

  /// Continuous envelope covering `[0, musicDurationSec]`.
  final List<DuckingEnvelopeSegment> envelope;

  /// Dual-input graph that writes ducked music to the `[ducked]` pad.
  /// Input 0 is the music bed, input 1 is the speech sidechain.
  final String sidechainFilterGraph;

  /// Single-input `volume` automation graph (`eval=frame`) that follows
  /// [envelope] with piecewise-linear dB interpolation.
  final String volumeFilterGraph;

  /// Dual-input graph that ducks the music bed and mixes it with the
  /// (high-pass-split) speech track onto `[out]`.
  final String sidechainMixFilterGraph;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'kind': kind,
    'spec': spec.toJson(),
    'musicDurationSec': musicDurationSec,
    'speechRegions': [for (final region in speechRegions) region.toJson()],
    'mergedSpeechRegions': [
      for (final region in mergedSpeechRegions) region.toJson(),
    ],
    'envelope': [for (final segment in envelope) segment.toJson()],
    'sidechainFilterGraph': sidechainFilterGraph,
    'volumeFilterGraph': volumeFilterGraph,
    'sidechainMixFilterGraph': sidechainMixFilterGraph,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static SidechainDuckingPlan fromJson(Map<String, Object?> json) {
    final schema = requireJsonStringArg(json, 'schemaVersion');
    if (schema != schemaVersion) {
      throw ArgumentError.value(schema, 'schemaVersion', 'unsupported schema');
    }
    final kindValue = requireJsonStringArg(json, 'kind');
    if (kindValue != kind) {
      throw ArgumentError.value(kindValue, 'kind', 'unsupported plan kind');
    }
    return SidechainDuckingPlan(
      spec: AutoDuckingSpec.fromJson(requireJsonMapArg(json, 'spec')),
      musicDurationSec: requireJsonFiniteArg(json, 'musicDurationSec'),
      speechRegions: _regionsFromJson(json, 'speechRegions'),
      mergedSpeechRegions: _regionsFromJson(json, 'mergedSpeechRegions'),
      envelope: [
        for (final item in requireJsonListArg(json, 'envelope'))
          DuckingEnvelopeSegment.fromJson(_asObjectMap(item, 'envelope[]')),
      ],
      sidechainFilterGraph: requireJsonStringArg(json, 'sidechainFilterGraph'),
      volumeFilterGraph: requireJsonStringArg(json, 'volumeFilterGraph'),
      sidechainMixFilterGraph: requireJsonStringArg(
        json,
        'sidechainMixFilterGraph',
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SidechainDuckingPlan &&
        other.spec == spec &&
        other.musicDurationSec == musicDurationSec &&
        _listEquals(other.speechRegions, speechRegions) &&
        _listEquals(other.mergedSpeechRegions, mergedSpeechRegions) &&
        _listEquals(other.envelope, envelope) &&
        other.sidechainFilterGraph == sidechainFilterGraph &&
        other.volumeFilterGraph == volumeFilterGraph &&
        other.sidechainMixFilterGraph == sidechainMixFilterGraph;
  }

  @override
  int get hashCode => Object.hash(
    spec,
    musicDurationSec,
    Object.hashAll(speechRegions),
    Object.hashAll(mergedSpeechRegions),
    Object.hashAll(envelope),
    sidechainFilterGraph,
    volumeFilterGraph,
    sidechainMixFilterGraph,
  );
}

/// Plans a continuous ducking envelope from speech activity windows
/// and compiles FFmpeg 7.1.5 `sidechaincompress` / `volume` graphs.
///
/// The planner is deterministic, never mutates its inputs, and never
/// imports dart:io.
final class SidechainDuckingPlanner {
  const SidechainDuckingPlanner();

  /// Validate [speechRegions], merge overlaps and sub-hold gaps, build
  /// a continuous envelope over [musicDurationSec], and compile both
  /// FFmpeg filter graphs from [spec].
  SidechainDuckingPlan plan({
    required AutoDuckingSpec spec,
    required double musicDurationSec,
    required List<DuckingSpeechRegion> speechRegions,
  }) {
    _validateDuration(musicDurationSec);
    final sorted = sortSpeechRegions(speechRegions, musicDurationSec);
    final merged = mergeSpeechRegions(
      sorted,
      musicDurationSec: musicDurationSec,
      holdSec: spec.holdSec,
    );
    final envelope = buildEnvelope(
      spec: spec,
      musicDurationSec: musicDurationSec,
      mergedRegions: merged,
    );
    return SidechainDuckingPlan(
      spec: spec,
      musicDurationSec: musicDurationSec,
      speechRegions: List<DuckingSpeechRegion>.unmodifiable(sorted),
      mergedSpeechRegions: List<DuckingSpeechRegion>.unmodifiable(merged),
      envelope: List<DuckingEnvelopeSegment>.unmodifiable(envelope),
      sidechainFilterGraph: compileSidechainFilterGraph(
        spec,
        musicDurationSec: musicDurationSec,
      ),
      volumeFilterGraph: compileVolumeFilterGraph(envelope),
      sidechainMixFilterGraph: compileSidechainMixFilterGraph(
        spec,
        musicDurationSec: musicDurationSec,
      ),
    );
  }

  /// Sort a copy of [regions] by start then end after validating each
  /// interval against [musicDurationSec].
  List<DuckingSpeechRegion> sortSpeechRegions(
    List<DuckingSpeechRegion> regions,
    double musicDurationSec,
  ) {
    _validateDuration(musicDurationSec);
    for (final region in regions) {
      region.validateAgainstDuration(musicDurationSec);
    }
    final sorted = List<DuckingSpeechRegion>.from(regions)
      ..sort((a, b) {
        final byStart = a.startSec.compareTo(b.startSec);
        if (byStart != 0) return byStart;
        return a.endSec.compareTo(b.endSec);
      });
    return sorted;
  }

  /// Merge overlapping regions and regions whose gap is strictly less
  /// than [holdSec]. A gap equal to [holdSec] is *not* merged.
  List<DuckingSpeechRegion> mergeSpeechRegions(
    List<DuckingSpeechRegion> sortedRegions, {
    required double musicDurationSec,
    required double holdSec,
  }) {
    _validateDuration(musicDurationSec);
    requireFinite(holdSec, 'holdSec');
    if (holdSec < 0) {
      throw ArgumentError.value(holdSec, 'holdSec', 'must be >= 0');
    }
    if (sortedRegions.isEmpty) return const <DuckingSpeechRegion>[];
    final merged = <DuckingSpeechRegion>[];
    var current = sortedRegions.first;
    for (var i = 1; i < sortedRegions.length; i++) {
      final next = sortedRegions[i];
      final gap = next.startSec - current.endSec;
      if (gap < holdSec) {
        current = DuckingSpeechRegion(
          startSec: current.startSec,
          endSec: next.endSec > current.endSec ? next.endSec : current.endSec,
        );
      } else {
        merged.add(current);
        current = next;
      }
    }
    merged.add(current);
    return merged;
  }

  /// Build a continuous envelope covering `[0, musicDurationSec]`.
  ///
  /// For each merged region `[s, e]` the music gain attacks from 0 dB
  /// (or the in-flight gain, if a previous release is still open) to
  /// [AutoDuckingSpec.targetGainDb] over [AutoDuckingSpec.attackMs],
  /// holds through `e + holdMs`, and releases back to 0 dB over
  /// [AutoDuckingSpec.releaseMs]. Adjacent segment endpoints share
  /// time and gain. Regions that start during a previous release
  /// re-attack from the current interpolated gain with no jump.
  List<DuckingEnvelopeSegment> buildEnvelope({
    required AutoDuckingSpec spec,
    required double musicDurationSec,
    required List<DuckingSpeechRegion> mergedRegions,
  }) {
    _validateDuration(musicDurationSec);
    final duckDb = spec.targetGainDb;
    final attackSec = spec.attackSec;
    final holdSec = spec.holdSec;
    final releaseSec = spec.releaseSec;
    final segments = <DuckingEnvelopeSegment>[];

    var cursor = 0.0;
    var gain = 0.0;

    void addSegment(
      DuckingEnvelopePhase phase,
      double start,
      double end,
      double startGain,
      double endGain,
    ) {
      if (end <= start + duckingTimeEpsilonSec) return;
      segments.add(
        DuckingEnvelopeSegment(
          phase: phase,
          startSec: start,
          endSec: end,
          startGainDb: startGain,
          endGainDb: endGain,
        ),
      );
    }

    for (var i = 0; i < mergedRegions.length; i++) {
      final region = mergedRegions[i];
      region.validateAgainstDuration(musicDurationSec);
      final nextStart = i + 1 < mergedRegions.length
          ? mergedRegions[i + 1].startSec
          : musicDurationSec + releaseSec + 1;
      final attackStart = region.startSec;
      final holdEnd = _min(musicDurationSec, region.endSec + holdSec);
      final releaseEnd = _min(musicDurationSec, holdEnd + releaseSec);

      if (attackStart > cursor + duckingTimeEpsilonSec) {
        if (gain.abs() > duckingGainEpsilonDb) {
          addSegment(
            DuckingEnvelopePhase.release,
            cursor,
            attackStart,
            gain,
            0.0,
          );
        } else {
          addSegment(DuckingEnvelopePhase.idle, cursor, attackStart, 0.0, 0.0);
        }
        cursor = attackStart;
        gain = 0.0;
      } else if (attackStart > cursor) {
        cursor = attackStart;
      }

      final rawAttackEnd = attackStart + attackSec;
      final attackEnd = _min(rawAttackEnd, _min(holdEnd, nextStart));
      if (attackEnd > cursor + duckingTimeEpsilonSec) {
        final endGain = _interpolate(
          start: cursor,
          end: rawAttackEnd,
          startValue: gain,
          endValue: duckDb,
          time: attackEnd,
        );
        addSegment(
          DuckingEnvelopePhase.attack,
          cursor,
          attackEnd,
          gain,
          endGain,
        );
        cursor = attackEnd;
        gain = endGain;
      }

      final cappedHoldEnd = _min(holdEnd, nextStart);
      if (cappedHoldEnd > cursor + duckingTimeEpsilonSec) {
        addSegment(
          DuckingEnvelopePhase.hold,
          cursor,
          cappedHoldEnd,
          gain,
          gain,
        );
        cursor = cappedHoldEnd;
      }

      final cappedReleaseEnd = _min(releaseEnd, nextStart);
      if (cappedReleaseEnd > cursor + duckingTimeEpsilonSec) {
        final endGain = _interpolate(
          start: holdEnd,
          end: holdEnd + releaseSec,
          startValue: gain,
          endValue: 0.0,
          time: cappedReleaseEnd,
        );
        addSegment(
          DuckingEnvelopePhase.release,
          cursor,
          cappedReleaseEnd,
          gain,
          endGain,
        );
        cursor = cappedReleaseEnd;
        gain = endGain;
      }
    }

    if (cursor < musicDurationSec - duckingTimeEpsilonSec) {
      if (gain.abs() <= duckingGainEpsilonDb) {
        addSegment(
          DuckingEnvelopePhase.idle,
          cursor,
          musicDurationSec,
          0.0,
          0.0,
        );
      } else {
        // A clipped release at the bed end is represented by the last
        // segment already; any leftover span keeps the residual gain
        // so the envelope stays continuous and covers the full bed.
        addSegment(
          DuckingEnvelopePhase.release,
          cursor,
          musicDurationSec,
          gain,
          gain,
        );
      }
    }

    if (segments.isEmpty) {
      addSegment(DuckingEnvelopePhase.idle, 0.0, musicDurationSec, 0.0, 0.0);
    } else {
      final first = segments.first;
      if (first.startSec > duckingTimeEpsilonSec) {
        segments.insert(
          0,
          DuckingEnvelopeSegment(
            phase: DuckingEnvelopePhase.idle,
            startSec: 0.0,
            endSec: first.startSec,
            startGainDb: 0.0,
            endGainDb: first.startGainDb,
          ),
        );
      } else if (first.startSec != 0.0) {
        segments[0] = DuckingEnvelopeSegment(
          phase: first.phase,
          startSec: 0.0,
          endSec: first.endSec,
          startGainDb: first.startGainDb,
          endGainDb: first.endGainDb,
        );
      }
      final last = segments.last;
      if (last.endSec < musicDurationSec - duckingTimeEpsilonSec) {
        segments.add(
          DuckingEnvelopeSegment(
            phase: DuckingEnvelopePhase.idle,
            startSec: last.endSec,
            endSec: musicDurationSec,
            startGainDb: last.endGainDb,
            endGainDb: last.endGainDb.abs() <= duckingGainEpsilonDb
                ? 0.0
                : last.endGainDb,
          ),
        );
      } else if ((last.endSec - musicDurationSec).abs() <=
              duckingTimeEpsilonSec &&
          last.endSec != musicDurationSec) {
        segments[segments.length - 1] = DuckingEnvelopeSegment(
          phase: last.phase,
          startSec: last.startSec,
          endSec: musicDurationSec,
          startGainDb: last.startGainDb,
          endGainDb: last.endGainDb,
        );
      }
    }

    _assertContinuous(segments, musicDurationSec);
    return segments;
  }

  /// Dual-input FFmpeg 7.1.5 graph writing ducked music to `[ducked]`.
  ///
  /// When [AutoDuckingSpec.sidechainHighPassHz] is set, the sidechain
  /// is high-passed before detection. When [musicDurationSec] is
  /// provided, both inputs are padded by one second and the compressor
  /// output is trimmed back to the bed length. This flushes the
  /// FFmpeg 7.1.5 `sidechaincompress` FIFO, which otherwise drops a
  /// trailing tail (observed as a short WAV).
  String compileSidechainFilterGraph(
    AutoDuckingSpec spec, {
    double? musicDurationSec,
  }) {
    if (musicDurationSec != null) {
      _validateDuration(musicDurationSec);
    }
    final compress = _compileSidechainCompress(spec);
    final highPass = spec.sidechainHighPassHz;
    final trim = _durationLockTail(musicDurationSec, 'ducked');
    if (highPass == null) {
      if (trim == null) {
        return '[0:a][1:a]$compress[ducked]';
      }
      return '[0:a]${_padFilter()}[main];'
          '[1:a]${_padFilter()}[sc];'
          '[main][sc]$compress[tmp];'
          '[tmp]$trim';
    }
    final highPassFilter = 'highpass=f=${formatFilterNumber(highPass)}';
    if (trim == null) {
      return '[1:a]$highPassFilter[sc];[0:a][sc]$compress[ducked]';
    }
    return '[1:a]$highPassFilter,${_padFilter()}[sc];'
        '[0:a]${_padFilter()}[main];'
        '[main][sc]$compress[tmp];'
        '[tmp]$trim';
  }

  /// Dual-input FFmpeg 7.1.5 graph that ducks the music bed and mixes
  /// it with the speech track onto `[out]`. The sidechain is split so
  /// the high-pass (when present) is used only for detection.
  String compileSidechainMixFilterGraph(
    AutoDuckingSpec spec, {
    double? musicDurationSec,
  }) {
    if (musicDurationSec != null) {
      _validateDuration(musicDurationSec);
    }
    final compress = _compileSidechainCompress(spec);
    final highPass = spec.sidechainHighPassHz;
    final highPassFilter = highPass == null
        ? null
        : 'highpass=f=${formatFilterNumber(highPass)}';
    final trimDucked = _durationLockTail(musicDurationSec, 'ducked');
    final trimOut = _durationLockTail(musicDurationSec, 'out');
    if (trimDucked == null) {
      final sidechainPrep = highPassFilter == null
          ? '[1:a]asplit=2[sc][vox]'
          : '[1:a]$highPassFilter,asplit=2[sc][vox]';
      return '$sidechainPrep;'
          '[0:a][sc]$compress[ducked];'
          '[ducked][vox]amix=inputs=2:duration=longest:normalize=0[out]';
    }
    final sidechainPrep = highPassFilter == null
        ? '[1:a]asplit=2[scraw][voxraw]'
        : '[1:a]$highPassFilter,asplit=2[scraw][voxraw]';
    final voiceTrim = _durationLockTail(musicDurationSec, 'vox')!;
    return '$sidechainPrep;'
        '[scraw]${_padFilter()}[sc];'
        '[0:a]${_padFilter()}[main];'
        '[main][sc]$compress[dtmp];'
        '[dtmp]$trimDucked;'
        '[voxraw]$voiceTrim;'
        '[ducked][vox]amix=inputs=2:duration=longest:normalize=0[mixed];'
        '[mixed]$trimOut';
  }

  /// Single-input `volume` automation graph following [envelope].
  ///
  /// Piecewise-linear interpolation is performed in dB and converted
  /// to a linear amplitude with `pow(10, gainDb/20)`. Commas inside
  /// the expression are escaped as `\,` so the graph is legal both as
  /// `-af` and inside a filter complex.
  String compileVolumeFilterGraph(List<DuckingEnvelopeSegment> envelope) {
    if (envelope.isEmpty) {
      throw ArgumentError.value(envelope, 'envelope', 'must not be empty');
    }
    var expr = _volumeExpr(envelope.last);
    for (var i = envelope.length - 2; i >= 0; i--) {
      final end = formatFilterNumber(envelope[i].endSec);
      expr = 'if(lt(t\\,$end)\\,${_volumeExpr(envelope[i])}\\,$expr)';
    }
    return 'volume=$expr:eval=frame';
  }

  String _compileSidechainCompress(AutoDuckingSpec spec) {
    return 'sidechaincompress='
        'threshold=${formatFilterNumber(spec.thresholdLinear)}:'
        'ratio=${formatFilterNumber(spec.ratio)}:'
        'attack=${formatFilterNumber(spec.attackMs)}:'
        'release=${formatFilterNumber(spec.releaseMs)}:'
        'makeup=1.0:'
        'knee=${formatFilterNumber(spec.kneeLinear)}:'
        'detection=rms:'
        'link=average';
  }
}

String _padFilter() => 'apad=pad_dur=1.0';

/// Trim a padded compressor (or mix) output back to [musicDurationSec].
/// Returns a fragment ending in `[padName]`, or `null` when no lock is
/// requested.
String? _durationLockTail(double? musicDurationSec, String padName) {
  if (musicDurationSec == null) return null;
  return 'atrim=start=0:end=${formatFilterNumber(musicDurationSec)},'
      'asetpts=PTS-STARTPTS[$padName]';
}

void _validateDuration(double musicDurationSec) {
  requireFinite(musicDurationSec, 'musicDurationSec');
  if (musicDurationSec <= 0 || musicDurationSec > duckingMusicDurationSecMax) {
    throw ArgumentError.value(
      musicDurationSec,
      'musicDurationSec',
      'must be in (0, $duckingMusicDurationSecMax]',
    );
  }
}

double _min(double a, double b) => a < b ? a : b;

double _interpolate({
  required double start,
  required double end,
  required double startValue,
  required double endValue,
  required double time,
}) {
  if (time <= start) return startValue;
  if (time >= end) return endValue;
  final span = end - start;
  if (span <= duckingTimeEpsilonSec) return endValue;
  final t = (time - start) / span;
  return startValue + (endValue - startValue) * t;
}

String _volumeExpr(DuckingEnvelopeSegment segment) {
  if ((segment.endGainDb - segment.startGainDb).abs() <= duckingGainEpsilonDb) {
    if (segment.startGainDb.abs() <= duckingGainEpsilonDb) {
      return '1.0';
    }
    return 'pow(10\\,${formatFilterNumber(segment.startGainDb)}/20)';
  }
  final t0 = formatFilterNumber(segment.startSec);
  final dt = formatFilterNumber(segment.durationSec);
  final g0 = formatFilterNumber(segment.startGainDb);
  final g1 = formatFilterNumber(segment.endGainDb);
  return 'pow(10\\,($g0+($g1-$g0)*(t-$t0)/$dt)/20)';
}

void _assertContinuous(
  List<DuckingEnvelopeSegment> segments,
  double musicDurationSec,
) {
  if (segments.isEmpty) {
    throw StateError('envelope is empty');
  }
  if (segments.first.startSec > duckingTimeEpsilonSec) {
    throw StateError('envelope does not start at 0');
  }
  if ((segments.last.endSec - musicDurationSec).abs() > duckingTimeEpsilonSec) {
    throw StateError('envelope does not end at musicDurationSec');
  }
  for (var i = 1; i < segments.length; i++) {
    final prev = segments[i - 1];
    final next = segments[i];
    if ((next.startSec - prev.endSec).abs() > duckingTimeEpsilonSec) {
      throw StateError(
        'envelope time gap between ${prev.endSec} and ${next.startSec}',
      );
    }
    if ((next.startGainDb - prev.endGainDb).abs() > 1e-4) {
      throw StateError(
        'envelope gain jump between ${prev.endGainDb} and ${next.startGainDb}',
      );
    }
  }
}

List<DuckingSpeechRegion> _regionsFromJson(
  Map<String, Object?> json,
  String key,
) {
  return [
    for (final item in requireJsonListArg(json, key))
      DuckingSpeechRegion.fromJson(_asObjectMap(item, '$key[]')),
  ];
}

Map<String, Object?> _asObjectMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
