/// Deterministic speed-ramp / freeze / reverse retime planner and
/// FFmpeg 7.1.5 filter-graph compiler. Web-safe: no dart:io.
library;

import 'dart:math' as math;

import 'atempo_chain.dart';
import 'retime_frame_interp_mode.dart';
import 'retime_json.dart';
import 'retime_segments.dart';
import 'speed_ramp_curve.dart';

/// Implicit sample rate used only when [SpeedRampRetimeSpec.keepAudioPitch]
/// is false (`asetrate` / `aresample`). Pitch-preserving graphs do not
/// depend on this constant.
const int defaultRetimeAudioSampleRate = 48000;

/// Validated input for [SpeedRampRetimePlanner].
final class SpeedRampRetimeSpec {
  SpeedRampRetimeSpec({
    required int sourceDurationUs,
    required double sourceFps,
    required double targetFps,
    required this.curve,
    this.interpMode = RetimeFrameInterpMode.nearest,
    this.keepAudioPitch = true,
    List<FreezeFrameSegment> freezeSegments = const [],
    List<ReverseSegment> reverseSegments = const [],
  }) : sourceDurationUs = _validateDuration(sourceDurationUs),
       sourceFps = _validateFps(sourceFps, 'sourceFps'),
       targetFps = _validateFps(targetFps, 'targetFps'),
       freezeSegments = unmodifiableList(freezeSegments),
       reverseSegments = unmodifiableList(reverseSegments) {
    _validateAgainstSource(
      this.sourceDurationUs,
      this.freezeSegments,
      this.reverseSegments,
    );
  }

  factory SpeedRampRetimeSpec.seconds({
    required double sourceDurationSec,
    required double sourceFps,
    required double targetFps,
    required SpeedRampCurve curve,
    RetimeFrameInterpMode interpMode = RetimeFrameInterpMode.nearest,
    bool keepAudioPitch = true,
    List<FreezeFrameSegment> freezeSegments = const [],
    List<ReverseSegment> reverseSegments = const [],
  }) {
    requireFinite(sourceDurationSec, 'sourceDurationSec');
    if (sourceDurationSec <= 0) {
      throw ArgumentError.value(
        sourceDurationSec,
        'sourceDurationSec',
        'must be > 0',
      );
    }
    return SpeedRampRetimeSpec(
      sourceDurationUs: secToUs(sourceDurationSec),
      sourceFps: sourceFps,
      targetFps: targetFps,
      curve: curve,
      interpMode: interpMode,
      keepAudioPitch: keepAudioPitch,
      freezeSegments: freezeSegments,
      reverseSegments: reverseSegments,
    );
  }

  static const jsonKeys = <String>[
    'sourceDurationUs',
    'sourceFps',
    'targetFps',
    'keepAudioPitch',
    'interpMode',
    'curve',
    'freezeSegments',
    'reverseSegments',
  ];

  final int sourceDurationUs;
  final double sourceFps;
  final double targetFps;
  final SpeedRampCurve curve;
  final RetimeFrameInterpMode interpMode;
  final bool keepAudioPitch;
  final List<FreezeFrameSegment> freezeSegments;
  final List<ReverseSegment> reverseSegments;

  double get sourceDurationSec => usToSec(sourceDurationUs);

  int get freezeHoldDurationUs {
    var total = 0;
    for (final freeze in freezeSegments) {
      total += freeze.holdDurationUs;
    }
    return total;
  }

  /// Output duration contributed by the speed curve (excluding freezes).
  int get curveOutputDurationUs => curve.outputDurationUs(sourceDurationUs);

  /// Total planned output duration: curve integral plus freeze holds.
  int get outputDurationUs => curveOutputDurationUs + freezeHoldDurationUs;

  double get outputDurationSec => usToSec(outputDurationUs);

  double get averageSpeed => curve.averageSpeed(sourceDurationSec);

  bool get isConstantSpeed => curve.isConstantSpeed;

  static int _validateDuration(int value) {
    requirePositiveInt(value, 'sourceDurationUs');
    return value;
  }

  static double _validateFps(double value, String name) {
    requireInRange(value, name, 1.0, 240.0);
    return canonicalDouble(value, name);
  }

  static void _validateAgainstSource(
    int sourceDurationUs,
    List<FreezeFrameSegment> freezes,
    List<ReverseSegment> reverses,
  ) {
    for (var i = 0; i < freezes.length; i++) {
      final freeze = freezes[i];
      if (freeze.sourceTimeUs > sourceDurationUs) {
        throw ArgumentError.value(
          freeze.sourceTimeUs,
          'freezeSegments[$i].sourceTimeUs',
          'must be <= sourceDurationUs ($sourceDurationUs)',
        );
      }
    }

    final ordered = List<ReverseSegment>.from(reverses)
      ..sort((a, b) => a.sourceStartUs.compareTo(b.sourceStartUs));
    ReverseSegment? previous;
    for (var i = 0; i < ordered.length; i++) {
      final segment = ordered[i];
      if (segment.sourceEndUs > sourceDurationUs) {
        throw ArgumentError.value(
          segment.sourceEndUs,
          'reverseSegments.sourceEndUs',
          'must be <= sourceDurationUs ($sourceDurationUs)',
        );
      }
      if (previous != null && segment.sourceStartUs < previous.sourceEndUs) {
        throw ArgumentError.value(
          segment.sourceStartUs,
          'reverseSegments.sourceStartUs',
          'overlaps a previous reverse segment ending at '
              '${previous.sourceEndUs}',
        );
      }
      previous = segment;
    }
  }

  Map<String, Object?> toJson() => {
    'sourceDurationUs': sourceDurationUs,
    'sourceFps': sourceFps,
    'targetFps': targetFps,
    'keepAudioPitch': keepAudioPitch,
    'interpMode': interpMode.wireName,
    'curve': curve.toJson(),
    'freezeSegments': [for (final freeze in freezeSegments) freeze.toJson()],
    'reverseSegments': [
      for (final segment in reverseSegments) segment.toJson(),
    ],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SpeedRampRetimeSpec.fromJson(Map<String, Object?> json) {
    final rawFreezes = requireJsonList(json, 'freezeSegments');
    final rawReverses = requireJsonList(json, 'reverseSegments');
    return SpeedRampRetimeSpec(
      sourceDurationUs: requireJsonInt(json, 'sourceDurationUs'),
      sourceFps: requireJsonFinite(json, 'sourceFps'),
      targetFps: requireJsonFinite(json, 'targetFps'),
      keepAudioPitch: requireJsonBool(json, 'keepAudioPitch'),
      interpMode: RetimeFrameInterpMode.fromJson(json['interpMode']),
      curve: SpeedRampCurve.fromJson(requireJsonMap(json, 'curve')),
      freezeSegments: [
        for (var i = 0; i < rawFreezes.length; i++)
          FreezeFrameSegment.fromJson(
            asJsonMap(rawFreezes[i], 'freezeSegments[$i]'),
          ),
      ],
      reverseSegments: [
        for (var i = 0; i < rawReverses.length; i++)
          ReverseSegment.fromJson(
            asJsonMap(rawReverses[i], 'reverseSegments[$i]'),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SpeedRampRetimeSpec &&
      other.sourceDurationUs == sourceDurationUs &&
      other.sourceFps == sourceFps &&
      other.targetFps == targetFps &&
      other.curve == curve &&
      other.interpMode == interpMode &&
      other.keepAudioPitch == keepAudioPitch &&
      listEquals(other.freezeSegments, freezeSegments) &&
      listEquals(other.reverseSegments, reverseSegments);

  @override
  int get hashCode => Object.hash(
    sourceDurationUs,
    sourceFps,
    targetFps,
    curve,
    interpMode,
    keepAudioPitch,
    Object.hashAll(freezeSegments),
    Object.hashAll(reverseSegments),
  );
}

/// Compiled filter graphs, duration, and the monotonic segment / sample
/// tables produced by [SpeedRampRetimePlanner].
final class SpeedRampRetimePlan {
  SpeedRampRetimePlan({
    required this.spec,
    required this.videoFilterGraph,
    required this.audioFilterGraph,
    required this.outputDurationUs,
    required this.averageSpeed,
    required this.constantSpeed,
    required this.usesFilterComplex,
    required List<RetimePlanSegment> segments,
    required List<RetimeSample> samples,
  }) : segments = unmodifiableList(segments),
       samples = unmodifiableList(samples) {
    if (videoFilterGraph.isEmpty) {
      throw ArgumentError.value(
        videoFilterGraph,
        'videoFilterGraph',
        'must not be empty',
      );
    }
    if (audioFilterGraph.isEmpty) {
      throw ArgumentError.value(
        audioFilterGraph,
        'audioFilterGraph',
        'must not be empty',
      );
    }
    requirePositiveInt(outputDurationUs, 'outputDurationUs');
  }

  static const jsonKeys = <String>[
    'spec',
    'videoFilterGraph',
    'audioFilterGraph',
    'outputDurationUs',
    'averageSpeed',
    'constantSpeed',
    'usesFilterComplex',
    'segments',
    'samples',
  ];

  final SpeedRampRetimeSpec spec;
  final String videoFilterGraph;
  final String audioFilterGraph;
  final int outputDurationUs;
  final double averageSpeed;
  final bool constantSpeed;
  final bool usesFilterComplex;
  final List<RetimePlanSegment> segments;
  final List<RetimeSample> samples;

  double get outputDurationSec => usToSec(outputDurationUs);

  Map<String, Object?> toJson() => {
    'spec': spec.toJson(),
    'videoFilterGraph': videoFilterGraph,
    'audioFilterGraph': audioFilterGraph,
    'outputDurationUs': outputDurationUs,
    'averageSpeed': averageSpeed,
    'constantSpeed': constantSpeed,
    'usesFilterComplex': usesFilterComplex,
    'segments': [for (final segment in segments) segment.toJson()],
    'samples': [for (final sample in samples) sample.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SpeedRampRetimePlan.fromJson(Map<String, Object?> json) {
    final rawSegments = requireJsonList(json, 'segments');
    final rawSamples = requireJsonList(json, 'samples');
    return SpeedRampRetimePlan(
      spec: SpeedRampRetimeSpec.fromJson(requireJsonMap(json, 'spec')),
      videoFilterGraph: requireJsonString(json, 'videoFilterGraph'),
      audioFilterGraph: requireJsonString(json, 'audioFilterGraph'),
      outputDurationUs: requireJsonInt(json, 'outputDurationUs'),
      averageSpeed: requireJsonFinite(json, 'averageSpeed'),
      constantSpeed: requireJsonBool(json, 'constantSpeed'),
      usesFilterComplex: requireJsonBool(json, 'usesFilterComplex'),
      segments: [
        for (var i = 0; i < rawSegments.length; i++)
          RetimePlanSegment.fromJson(asJsonMap(rawSegments[i], 'segments[$i]')),
      ],
      samples: [
        for (var i = 0; i < rawSamples.length; i++)
          RetimeSample.fromJson(asJsonMap(rawSamples[i], 'samples[$i]')),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SpeedRampRetimePlan &&
      other.spec == spec &&
      other.videoFilterGraph == videoFilterGraph &&
      other.audioFilterGraph == audioFilterGraph &&
      other.outputDurationUs == outputDurationUs &&
      other.averageSpeed == averageSpeed &&
      other.constantSpeed == constantSpeed &&
      other.usesFilterComplex == usesFilterComplex &&
      listEquals(other.segments, segments) &&
      listEquals(other.samples, samples);

  @override
  int get hashCode => Object.hash(
    spec,
    videoFilterGraph,
    audioFilterGraph,
    outputDurationUs,
    averageSpeed,
    constantSpeed,
    usesFilterComplex,
    Object.hashAll(segments),
    Object.hashAll(samples),
  );
}

/// Compiles a [SpeedRampRetimeSpec] into deterministic FFmpeg 7.1.5
/// `-vf` / `-af` (or `-filter_complex`) graphs. Validation lives on
/// the spec and curve constructors; this planner never mutates the
/// input and never imports dart:io.
final class SpeedRampRetimePlanner {
  const SpeedRampRetimePlanner();

  SpeedRampRetimePlan compile(SpeedRampRetimeSpec spec) {
    final segments = _buildSegments(spec);
    if (segments.isEmpty) {
      throw StateError('retime planner produced no segments');
    }
    final outputDurationUs = segments.last.outputEndUs;
    final usesFilterComplex = !_canUseLinearChain(spec, segments);
    final video = usesFilterComplex
        ? _compileVideoFilterComplex(spec, segments)
        : _compileVideoLinear(spec, segments);
    final audio = usesFilterComplex
        ? _compileAudioFilterComplex(spec, segments)
        : _compileAudioLinear(spec, segments);
    final samples = _buildSamples(segments);
    return SpeedRampRetimePlan(
      spec: spec,
      videoFilterGraph: video,
      audioFilterGraph: audio,
      outputDurationUs: outputDurationUs,
      averageSpeed: spec.averageSpeed,
      constantSpeed: spec.isConstantSpeed,
      usesFilterComplex: usesFilterComplex,
      segments: segments,
      samples: samples,
    );
  }

  /// Convenience for a constant-rate clip with no freeze or reverse.
  SpeedRampRetimePlan compileConstant({
    required int sourceDurationUs,
    required double sourceFps,
    required double targetFps,
    required double speed,
    RetimeFrameInterpMode interpMode = RetimeFrameInterpMode.nearest,
    bool keepAudioPitch = true,
  }) {
    return compile(
      SpeedRampRetimeSpec(
        sourceDurationUs: sourceDurationUs,
        sourceFps: sourceFps,
        targetFps: targetFps,
        curve: SpeedRampCurve.constant(speed),
        interpMode: interpMode,
        keepAudioPitch: keepAudioPitch,
      ),
    );
  }
}

List<RetimePlanSegment> _buildSegments(SpeedRampRetimeSpec spec) {
  final sourceEnd = spec.sourceDurationUs;
  final reverses = List<ReverseSegment>.from(spec.reverseSegments)
    ..sort((a, b) => a.sourceStartUs.compareTo(b.sourceStartUs));

  final edges = <int>{0, sourceEnd};
  for (final reverse in reverses) {
    edges.add(reverse.sourceStartUs);
    edges.add(reverse.sourceEndUs);
  }
  final sortedEdges = edges.toList()..sort();

  final intervals = <({int start, int end, ReverseSegment? reverse})>[];
  for (var i = 0; i < sortedEdges.length - 1; i++) {
    final start = sortedEdges[i];
    final end = sortedEdges[i + 1];
    if (end <= start) continue;
    ReverseSegment? covering;
    for (final reverse in reverses) {
      if (reverse.sourceStartUs <= start && reverse.sourceEndUs >= end) {
        covering = reverse;
        break;
      }
    }
    intervals.add((start: start, end: end, reverse: covering));
  }

  final freezes = <(int, FreezeFrameSegment)>[
    for (var i = 0; i < spec.freezeSegments.length; i++)
      (i, spec.freezeSegments[i]),
  ];

  final segments = <RetimePlanSegment>[];
  var outputSec = 0.0;

  void emitPlay({
    required int sourceStartUs,
    required int sourceEndUs,
    required bool reversed,
    required bool reverseAudio,
  }) {
    if (sourceEndUs <= sourceStartUs) return;
    final durationSec =
        spec.curve.sourceToOutputTimeSec(usToSec(sourceEndUs)) -
        spec.curve.sourceToOutputTimeSec(usToSec(sourceStartUs));
    if (durationSec <= 0) {
      throw StateError(
        'non-positive play duration for $sourceStartUs..$sourceEndUs',
      );
    }
    final startUs = secToUs(outputSec);
    outputSec += durationSec;
    final endUs = secToUs(outputSec);
    if (endUs <= startUs) {
      throw StateError('rounded play segment has no output duration');
    }
    final speed = canonicalDouble(
      usToSec(sourceEndUs - sourceStartUs) / usToSec(endUs - startUs),
      'segment.speed',
    );
    segments.add(
      RetimePlanSegment(
        direction: reversed
            ? RetimePlayDirection.reverse
            : RetimePlayDirection.forward,
        sourceStartUs: sourceStartUs,
        sourceEndUs: sourceEndUs,
        outputStartUs: startUs,
        outputEndUs: endUs,
        speed: speed,
        reverseAudio: reverseAudio,
      ),
    );
  }

  void emitFreeze(FreezeFrameSegment freeze) {
    final startUs = secToUs(outputSec);
    outputSec += freeze.holdDurationSec;
    final endUs = secToUs(outputSec);
    if (endUs <= startUs) {
      throw StateError('rounded freeze segment has no output duration');
    }
    segments.add(
      RetimePlanSegment(
        direction: RetimePlayDirection.freeze,
        sourceStartUs: freeze.sourceTimeUs,
        sourceEndUs: freeze.sourceTimeUs,
        outputStartUs: startUs,
        outputEndUs: endUs,
        speed: 0.0,
        muteAudio: freeze.muteAudio,
      ),
    );
  }

  List<(int, FreezeFrameSegment)> freezesFor(int start, int end, bool isLast) {
    final local = <(int, FreezeFrameSegment)>[];
    for (final entry in freezes) {
      final time = entry.$2.sourceTimeUs;
      final inRange = time >= start && time < end;
      final atEnd = isLast && end == sourceEnd && time == sourceEnd;
      if (inRange || atEnd) local.add(entry);
    }
    return local;
  }

  for (var i = 0; i < intervals.length; i++) {
    final interval = intervals[i];
    final isLast = i == intervals.length - 1;
    final local = freezesFor(interval.start, interval.end, isLast);
    if (interval.reverse == null) {
      local.sort((a, b) {
        final cmp = a.$2.sourceTimeUs.compareTo(b.$2.sourceTimeUs);
        return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
      });
      var cursor = interval.start;
      for (final entry in local) {
        final freeze = entry.$2;
        if (freeze.sourceTimeUs > cursor) {
          emitPlay(
            sourceStartUs: cursor,
            sourceEndUs: freeze.sourceTimeUs,
            reversed: false,
            reverseAudio: false,
          );
          cursor = freeze.sourceTimeUs;
        }
        emitFreeze(freeze);
      }
      if (interval.end > cursor) {
        emitPlay(
          sourceStartUs: cursor,
          sourceEndUs: interval.end,
          reversed: false,
          reverseAudio: false,
        );
      }
    } else {
      local.sort((a, b) {
        final cmp = b.$2.sourceTimeUs.compareTo(a.$2.sourceTimeUs);
        return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
      });
      var cursor = interval.end;
      final reverseAudio = interval.reverse!.reverseAudio;
      for (final entry in local) {
        final freeze = entry.$2;
        if (freeze.sourceTimeUs < cursor) {
          emitPlay(
            sourceStartUs: freeze.sourceTimeUs,
            sourceEndUs: cursor,
            reversed: true,
            reverseAudio: reverseAudio,
          );
          cursor = freeze.sourceTimeUs;
        }
        emitFreeze(freeze);
      }
      if (cursor > interval.start) {
        emitPlay(
          sourceStartUs: interval.start,
          sourceEndUs: cursor,
          reversed: true,
          reverseAudio: reverseAudio,
        );
      }
    }
  }

  return segments;
}

bool _isLeadingFreeze(RetimePlanSegment segment, SpeedRampRetimeSpec spec) =>
    segment.direction == RetimePlayDirection.freeze &&
    segment.sourceStartUs == 0;

bool _isTrailingFreeze(RetimePlanSegment segment, SpeedRampRetimeSpec spec) =>
    segment.direction == RetimePlayDirection.freeze &&
    segment.sourceStartUs == spec.sourceDurationUs;

bool _canUseLinearChain(
  SpeedRampRetimeSpec spec,
  List<RetimePlanSegment> segments,
) {
  if (!spec.isConstantSpeed) return false;
  final play = segments
      .where((s) => s.direction != RetimePlayDirection.freeze)
      .toList();
  if (play.length != 1) return false;
  final only = play.single;
  if (only.sourceStartUs != 0 || only.sourceEndUs != spec.sourceDurationUs) {
    return false;
  }
  for (final segment in segments) {
    if (segment.direction != RetimePlayDirection.freeze) continue;
    if (!_isLeadingFreeze(segment, spec) && !_isTrailingFreeze(segment, spec)) {
      return false;
    }
  }
  return true;
}

String _joinFilters(Iterable<String> parts) =>
    parts.where((part) => part.isNotEmpty).join(',');

String _setptsFilter(double speed) =>
    'setpts=${formatFilterNumber(1.0 / speed)}*PTS';

String _compileVideoLinear(
  SpeedRampRetimeSpec spec,
  List<RetimePlanSegment> segments,
) {
  final play = segments.firstWhere(
    (s) => s.direction != RetimePlayDirection.freeze,
  );
  var leading = 0.0;
  var trailing = 0.0;
  for (final segment in segments) {
    if (_isLeadingFreeze(segment, spec)) {
      leading += usToSec(segment.outputDurationUs);
    } else if (_isTrailingFreeze(segment, spec)) {
      trailing += usToSec(segment.outputDurationUs);
    }
  }
  final parts = <String>[];
  if (play.direction == RetimePlayDirection.reverse) {
    parts.add('reverse');
    parts.add('setpts=PTS-STARTPTS');
  }
  parts.add(_setptsFilter(play.speed));
  if (leading > 0 || trailing > 0) {
    final args = <String>[];
    if (leading > 0) {
      args.add('start_mode=clone');
      args.add('start_duration=${formatFilterNumber(leading)}');
    }
    if (trailing > 0) {
      args.add('stop_mode=clone');
      args.add('stop_duration=${formatFilterNumber(trailing)}');
    }
    parts.add('tpad=${args.join(':')}');
  }
  parts.add(spec.interpMode.interpolateFilter(spec.targetFps));
  return _joinFilters(parts);
}

String _videoTrimFragment(RetimePlanSegment segment, double sourceFps) {
  if (segment.direction == RetimePlayDirection.freeze) {
    final frameSec = 1.0 / sourceFps;
    final start = usToSec(segment.sourceStartUs);
    final end = start + frameSec;
    final hold = usToSec(segment.outputDurationUs);
    final pad = math.max(0.0, hold - frameSec);
    return _joinFilters([
      'trim=start=${formatFilterNumber(start)}:end=${formatFilterNumber(end)}',
      'setpts=PTS-STARTPTS',
      'tpad=stop_mode=clone:stop_duration=${formatFilterNumber(pad)}',
    ]);
  }
  final start = usToSec(segment.sourceStartUs);
  final end = usToSec(segment.sourceEndUs);
  final parts = <String>[
    'trim=start=${formatFilterNumber(start)}:end=${formatFilterNumber(end)}',
    'setpts=PTS-STARTPTS',
  ];
  if (segment.direction == RetimePlayDirection.reverse) {
    parts.add('reverse');
    parts.add('setpts=PTS-STARTPTS');
  }
  parts.add(_setptsFilter(segment.speed));
  return _joinFilters(parts);
}

String _compileVideoFilterComplex(
  SpeedRampRetimeSpec spec,
  List<RetimePlanSegment> segments,
) {
  final n = segments.length;
  final labels = [for (var i = 0; i < n; i++) 'v$i'];
  final outputs = [for (var i = 0; i < n; i++) 'vo$i'];
  final buffer = StringBuffer('[0:v]split=$n');
  for (final label in labels) {
    buffer.write('[$label]');
  }
  buffer.write(';');
  for (var i = 0; i < n; i++) {
    buffer.write(
      '[${labels[i]}]${_videoTrimFragment(segments[i], spec.sourceFps)}'
      '[${outputs[i]}];',
    );
  }
  for (final label in outputs) {
    buffer.write('[$label]');
  }
  buffer.write('concat=n=$n:v=1:a=0');
  buffer.write(',${spec.interpMode.interpolateFilter(spec.targetFps)}');
  return buffer.toString();
}

String _speedAudioFilter({
  required double speed,
  required bool keepAudioPitch,
  required bool reverse,
}) {
  final parts = <String>[];
  if (reverse) {
    parts.add('areverse');
    parts.add('asetpts=PTS-STARTPTS');
  }
  if (keepAudioPitch) {
    parts.add(AtempoChain.compile(speed));
  } else if ((speed - 1.0).abs() >= 1e-12) {
    final rate = defaultRetimeAudioSampleRate;
    parts.add(
      'asetrate=${formatFilterNumber(rate * speed)},'
      'aresample=$rate',
    );
  } else {
    parts.add('anull');
  }
  return _joinFilters(parts);
}

String _compileAudioLinear(
  SpeedRampRetimeSpec spec,
  List<RetimePlanSegment> segments,
) {
  final play = segments.firstWhere(
    (s) => s.direction != RetimePlayDirection.freeze,
  );
  var leading = 0.0;
  var trailing = 0.0;
  for (final segment in segments) {
    if (_isLeadingFreeze(segment, spec)) {
      leading += usToSec(segment.outputDurationUs);
    } else if (_isTrailingFreeze(segment, spec)) {
      trailing += usToSec(segment.outputDurationUs);
    }
  }
  final parts = <String>[
    _speedAudioFilter(
      speed: play.speed,
      keepAudioPitch: spec.keepAudioPitch,
      reverse:
          play.direction == RetimePlayDirection.reverse && play.reverseAudio,
    ),
  ];
  if (leading > 0) {
    final delayMs = formatFilterNumber(leading * 1000.0);
    parts.add('adelay=delays=$delayMs:all=1');
  }
  if (trailing > 0) {
    parts.add('apad=pad_dur=${formatFilterNumber(trailing)}');
  }
  return _joinFilters(parts);
}

String _audioPlayFragment(RetimePlanSegment segment, SpeedRampRetimeSpec spec) {
  final start = usToSec(segment.sourceStartUs);
  final end = usToSec(segment.sourceEndUs);
  return _joinFilters([
    'atrim=start=${formatFilterNumber(start)}:end=${formatFilterNumber(end)}',
    'asetpts=PTS-STARTPTS',
    _speedAudioFilter(
      speed: segment.speed,
      keepAudioPitch: spec.keepAudioPitch,
      reverse:
          segment.direction == RetimePlayDirection.reverse &&
          segment.reverseAudio,
    ),
  ]);
}

String _audioFreezeFragment(RetimePlanSegment segment) {
  final hold = formatFilterNumber(usToSec(segment.outputDurationUs));
  final rate = defaultRetimeAudioSampleRate;
  if (segment.muteAudio) {
    return _joinFilters([
      'anullsrc=channel_layout=stereo:sample_rate=$rate:d=$hold',
      'asetpts=PTS-STARTPTS',
    ]);
  }
  final start = usToSec(segment.sourceStartUs);
  final slice = 0.02;
  final loops = math.max(
    0,
    (usToSec(segment.outputDurationUs) / slice).ceil() - 1,
  );
  return _joinFilters([
    'atrim=start=${formatFilterNumber(start)}:end=${formatFilterNumber(start + slice)}',
    'asetpts=PTS-STARTPTS',
    'aloop=loop=$loops:size=${(slice * rate).round()}',
  ]);
}

String _compileAudioFilterComplex(
  SpeedRampRetimeSpec spec,
  List<RetimePlanSegment> segments,
) {
  final playIndexes = <int>[];
  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    final isSilenceFreeze =
        segment.direction == RetimePlayDirection.freeze && segment.muteAudio;
    if (!isSilenceFreeze) playIndexes.add(i);
  }

  final buffer = StringBuffer();
  if (playIndexes.isNotEmpty) {
    if (playIndexes.length == 1) {
      buffer.write('[0:a]asplit=1[a${playIndexes.single}];');
    } else {
      buffer.write('[0:a]asplit=${playIndexes.length}');
      for (final index in playIndexes) {
        buffer.write('[a$index]');
      }
      buffer.write(';');
    }
  }

  final outputs = <String>[];
  for (var i = 0; i < segments.length; i++) {
    final label = 'ao$i';
    outputs.add(label);
    final segment = segments[i];
    if (segment.direction == RetimePlayDirection.freeze && segment.muteAudio) {
      buffer.write('${_audioFreezeFragment(segment)}[$label];');
    } else if (segment.direction == RetimePlayDirection.freeze) {
      buffer.write('[a$i]${_audioFreezeFragment(segment)}[$label];');
    } else {
      buffer.write('[a$i]${_audioPlayFragment(segment, spec)}[$label];');
    }
  }
  for (final label in outputs) {
    buffer.write('[$label]');
  }
  buffer.write('concat=n=${segments.length}:v=0:a=1');
  return buffer.toString();
}

List<RetimeSample> _buildSamples(List<RetimePlanSegment> segments) {
  final samples = <RetimeSample>[];
  void add(int sourceTimeUs, int outputTimeUs, double speed) {
    if (samples.isNotEmpty) {
      final last = samples.last;
      if (last.sourceTimeUs == sourceTimeUs &&
          last.outputTimeUs == outputTimeUs &&
          last.speed == speed) {
        return;
      }
      if (outputTimeUs < last.outputTimeUs) {
        throw StateError('sample table is not monotonic in output time');
      }
    }
    samples.add(
      RetimeSample(
        sourceTimeUs: sourceTimeUs,
        outputTimeUs: outputTimeUs,
        speed: speed,
      ),
    );
  }

  for (final segment in segments) {
    add(segment.sourceStartUs, segment.outputStartUs, segment.speed);
    add(segment.sourceEndUs, segment.outputEndUs, segment.speed);
  }
  return samples;
}
