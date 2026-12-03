/// Deterministic multi-track round-trip stress scenario generator and runner.
/// Web-safe: this library does not import the dart IO library.
library;

import '../formats/canonical_json.dart';
import '../model/time.dart';
import '../model/timeline.dart';
import 'interchange_roundtrip_profile.dart';
import 'roundtrip_diff_auditor.dart';
import 'roundtrip_snapshot.dart';

/// Immutable configuration for a deterministic stress scenario.
final class RoundtripStressConfig {
  RoundtripStressConfig({
    List<InterchangeRoundtripFormat> formats = const [
      InterchangeRoundtripFormat.fcpxml,
      InterchangeRoundtripFormat.otio,
      InterchangeRoundtripFormat.edl,
    ],
    this.clipCount = 120,
    this.videoTrackCount = 3,
    this.audioTrackCount = 2,
    this.captionTrackCount = 1,
    this.frameRate = FrameRate.film23976,
    this.markerCount = 24,
    this.subtitleCount = 30,
    this.speedClipPermille = 200,
    this.speedRampCount = 6,
    this.nestedReferenceCount = 8,
    this.seed = 1,
    this.maxFrameDriftFrames =
        InterchangeRoundtripProfile.defaultMaxFrameDriftFrames,
    this.timelineId = 'stress-timeline',
    this.timelineName = 'Roundtrip Stress',
    this.width = 1920,
    this.height = 1080,
  }) : formats = List.unmodifiable(_copyFormats(formats)) {
    if (formats.isEmpty) {
      throw ArgumentError('formats must not be empty');
    }
    if (clipCount < 1) {
      throw ArgumentError.value(clipCount, 'clipCount', 'must be >= 1');
    }
    if (videoTrackCount < 1) {
      throw ArgumentError.value(
        videoTrackCount,
        'videoTrackCount',
        'must be >= 1',
      );
    }
    if (audioTrackCount < 0 || captionTrackCount < 0) {
      throw ArgumentError('track counts must be >= 0');
    }
    if (markerCount < 0 || subtitleCount < 0 || nestedReferenceCount < 0) {
      throw ArgumentError('item counts must be >= 0');
    }
    if (speedClipPermille < 0 || speedClipPermille > 1000) {
      throw ArgumentError.value(
        speedClipPermille,
        'speedClipPermille',
        'must be in 0..1000',
      );
    }
    if (speedRampCount < 0) {
      throw ArgumentError.value(
        speedRampCount,
        'speedRampCount',
        'must be >= 0',
      );
    }
    if (maxFrameDriftFrames < 0) {
      throw ArgumentError.value(
        maxFrameDriftFrames,
        'maxFrameDriftFrames',
        'must be >= 0',
      );
    }
    if (subtitleCount > 0 && captionTrackCount < 1) {
      throw ArgumentError('subtitleCount > 0 requires captionTrackCount >= 1');
    }
    if (nestedReferenceCount > clipCount) {
      throw ArgumentError('nestedReferenceCount must be <= clipCount');
    }
  }

  final List<InterchangeRoundtripFormat> formats;
  final int clipCount;
  final int videoTrackCount;
  final int audioTrackCount;
  final int captionTrackCount;
  final FrameRate frameRate;
  final int markerCount;
  final int subtitleCount;
  final int speedClipPermille;
  final int speedRampCount;
  final int nestedReferenceCount;
  final int seed;
  final int maxFrameDriftFrames;
  final String timelineId;
  final String timelineName;
  final int? width;
  final int? height;

  int get speedClipCount {
    final raw = (clipCount * speedClipPermille + 500) ~/ 1000;
    if (raw < 0) {
      return 0;
    }
    return raw > clipCount ? clipCount : raw;
  }

  Map<String, Object?> toJson() => {
    'formats': [for (final format in formats) format.name],
    'clipCount': clipCount,
    'videoTrackCount': videoTrackCount,
    'audioTrackCount': audioTrackCount,
    'captionTrackCount': captionTrackCount,
    'frameRate': frameRate.toJson(),
    'markerCount': markerCount,
    'subtitleCount': subtitleCount,
    'speedClipPermille': speedClipPermille,
    'speedRampCount': speedRampCount,
    'nestedReferenceCount': nestedReferenceCount,
    'seed': seed,
    'maxFrameDriftFrames': maxFrameDriftFrames,
    'timelineId': timelineId,
    'timelineName': timelineName,
    if (width != null) 'width': width,
    if (height != null) 'height': height,
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory RoundtripStressConfig.fromJson(Map<String, Object?> json) {
    final rawFormats = json['formats'] as List<Object?>? ?? const [];
    if (rawFormats.isEmpty) {
      throw FormatException('stress config formats must not be empty');
    }
    return RoundtripStressConfig(
      formats: [
        for (final item in rawFormats)
          InterchangeRoundtripFormat.values.byName(item! as String),
      ],
      clipCount: _asInt(json['clipCount'], 'clipCount'),
      videoTrackCount: _asInt(json['videoTrackCount'], 'videoTrackCount'),
      audioTrackCount: _asInt(json['audioTrackCount'], 'audioTrackCount'),
      captionTrackCount: _asInt(json['captionTrackCount'], 'captionTrackCount'),
      frameRate: FrameRate.fromJson(
        Map<String, Object?>.from(json['frameRate']! as Map),
      ),
      markerCount: _asInt(json['markerCount'], 'markerCount'),
      subtitleCount: _asInt(json['subtitleCount'], 'subtitleCount'),
      speedClipPermille: _asInt(json['speedClipPermille'], 'speedClipPermille'),
      speedRampCount: json['speedRampCount'] == null
          ? 6
          : _asInt(json['speedRampCount'], 'speedRampCount'),
      nestedReferenceCount: _asInt(
        json['nestedReferenceCount'],
        'nestedReferenceCount',
      ),
      seed: _asInt(json['seed'], 'seed'),
      maxFrameDriftFrames: _asInt(
        json['maxFrameDriftFrames'],
        'maxFrameDriftFrames',
      ),
      timelineId: json['timelineId'] as String? ?? 'stress-timeline',
      timelineName: json['timelineName'] as String? ?? 'Roundtrip Stress',
      width: json['width'] as int?,
      height: json['height'] as int?,
    );
  }

  InterchangeRoundtripProfile profileFor(InterchangeRoundtripFormat format) {
    return InterchangeRoundtripProfile.forFormat(
      format,
      maxFrameDriftFrames: maxFrameDriftFrames,
    );
  }
}

/// A generated, deterministic stress timeline (audit snapshot + package model).
final class RoundtripStressScenario {
  const RoundtripStressScenario({required this.config, required this.snapshot});

  final RoundtripStressConfig config;
  final RoundtripTimelineSnapshot snapshot;

  InterchangeTimeline get timeline => snapshot.toTimeline();

  factory RoundtripStressScenario.generate(RoundtripStressConfig config) {
    return RoundtripStressScenario(
      config: config,
      snapshot: _generateSnapshot(config),
    );
  }

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'snapshot': snapshot.toJson(),
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory RoundtripStressScenario.fromJson(Map<String, Object?> json) {
    return RoundtripStressScenario(
      config: RoundtripStressConfig.fromJson(
        Map<String, Object?>.from(json['config']! as Map),
      ),
      snapshot: RoundtripTimelineSnapshot.fromJson(
        Map<String, Object?>.from(json['snapshot']! as Map),
      ),
    );
  }
}

/// Aggregated reports for every format in a stress configuration.
final class RoundtripStressSuiteReport {
  RoundtripStressSuiteReport({
    required this.config,
    List<RoundtripAuditReport> reports = const [],
  }) : reports = List.unmodifiable(reports);

  final RoundtripStressConfig config;
  final List<RoundtripAuditReport> reports;

  int get passedCount => reports.where((report) => report.passed).length;

  int get failedCount => reports.length - passedCount;

  bool get passed => reports.isNotEmpty && failedCount == 0;

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'passed': passed,
    'passedCount': passedCount,
    'failedCount': failedCount,
    'reports': [for (final report in reports) report.toJson()],
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory RoundtripStressSuiteReport.fromJson(Map<String, Object?> json) {
    final rawReports = json['reports'] as List<Object?>? ?? const [];
    return RoundtripStressSuiteReport(
      config: RoundtripStressConfig.fromJson(
        Map<String, Object?>.from(json['config']! as Map),
      ),
      reports: [
        for (final item in rawReports)
          RoundtripAuditReport.fromJson(
            Map<String, Object?>.from(item! as Map),
          ),
      ],
    );
  }
}

/// Generates deterministic stress timelines and runs real codec round-trips.
final class RoundtripStressRunner {
  const RoundtripStressRunner({this.auditor = const RoundtripDiffAuditor()});

  final RoundtripDiffAuditor auditor;

  /// Run a single-format stress audit (uses the first format in [config.formats]).
  RoundtripAuditReport run(RoundtripStressConfig config) {
    if (config.formats.isEmpty) {
      throw ArgumentError('formats must not be empty');
    }
    final scenario = RoundtripStressScenario.generate(config);
    return _runFormat(scenario, config.formats.first);
  }

  /// Run every format in [config.formats] against the same generated scenario.
  RoundtripStressSuiteReport runSuite(RoundtripStressConfig config) {
    final scenario = RoundtripStressScenario.generate(config);
    return runScenario(scenario);
  }

  /// Audit an already generated scenario against each configured format.
  RoundtripStressSuiteReport runScenario(RoundtripStressScenario scenario) {
    final reports = [
      for (final format in scenario.config.formats)
        _runFormat(scenario, format),
    ];
    return RoundtripStressSuiteReport(
      config: scenario.config,
      reports: reports,
    );
  }

  RoundtripAuditReport _runFormat(
    RoundtripStressScenario scenario,
    InterchangeRoundtripFormat format,
  ) {
    final profile = scenario.config.profileFor(format);
    return auditor.auditSnapshotRoundtrip(
      snapshot: scenario.snapshot,
      profile: profile,
    );
  }
}

RoundtripTimelineSnapshot _generateSnapshot(RoundtripStressConfig config) {
  final rng = _Lcg(config.seed);
  final rate = config.frameRate;
  InterchangeTime frames(int count) => InterchangeTime.fromFrames(count, rate);

  final videoTracks = [
    for (var i = 0; i < config.videoTrackCount; i++)
      _TrackAcc(id: 'v${i + 1}', name: 'V${i + 1}', kind: TrackKind.video),
  ];
  final audioTracks = [
    for (var i = 0; i < config.audioTrackCount; i++)
      _TrackAcc(id: 'a${i + 1}', name: 'A${i + 1}', kind: TrackKind.audio),
  ];
  final captionTracks = [
    for (var i = 0; i < config.captionTrackCount; i++)
      _TrackAcc(
        id: 'cc${i + 1}',
        name: 'Captions ${i + 1}',
        kind: TrackKind.caption,
      ),
  ];

  final avTracks = [...videoTracks, ...audioTracks];
  final clips = <RoundtripClipSnapshot>[];
  final cursors = <String, int>{for (final track in avTracks) track.id: 0};

  for (var i = 0; i < config.clipCount; i++) {
    final track = avTracks[i % avTracks.length];
    final durationFrames = 12 + rng.nextInt(13); // 12..24
    final gap = rng.nextInt(5); // 0..4 frames
    final overlap =
        track.kind == TrackKind.video && track.id != videoTracks.first.id
        ? rng.nextInt(9) // 0..8 frame overlap on secondary video tracks
        : 0;
    var start = cursors[track.id]! + gap - overlap;
    if (start < 0) {
      start = 0;
    }
    final sourceIn = rng.nextInt(48);
    final clip = RoundtripClipSnapshot(
      id: _padded('c', i + 1, 3),
      name: 'Clip ${i + 1}',
      trackId: track.id,
      timelineStart: frames(start),
      duration: frames(durationFrames),
      sourceIn: frames(sourceIn),
      sourceOut: frames(sourceIn + durationFrames),
      mediaId: 'asset-${((i % 24) + 1).toString().padLeft(2, '0')}',
      mediaName: 'REEL${((i % 24) + 1).toString().padLeft(2, '0')}',
    );
    // Speed and nested refs are assigned after all clips exist so the
    // selection is independent of track layout.
    track.clips.add(clip);
    clips.add(clip);
    cursors[track.id] = start + durationFrames;
  }

  final speedCount = config.speedClipCount;
  final rampCount = config.speedRampCount > speedCount
      ? speedCount
      : config.speedRampCount;
  final chosen = _pickUniqueIndices(rng, clips.length, speedCount);
  final speeds = <InterchangeTime>[
    InterchangeTime.rational(1, 2),
    InterchangeTime.rational(2, 1),
    InterchangeTime.rational(4, 3),
    InterchangeTime.rational(3, 2),
  ];
  for (var i = 0; i < chosen.length; i++) {
    final index = chosen[i];
    final original = clips[index];
    final speed = speeds[i % speeds.length];
    final ramp = i < rampCount
        ? [
            RoundtripSpeedKeyframe(
              time: InterchangeTime.zero,
              speed: InterchangeTime.rational(1, 1),
            ),
            RoundtripSpeedKeyframe(
              time: InterchangeTime.fromFrames(
                original.duration.toFrames(rate) ~/ 2,
                rate,
              ),
              speed: speed,
            ),
          ]
        : const <RoundtripSpeedKeyframe>[];
    final sourceFrames =
        original.sourceOut.toFrames(rate) - original.sourceIn.toFrames(rate);
    final scaledSource = ramp.isEmpty
        ? (sourceFrames * speed.numerator + speed.denominator ~/ 2) ~/
              speed.denominator
        : sourceFrames;
    final updated = RoundtripClipSnapshot(
      id: original.id,
      name: original.name,
      trackId: original.trackId,
      timelineStart: original.timelineStart,
      duration: original.duration,
      sourceIn: original.sourceIn,
      sourceOut:
          original.sourceIn + frames(scaledSource < 1 ? 1 : scaledSource),
      speed: ramp.isEmpty ? speed : InterchangeTime.rational(1, 1),
      speedRamp: ramp,
      mediaId: original.mediaId,
      mediaName: original.mediaName,
    );
    clips[index] = updated;
    _replaceClip(avTracks, updated);
  }

  final nestIndices = _pickUniqueIndices(
    rng,
    clips.length,
    config.nestedReferenceCount,
  );
  final nested = <RoundtripNestedRef>[];
  for (var i = 0; i < nestIndices.length; i++) {
    final original = clips[nestIndices[i]];
    final sequenceId = 'seq-${(i + 1).toString().padLeft(3, '0')}';
    final updated = RoundtripClipSnapshot(
      id: original.id,
      name: original.name,
      trackId: original.trackId,
      timelineStart: original.timelineStart,
      duration: original.duration,
      sourceIn: original.sourceIn,
      sourceOut: original.sourceOut,
      speed: original.speed,
      speedRamp: original.speedRamp,
      nestedSequenceId: sequenceId,
      nestedSequenceName: 'Nested ${i + 1}',
      mediaId: original.mediaId,
      mediaName: original.mediaName,
      metadata: original.metadata,
    );
    clips[nestIndices[i]] = updated;
    _replaceClip(avTracks, updated);
    nested.add(
      RoundtripNestedRef(
        id: 'nest-${updated.id}',
        clipId: updated.id,
        trackId: updated.trackId,
        sequenceId: sequenceId,
        sequenceName: 'Nested ${i + 1}',
      ),
    );
  }
  nested.sort((a, b) => a.id.compareTo(b.id));

  var extentFrames = 0;
  for (final track in avTracks) {
    for (final clip in track.clips) {
      final end = clip.timelineEnd.toFrames(rate);
      if (end > extentFrames) {
        extentFrames = end;
      }
    }
  }
  if (extentFrames < 1) {
    extentFrames = 1;
  }

  final markers = <RoundtripMarkerSnapshot>[];
  for (var i = 0; i < config.markerCount; i++) {
    final frame =
        (extentFrames * i) ~/
        (config.markerCount == 1 ? 1 : config.markerCount);
    final track = avTracks[i % avTracks.length];
    markers.add(
      RoundtripMarkerSnapshot(
        id: _padded('mk', i + 1, 3),
        time: frames(frame.clamp(0, extentFrames)),
        name: 'Marker ${i + 1}',
        duration: frames(1),
        color: i.isEven ? 'RED' : 'GREEN',
        comment: 'seed=${config.seed};i=${i + 1}',
        trackId: track.id,
      ),
    );
  }

  final subtitles = <RoundtripSubtitleSnapshot>[];
  if (captionTracks.isNotEmpty) {
    for (var i = 0; i < config.subtitleCount; i++) {
      final track = captionTracks[i % captionTracks.length];
      final durationFrames = 12 + rng.nextInt(13);
      final start =
          (extentFrames * i) ~/
          (config.subtitleCount == 0 ? 1 : config.subtitleCount);
      final cue = RoundtripSubtitleSnapshot(
        id: _padded('sub', i + 1, 3),
        trackId: track.id,
        text: 'Cue ${i + 1}',
        timelineStart: frames(start),
        duration: frames(durationFrames),
        style: i.isEven ? 'default' : 'italic',
      );
      subtitles.add(cue);
      track.clips.add(
        RoundtripClipSnapshot(
          id: cue.id,
          name: cue.text,
          trackId: cue.trackId,
          timelineStart: cue.timelineStart,
          duration: cue.duration,
          sourceIn: InterchangeTime.zero,
          sourceOut: cue.duration,
          metadata: {
            RoundtripMetadataKey.subtitleText: cue.text,
            if (cue.style != null)
              RoundtripMetadataKey.subtitleStyle: cue.style!,
          },
        ),
      );
    }
  }

  final tracks = <RoundtripTrackSnapshot>[
    for (final track in [...videoTracks, ...audioTracks, ...captionTracks])
      RoundtripTrackSnapshot(
        id: track.id,
        name: track.name,
        kind: track.kind,
        clips: track.clips,
      ),
  ];

  return RoundtripTimelineSnapshot(
    id: config.timelineId,
    name: config.timelineName,
    frameRate: rate,
    tracks: tracks,
    markers: markers,
    subtitles: subtitles,
    nestedReferences: nested,
    startTimecode: InterchangeTime.zero,
    duration: frames(extentFrames),
    width: config.width,
    height: config.height,
  );
}

void _replaceClip(List<_TrackAcc> tracks, RoundtripClipSnapshot updated) {
  for (final track in tracks) {
    final index = track.clips.indexWhere((clip) => clip.id == updated.id);
    if (index >= 0) {
      track.clips[index] = updated;
      return;
    }
  }
}

List<int> _pickUniqueIndices(_Lcg rng, int length, int count) {
  if (count <= 0 || length <= 0) {
    return const [];
  }
  final take = count > length ? length : count;
  final pool = [for (var i = 0; i < length; i++) i];
  for (var i = 0; i < take; i++) {
    final swap = i + rng.nextInt(pool.length - i);
    final tmp = pool[i];
    pool[i] = pool[swap];
    pool[swap] = tmp;
  }
  final chosen = pool.sublist(0, take)..sort();
  return chosen;
}

String _padded(String prefix, int value, int width) {
  return '$prefix${value.toString().padLeft(width, '0')}';
}

List<InterchangeRoundtripFormat> _copyFormats(
  List<InterchangeRoundtripFormat> formats,
) {
  if (formats.isEmpty) {
    throw ArgumentError('formats must not be empty');
  }
  return [...formats];
}

int _asInt(Object? value, String field) {
  if (value is int) {
    return value;
  }
  if (value is num && value.round() == value) {
    return value.toInt();
  }
  throw FormatException('$field must be an integer');
}

/// Deterministic 32-bit numerical-recipes LCG.
final class _Lcg {
  _Lcg(int seed) : _state = seed & 0xFFFFFFFF;

  int _state;

  int next() {
    _state = (_state * 1664525 + 1013904223) & 0xFFFFFFFF;
    return _state;
  }

  int nextInt(int max) {
    if (max <= 0) {
      throw ArgumentError.value(max, 'max', 'must be >= 1');
    }
    return next() % max;
  }
}

final class _TrackAcc {
  _TrackAcc({required this.id, required this.name, required this.kind});

  final String id;
  final String name;
  final TrackKind kind;
  final List<RoundtripClipSnapshot> clips = [];
}
