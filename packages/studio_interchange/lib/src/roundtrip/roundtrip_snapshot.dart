/// Immutable audit snapshots for multi-track interchange timelines.
/// Web-safe: this library does not import the dart IO library.
library;

import '../formats/canonical_json.dart';
import '../model/time.dart';
import '../model/timeline.dart';

/// Metadata keys used to carry audit-only features through real codecs.
abstract final class RoundtripMetadataKey {
  static const nestedSequenceId = 'studio.nested_sequence_id';
  static const nestedSequenceName = 'studio.nested_sequence_name';
  static const speedRamp = 'studio.speed_ramp';
  static const subtitleText = 'studio.subtitle_text';
  static const subtitleStyle = 'studio.subtitle_style';
}

/// Kind of an audited timeline object.
enum RoundtripItemKind { clip, marker, subtitle, speed, nestedReference, track }

/// One constant or ramped speed keyframe, relative to the clip start.
final class RoundtripSpeedKeyframe {
  RoundtripSpeedKeyframe({required this.time, required this.speed}) {
    if (time.isNegative) {
      throw ArgumentError('speed keyframe time must be >= 0');
    }
    if (speed.denominator == 0 || speed.numerator == 0) {
      throw ArgumentError(
        'speed keyframe multiplier must be a non-zero rational',
      );
    }
  }

  final InterchangeTime time;
  final InterchangeTime speed;

  Map<String, Object?> toJson() => {
    'time': time.toFcpxml(),
    'speed': speed.toFcpxml(),
  };

  factory RoundtripSpeedKeyframe.fromJson(Map<String, Object?> json) {
    return RoundtripSpeedKeyframe(
      time: InterchangeTime.parseFcpxml(json['time']! as String),
      speed: InterchangeTime.parseFcpxml(json['speed']! as String),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RoundtripSpeedKeyframe &&
      other.time == time &&
      other.speed == speed;

  @override
  int get hashCode => Object.hash(time, speed);
}

/// Clip under audit, including optional constant speed, ramp, or nested ref.
final class RoundtripClipSnapshot {
  RoundtripClipSnapshot({
    required this.id,
    required this.name,
    required this.trackId,
    required this.timelineStart,
    required this.duration,
    required this.sourceIn,
    required this.sourceOut,
    InterchangeTime? speed,
    List<RoundtripSpeedKeyframe> speedRamp = const [],
    this.nestedSequenceId,
    this.nestedSequenceName,
    this.mediaId,
    this.mediaName,
    Map<String, String> metadata = const {},
  }) : speed = speed ?? InterchangeTime.rational(1, 1),
       speedRamp = List.unmodifiable(speedRamp),
       metadata = _sortedUnmodifiable(metadata) {
    if (id.isEmpty) {
      throw ArgumentError('clip id must not be empty');
    }
    if (trackId.isEmpty) {
      throw ArgumentError('clip trackId must not be empty');
    }
    if (duration.isNegative || sourceOut < sourceIn) {
      throw ArgumentError(
        'clip $id has a negative duration or inverted source',
      );
    }
  }

  final String id;
  final String name;
  final String trackId;
  final InterchangeTime timelineStart;
  final InterchangeTime duration;
  final InterchangeTime sourceIn;
  final InterchangeTime sourceOut;
  final InterchangeTime speed;
  final List<RoundtripSpeedKeyframe> speedRamp;
  final String? nestedSequenceId;
  final String? nestedSequenceName;
  final String? mediaId;
  final String? mediaName;
  final Map<String, String> metadata;

  InterchangeTime get timelineEnd => timelineStart + duration;

  bool get hasConstantSpeedChange =>
      speed != InterchangeTime.rational(1, 1) && speedRamp.isEmpty;

  bool get hasSpeedRamp => speedRamp.isNotEmpty;

  bool get isNestedReference =>
      nestedSequenceId != null && nestedSequenceId!.isNotEmpty;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'trackId': trackId,
    'timelineStart': timelineStart.toFcpxml(),
    'duration': duration.toFcpxml(),
    'sourceIn': sourceIn.toFcpxml(),
    'sourceOut': sourceOut.toFcpxml(),
    'speed': speed.toFcpxml(),
    if (speedRamp.isNotEmpty)
      'speedRamp': [for (final keyframe in speedRamp) keyframe.toJson()],
    if (nestedSequenceId != null) 'nestedSequenceId': nestedSequenceId,
    if (nestedSequenceName != null) 'nestedSequenceName': nestedSequenceName,
    if (mediaId != null) 'mediaId': mediaId,
    if (mediaName != null) 'mediaName': mediaName,
    if (metadata.isNotEmpty) 'metadata': Map<String, String>.from(metadata),
  };

  factory RoundtripClipSnapshot.fromJson(Map<String, Object?> json) {
    final rawRamp = json['speedRamp'] as List<Object?>? ?? const [];
    final rawMetadata = json['metadata'] as Map<String, Object?>? ?? const {};
    return RoundtripClipSnapshot(
      id: json['id']! as String,
      name: json['name']! as String,
      trackId: json['trackId']! as String,
      timelineStart: InterchangeTime.parseFcpxml(
        json['timelineStart']! as String,
      ),
      duration: InterchangeTime.parseFcpxml(json['duration']! as String),
      sourceIn: InterchangeTime.parseFcpxml(json['sourceIn']! as String),
      sourceOut: InterchangeTime.parseFcpxml(json['sourceOut']! as String),
      speed: json['speed'] == null
          ? null
          : InterchangeTime.parseFcpxml(json['speed']! as String),
      speedRamp: [
        for (final item in rawRamp)
          RoundtripSpeedKeyframe.fromJson(
            Map<String, Object?>.from(item! as Map),
          ),
      ],
      nestedSequenceId: json['nestedSequenceId'] as String?,
      nestedSequenceName: json['nestedSequenceName'] as String?,
      mediaId: json['mediaId'] as String?,
      mediaName: json['mediaName'] as String?,
      metadata: {
        for (final entry in rawMetadata.entries) entry.key: '${entry.value}',
      },
    );
  }
}

/// Marker under audit.
final class RoundtripMarkerSnapshot {
  RoundtripMarkerSnapshot({
    required this.id,
    required this.time,
    required this.name,
    this.duration,
    this.color,
    this.comment,
    this.trackId,
  }) {
    if (id.isEmpty) {
      throw ArgumentError('marker id must not be empty');
    }
  }

  final String id;
  final InterchangeTime time;
  final String name;
  final InterchangeTime? duration;
  final String? color;
  final String? comment;
  final String? trackId;

  InterchangeTime get end => time + (duration ?? InterchangeTime.zero);

  Map<String, Object?> toJson() => {
    'id': id,
    'time': time.toFcpxml(),
    'name': name,
    if (duration != null) 'duration': duration!.toFcpxml(),
    if (color != null) 'color': color,
    if (comment != null) 'comment': comment,
    if (trackId != null) 'trackId': trackId,
  };

  factory RoundtripMarkerSnapshot.fromJson(Map<String, Object?> json) {
    return RoundtripMarkerSnapshot(
      id: json['id']! as String,
      time: InterchangeTime.parseFcpxml(json['time']! as String),
      name: json['name']! as String,
      duration: _timeOrNull(json['duration']),
      color: json['color'] as String?,
      comment: json['comment'] as String?,
      trackId: json['trackId'] as String?,
    );
  }
}

/// Subtitle / caption cue under audit.
final class RoundtripSubtitleSnapshot {
  RoundtripSubtitleSnapshot({
    required this.id,
    required this.trackId,
    required this.text,
    required this.timelineStart,
    required this.duration,
    this.style,
  }) {
    if (id.isEmpty) {
      throw ArgumentError('subtitle id must not be empty');
    }
    if (trackId.isEmpty) {
      throw ArgumentError('subtitle trackId must not be empty');
    }
    if (duration.isNegative) {
      throw ArgumentError('subtitle $id has a negative duration');
    }
  }

  final String id;
  final String trackId;
  final String text;
  final InterchangeTime timelineStart;
  final InterchangeTime duration;
  final String? style;

  InterchangeTime get timelineEnd => timelineStart + duration;

  Map<String, Object?> toJson() => {
    'id': id,
    'trackId': trackId,
    'text': text,
    'timelineStart': timelineStart.toFcpxml(),
    'duration': duration.toFcpxml(),
    if (style != null) 'style': style,
  };

  factory RoundtripSubtitleSnapshot.fromJson(Map<String, Object?> json) {
    return RoundtripSubtitleSnapshot(
      id: json['id']! as String,
      trackId: json['trackId']! as String,
      text: json['text']! as String,
      timelineStart: InterchangeTime.parseFcpxml(
        json['timelineStart']! as String,
      ),
      duration: InterchangeTime.parseFcpxml(json['duration']! as String),
      style: json['style'] as String?,
    );
  }
}

/// First-class nested sequence / compound-clip reference.
final class RoundtripNestedRef {
  RoundtripNestedRef({
    required this.id,
    required this.clipId,
    required this.trackId,
    required this.sequenceId,
    this.sequenceName,
  }) {
    if (id.isEmpty || clipId.isEmpty || trackId.isEmpty || sequenceId.isEmpty) {
      throw ArgumentError('nested reference ids must not be empty');
    }
  }

  final String id;
  final String clipId;
  final String trackId;
  final String sequenceId;
  final String? sequenceName;

  Map<String, Object?> toJson() => {
    'id': id,
    'clipId': clipId,
    'trackId': trackId,
    'sequenceId': sequenceId,
    if (sequenceName != null) 'sequenceName': sequenceName,
  };

  factory RoundtripNestedRef.fromJson(Map<String, Object?> json) {
    return RoundtripNestedRef(
      id: json['id']! as String,
      clipId: json['clipId']! as String,
      trackId: json['trackId']! as String,
      sequenceId: json['sequenceId']! as String,
      sequenceName: json['sequenceName'] as String?,
    );
  }
}

/// One track in the audit snapshot.
final class RoundtripTrackSnapshot {
  RoundtripTrackSnapshot({
    required this.id,
    required this.name,
    required this.kind,
    List<RoundtripClipSnapshot> clips = const [],
    this.enabled = true,
  }) : clips = List.unmodifiable(clips) {
    if (id.isEmpty) {
      throw ArgumentError('track id must not be empty');
    }
  }

  final String id;
  final String name;
  final TrackKind kind;
  final List<RoundtripClipSnapshot> clips;
  final bool enabled;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'enabled': enabled,
    'clips': [for (final clip in clips) clip.toJson()],
  };

  factory RoundtripTrackSnapshot.fromJson(Map<String, Object?> json) {
    final rawClips = json['clips'] as List<Object?>? ?? const [];
    return RoundtripTrackSnapshot(
      id: json['id']! as String,
      name: json['name']! as String,
      kind: TrackKind.values.byName(json['kind']! as String),
      enabled: json['enabled'] as bool? ?? true,
      clips: [
        for (final item in rawClips)
          RoundtripClipSnapshot.fromJson(
            Map<String, Object?>.from(item! as Map),
          ),
      ],
    );
  }
}

/// Immutable, serializable multi-track timeline used as the audit pivot.
final class RoundtripTimelineSnapshot {
  RoundtripTimelineSnapshot({
    required this.id,
    required this.name,
    required this.frameRate,
    List<RoundtripTrackSnapshot> tracks = const [],
    List<RoundtripMarkerSnapshot> markers = const [],
    List<RoundtripSubtitleSnapshot> subtitles = const [],
    List<RoundtripNestedRef> nestedReferences = const [],
    this.startTimecode,
    this.duration,
    this.width,
    this.height,
  }) : tracks = List.unmodifiable(tracks),
       markers = List.unmodifiable(markers),
       subtitles = List.unmodifiable(subtitles),
       nestedReferences = List.unmodifiable(nestedReferences) {
    if (id.isEmpty) {
      throw ArgumentError('timeline id must not be empty');
    }
  }

  final String id;
  final String name;
  final FrameRate frameRate;
  final List<RoundtripTrackSnapshot> tracks;
  final List<RoundtripMarkerSnapshot> markers;
  final List<RoundtripSubtitleSnapshot> subtitles;
  final List<RoundtripNestedRef> nestedReferences;
  final InterchangeTime? startTimecode;
  final InterchangeTime? duration;
  final int? width;
  final int? height;

  List<RoundtripClipSnapshot> get allClips => [
    for (final track in tracks) ...track.clips,
  ];

  List<RoundtripClipSnapshot> get videoAndAudioClips => [
    for (final track in tracks)
      if (track.kind != TrackKind.caption) ...track.clips,
  ];

  /// Build an audit snapshot from a package timeline, recovering sidecar features.
  factory RoundtripTimelineSnapshot.fromTimeline(InterchangeTimeline timeline) {
    final tracks = <RoundtripTrackSnapshot>[];
    final subtitles = <RoundtripSubtitleSnapshot>[];
    final nested = <RoundtripNestedRef>[];
    for (final track in timeline.tracks) {
      final clips = <RoundtripClipSnapshot>[];
      for (final clip in track.clips) {
        final ramp = parseSpeedRamp(
          clip.metadata[RoundtripMetadataKey.speedRamp],
        );
        final nestedId =
            clip.metadata[RoundtripMetadataKey.nestedSequenceId] ??
            clip.metadata['nestedSequenceId'];
        final nestedName =
            clip.metadata[RoundtripMetadataKey.nestedSequenceName];
        final snapshot = RoundtripClipSnapshot(
          id: clip.id,
          name: clip.name,
          trackId: track.id,
          timelineStart: clip.timelineStart,
          duration: clip.duration,
          sourceIn: clip.sourceIn,
          sourceOut: clip.sourceOut,
          speed: clip.speed,
          speedRamp: ramp,
          nestedSequenceId: nestedId,
          nestedSequenceName: nestedName,
          mediaId: clip.media?.mediaId,
          mediaName: clip.media?.name,
          metadata: clip.metadata,
        );
        clips.add(snapshot);
        if (nestedId != null && nestedId.isNotEmpty) {
          nested.add(
            RoundtripNestedRef(
              id: 'nest-${clip.id}',
              clipId: clip.id,
              trackId: track.id,
              sequenceId: nestedId,
              sequenceName: nestedName,
            ),
          );
        }
        if (track.kind == TrackKind.caption) {
          subtitles.add(
            RoundtripSubtitleSnapshot(
              id: clip.id,
              trackId: track.id,
              text:
                  clip.metadata[RoundtripMetadataKey.subtitleText] ?? clip.name,
              timelineStart: clip.timelineStart,
              duration: clip.duration,
              style: clip.metadata[RoundtripMetadataKey.subtitleStyle],
            ),
          );
        }
      }
      tracks.add(
        RoundtripTrackSnapshot(
          id: track.id,
          name: track.name,
          kind: track.kind,
          enabled: track.enabled,
          clips: clips,
        ),
      );
    }
    nested.sort(
      (a, b) =>
          _compareTriple(a.id, a.trackId, a.clipId, b.id, b.trackId, b.clipId),
    );
    subtitles.sort(
      (a, b) => _compareTriple(
        a.id,
        a.trackId,
        a.timelineStart.toFcpxml(),
        b.id,
        b.trackId,
        b.timelineStart.toFcpxml(),
      ),
    );
    return RoundtripTimelineSnapshot(
      id: timeline.id,
      name: timeline.name,
      frameRate: timeline.frameRate,
      tracks: tracks,
      markers: [
        for (final marker in timeline.markers)
          RoundtripMarkerSnapshot(
            id: marker.id,
            time: marker.time,
            name: marker.name,
            duration: marker.duration,
            color: marker.color,
            comment: marker.comment,
            trackId: marker.trackId,
          ),
      ],
      subtitles: subtitles,
      nestedReferences: nested,
      startTimecode: timeline.startTimecode,
      duration: timeline.duration,
      width: timeline.width,
      height: timeline.height,
    );
  }

  /// Project this snapshot onto the package timeline model (lossless for sidecar keys).
  InterchangeTimeline toTimeline() {
    final tracks = <InterchangeTrack>[];
    for (final track in this.tracks) {
      final items = <InterchangeItem>[
        for (final clip in track.clips) _clipToInterchange(clip),
      ];
      tracks.add(
        InterchangeTrack(
          id: track.id,
          name: track.name,
          kind: track.kind,
          enabled: track.enabled,
          items: items,
        ),
      );
    }
    return InterchangeTimeline(
      id: id,
      name: name,
      frameRate: frameRate,
      tracks: tracks,
      markers: [
        for (final marker in markers)
          InterchangeMarker(
            id: marker.id,
            time: marker.time,
            name: marker.name,
            duration: marker.duration,
            color: marker.color,
            comment: marker.comment,
            trackId: marker.trackId,
          ),
      ],
      startTimecode: startTimecode,
      duration: duration,
      width: width,
      height: height,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'frameRate': frameRate.toJson(),
    'tracks': [for (final track in tracks) track.toJson()],
    'markers': [for (final marker in markers) marker.toJson()],
    'subtitles': [for (final subtitle in subtitles) subtitle.toJson()],
    'nestedReferences': [
      for (final nested in nestedReferences) nested.toJson(),
    ],
    if (startTimecode != null) 'startTimecode': startTimecode!.toFcpxml(),
    if (duration != null) 'duration': duration!.toFcpxml(),
    if (width != null) 'width': width,
    if (height != null) 'height': height,
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory RoundtripTimelineSnapshot.fromJson(Map<String, Object?> json) {
    final rawTracks = json['tracks'] as List<Object?>? ?? const [];
    final rawMarkers = json['markers'] as List<Object?>? ?? const [];
    final rawSubtitles = json['subtitles'] as List<Object?>? ?? const [];
    final rawNested = json['nestedReferences'] as List<Object?>? ?? const [];
    return RoundtripTimelineSnapshot(
      id: json['id']! as String,
      name: json['name']! as String,
      frameRate: FrameRate.fromJson(
        Map<String, Object?>.from(json['frameRate']! as Map),
      ),
      tracks: [
        for (final item in rawTracks)
          RoundtripTrackSnapshot.fromJson(
            Map<String, Object?>.from(item! as Map),
          ),
      ],
      markers: [
        for (final item in rawMarkers)
          RoundtripMarkerSnapshot.fromJson(
            Map<String, Object?>.from(item! as Map),
          ),
      ],
      subtitles: [
        for (final item in rawSubtitles)
          RoundtripSubtitleSnapshot.fromJson(
            Map<String, Object?>.from(item! as Map),
          ),
      ],
      nestedReferences: [
        for (final item in rawNested)
          RoundtripNestedRef.fromJson(Map<String, Object?>.from(item! as Map)),
      ],
      startTimecode: _timeOrNull(json['startTimecode']),
      duration: _timeOrNull(json['duration']),
      width: json['width'] as int?,
      height: json['height'] as int?,
    );
  }
}

InterchangeClip _clipToInterchange(RoundtripClipSnapshot clip) {
  final metadata = Map<String, String>.from(clip.metadata);
  if (clip.nestedSequenceId != null) {
    metadata[RoundtripMetadataKey.nestedSequenceId] = clip.nestedSequenceId!;
    if (clip.nestedSequenceName != null) {
      metadata[RoundtripMetadataKey.nestedSequenceName] =
          clip.nestedSequenceName!;
    }
  }
  if (clip.speedRamp.isNotEmpty) {
    metadata[RoundtripMetadataKey.speedRamp] = encodeSpeedRamp(clip.speedRamp);
  }
  return InterchangeClip(
    id: clip.id,
    name: clip.name,
    timelineStart: clip.timelineStart,
    duration: clip.duration,
    sourceIn: clip.sourceIn,
    sourceOut: clip.sourceOut,
    speed: clip.speed,
    media: clip.mediaId == null && clip.mediaName == null
        ? null
        : MediaReference(mediaId: clip.mediaId, name: clip.mediaName),
    metadata: metadata,
  );
}

/// Encode speed-ramp keyframes as a deterministic sidecar string.
String encodeSpeedRamp(List<RoundtripSpeedKeyframe> ramp) {
  final ordered = [...ramp]
    ..sort((a, b) {
      final time = a.time.compareTo(b.time);
      return time != 0 ? time : a.speed.compareTo(b.speed);
    });
  return [
    for (final keyframe in ordered)
      '${keyframe.time.toFcpxml()}:${keyframe.speed.toFcpxml()}',
  ].join(',');
}

/// Parse a sidecar speed-ramp string; unknown / empty input yields an empty list.
List<RoundtripSpeedKeyframe> parseSpeedRamp(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return const [];
  }
  final keyframes = <RoundtripSpeedKeyframe>[];
  for (final part in raw.split(',')) {
    final trimmed = part.trim();
    if (trimmed.isEmpty) {
      continue;
    }
    final sep = trimmed.indexOf(':');
    if (sep <= 0 || sep == trimmed.length - 1) {
      throw FormatException('invalid speed ramp segment: $trimmed');
    }
    keyframes.add(
      RoundtripSpeedKeyframe(
        time: InterchangeTime.parseFcpxml(trimmed.substring(0, sep)),
        speed: InterchangeTime.parseFcpxml(trimmed.substring(sep + 1)),
      ),
    );
  }
  return List.unmodifiable(keyframes);
}

InterchangeTime? _timeOrNull(Object? value) {
  if (value == null) {
    return null;
  }
  return InterchangeTime.parseFcpxml(value as String);
}

Map<String, String> _sortedUnmodifiable(Map<String, String> input) {
  final keys = input.keys.toList()..sort();
  return Map.unmodifiable({for (final key in keys) key: input[key]!});
}

int _compareTriple(
  String a1,
  String a2,
  String a3,
  String b1,
  String b2,
  String b3,
) {
  final c1 = a1.compareTo(b1);
  if (c1 != 0) {
    return c1;
  }
  final c2 = a2.compareTo(b2);
  if (c2 != 0) {
    return c2;
  }
  return a3.compareTo(b3);
}
