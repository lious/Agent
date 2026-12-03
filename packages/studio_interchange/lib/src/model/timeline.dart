/// Neutral, immutable, serializable timeline interchange model.
/// Web-safe: this library does not import the dart IO library.
library;

import 'time.dart';

enum TrackKind { video, audio, caption }

enum TransitionType { cut, dissolve, wipe, audioCrossfade, custom }

/// External media reference attached to a clip.
final class MediaReference {
  const MediaReference({
    this.mediaId,
    this.name,
    this.targetUrl,
    this.availableStart,
    this.availableDuration,
  });

  final String? mediaId;
  final String? name;
  final String? targetUrl;
  final InterchangeTime? availableStart;
  final InterchangeTime? availableDuration;

  Map<String, Object?> toJson() => {
        if (mediaId != null) 'mediaId': mediaId,
        if (name != null) 'name': name,
        if (targetUrl != null) 'targetUrl': targetUrl,
        if (availableStart != null) 'availableStart': availableStart!.toFcpxml(),
        if (availableDuration != null)
          'availableDuration': availableDuration!.toFcpxml(),
      };

  factory MediaReference.fromJson(Map<String, Object?> json) {
    return MediaReference(
      mediaId: json['mediaId'] as String?,
      name: json['name'] as String?,
      targetUrl: json['targetUrl'] as String?,
      availableStart: _timeOrNull(json['availableStart']),
      availableDuration: _timeOrNull(json['availableDuration']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MediaReference &&
      other.mediaId == mediaId &&
      other.name == name &&
      other.targetUrl == targetUrl &&
      other.availableStart == availableStart &&
      other.availableDuration == availableDuration;

  @override
  int get hashCode => Object.hash(
        mediaId,
        name,
        targetUrl,
        availableStart,
        availableDuration,
      );
}

/// Effect or filter applied to a clip, with deterministic parameters.
final class InterchangeEffect {
  InterchangeEffect({
    required this.id,
    required this.effectId,
    required this.name,
    Map<String, String> parameters = const {},
  }) : parameters = _sortedUnmodifiable(parameters);

  final String id;
  final String effectId;
  final String name;
  final Map<String, String> parameters;

  Map<String, Object> toJson() => {
        'id': id,
        'effectId': effectId,
        'name': name,
        'parameters': Map<String, String>.from(parameters),
      };

  factory InterchangeEffect.fromJson(Map<String, Object?> json) {
    final raw = json['parameters'] as Map<String, Object?>? ?? const {};
    return InterchangeEffect(
      id: json['id']! as String,
      effectId: json['effectId']! as String,
      name: json['name']! as String,
      parameters: {
        for (final entry in raw.entries) entry.key: '${entry.value}',
      },
    );
  }

  /// Canonical string used in cache fingerprints.
  String get fingerprintSource {
    final params = parameters.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join(',');
    return '$effectId:$name{$params}';
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeEffect &&
      other.id == id &&
      other.effectId == effectId &&
      other.name == name &&
      _mapEquals(other.parameters, parameters);

  @override
  int get hashCode =>
      Object.hash(id, effectId, name, Object.hashAll(parameters.entries));
}

/// Marker on a timeline or track.
final class InterchangeMarker {
  const InterchangeMarker({
    required this.id,
    required this.time,
    required this.name,
    this.duration,
    this.color,
    this.comment,
    this.trackId,
  });

  final String id;
  final InterchangeTime time;
  final String name;
  final InterchangeTime? duration;
  final String? color;
  final String? comment;
  final String? trackId;

  Map<String, Object?> toJson() => {
        'id': id,
        'time': time.toFcpxml(),
        'name': name,
        if (duration != null) 'duration': duration!.toFcpxml(),
        if (color != null) 'color': color,
        if (comment != null) 'comment': comment,
        if (trackId != null) 'trackId': trackId,
      };

  factory InterchangeMarker.fromJson(Map<String, Object?> json) {
    return InterchangeMarker(
      id: json['id']! as String,
      time: InterchangeTime.parseFcpxml(json['time']! as String),
      name: json['name']! as String,
      duration: _timeOrNull(json['duration']),
      color: json['color'] as String?,
      comment: json['comment'] as String?,
      trackId: json['trackId'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeMarker &&
      other.id == id &&
      other.time == time &&
      other.name == name &&
      other.duration == duration &&
      other.color == color &&
      other.comment == comment &&
      other.trackId == trackId;

  @override
  int get hashCode =>
      Object.hash(id, time, name, duration, color, comment, trackId);
}

/// A clip, gap, or transition on a track.
sealed class InterchangeItem {
  const InterchangeItem();

  String get id;
  String get name;
  InterchangeTime get timelineStart;
  InterchangeTime get duration;

  InterchangeTime get timelineEnd => timelineStart + duration;

  InterchangeRange get range => InterchangeRange.fromStartDuration(
        start: timelineStart,
        duration: duration,
      );

  Map<String, Object?> toJson();
}

final class InterchangeClip extends InterchangeItem {
  InterchangeClip({
    required this.id,
    required this.name,
    required this.timelineStart,
    required this.duration,
    required this.sourceIn,
    required this.sourceOut,
    this.media,
    this.enabled = true,
    InterchangeTime? speed,
    List<InterchangeEffect> effects = const [],
    Map<String, String> metadata = const {},
  })  : speed = speed ?? InterchangeTime.rational(1, 1),
        effects = List.unmodifiable(effects),
        metadata = _sortedUnmodifiable(metadata) {
    if (duration.isNegative || sourceOut < sourceIn) {
      throw ArgumentError('clip $id has a negative duration or inverted source');
    }
    if (timelineStart.isNegative) {
      throw ArgumentError('clip $id has a negative timeline start');
    }
  }

  @override
  final String id;
  @override
  final String name;
  @override
  final InterchangeTime timelineStart;
  @override
  final InterchangeTime duration;
  final InterchangeTime sourceIn;
  final InterchangeTime sourceOut;
  final MediaReference? media;
  final bool enabled;
  /// Speed as a rational multiplier; `1/1` is normal speed.
  final InterchangeTime speed;
  final List<InterchangeEffect> effects;
  final Map<String, String> metadata;

  InterchangeTime get sourceDuration => sourceOut - sourceIn;

  @override
  Map<String, Object?> toJson() => {
        'type': 'clip',
        'id': id,
        'name': name,
        'timelineStart': timelineStart.toFcpxml(),
        'duration': duration.toFcpxml(),
        'sourceIn': sourceIn.toFcpxml(),
        'sourceOut': sourceOut.toFcpxml(),
        if (media != null) 'media': media!.toJson(),
        'enabled': enabled,
        'speed': speed.toFcpxml(),
        if (effects.isNotEmpty)
          'effects': [for (final effect in effects) effect.toJson()],
        if (metadata.isNotEmpty) 'metadata': Map<String, String>.from(metadata),
      };

  factory InterchangeClip.fromJson(Map<String, Object?> json) {
    final rawEffects = json['effects'] as List<Object?>? ?? const [];
    final rawMedia = json['media'] as Map<String, Object?>?;
    final rawMetadata = json['metadata'] as Map<String, Object?>? ?? const {};
    return InterchangeClip(
      id: json['id']! as String,
      name: json['name']! as String,
      timelineStart: InterchangeTime.parseFcpxml(json['timelineStart']! as String),
      duration: InterchangeTime.parseFcpxml(json['duration']! as String),
      sourceIn: InterchangeTime.parseFcpxml(json['sourceIn']! as String),
      sourceOut: InterchangeTime.parseFcpxml(json['sourceOut']! as String),
      media: rawMedia == null ? null : MediaReference.fromJson(rawMedia),
      enabled: json['enabled'] as bool? ?? true,
      speed: _timeOrNull(json['speed']),
      effects: [
        for (final item in rawEffects)
          InterchangeEffect.fromJson(Map<String, Object?>.from(item! as Map)),
      ],
      metadata: {
        for (final entry in rawMetadata.entries) entry.key: '${entry.value}',
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeClip &&
      other.id == id &&
      other.name == name &&
      other.timelineStart == timelineStart &&
      other.duration == duration &&
      other.sourceIn == sourceIn &&
      other.sourceOut == sourceOut &&
      other.media == media &&
      other.enabled == enabled &&
      other.speed == speed &&
      _listEquals(other.effects, effects) &&
      _mapEquals(other.metadata, metadata);

  @override
  int get hashCode => Object.hash(
        id,
        name,
        timelineStart,
        duration,
        sourceIn,
        sourceOut,
        media,
        enabled,
        speed,
        Object.hashAll(effects),
        Object.hashAll(metadata.entries),
      );
}

final class InterchangeGap extends InterchangeItem {
  InterchangeGap({
    required this.id,
    required this.timelineStart,
    required this.duration,
    this.name = 'Gap',
  }) {
    if (duration.isNegative || timelineStart.isNegative) {
      throw ArgumentError('gap $id has a negative time');
    }
  }

  @override
  final String id;
  @override
  final String name;
  @override
  final InterchangeTime timelineStart;
  @override
  final InterchangeTime duration;

  @override
  Map<String, Object?> toJson() => {
        'type': 'gap',
        'id': id,
        'name': name,
        'timelineStart': timelineStart.toFcpxml(),
        'duration': duration.toFcpxml(),
      };

  factory InterchangeGap.fromJson(Map<String, Object?> json) {
    return InterchangeGap(
      id: json['id']! as String,
      name: json['name'] as String? ?? 'Gap',
      timelineStart: InterchangeTime.parseFcpxml(json['timelineStart']! as String),
      duration: InterchangeTime.parseFcpxml(json['duration']! as String),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeGap &&
      other.id == id &&
      other.name == name &&
      other.timelineStart == timelineStart &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(id, name, timelineStart, duration);
}

final class InterchangeTransition extends InterchangeItem {
  InterchangeTransition({
    required this.id,
    required this.name,
    required this.type,
    required this.timelineStart,
    required this.duration,
    this.outgoingClipId,
    this.incomingClipId,
    this.wipeCode,
    Map<String, String> parameters = const {},
  }) : parameters = _sortedUnmodifiable(parameters) {
    if (duration.isNegative || timelineStart.isNegative) {
      throw ArgumentError('transition $id has a negative time');
    }
  }

  @override
  final String id;
  @override
  final String name;
  final TransitionType type;
  @override
  final InterchangeTime timelineStart;
  @override
  final InterchangeTime duration;
  final String? outgoingClipId;
  final String? incomingClipId;
  final int? wipeCode;
  final Map<String, String> parameters;

  @override
  Map<String, Object?> toJson() => {
        'type': 'transition',
        'id': id,
        'name': name,
        'transitionType': type.name,
        'timelineStart': timelineStart.toFcpxml(),
        'duration': duration.toFcpxml(),
        if (outgoingClipId != null) 'outgoingClipId': outgoingClipId,
        if (incomingClipId != null) 'incomingClipId': incomingClipId,
        if (wipeCode != null) 'wipeCode': wipeCode,
        if (parameters.isNotEmpty)
          'parameters': Map<String, String>.from(parameters),
      };

  factory InterchangeTransition.fromJson(Map<String, Object?> json) {
    final rawParameters =
        json['parameters'] as Map<String, Object?>? ?? const {};
    return InterchangeTransition(
      id: json['id']! as String,
      name: json['name']! as String,
      type: TransitionType.values.byName(json['transitionType']! as String),
      timelineStart: InterchangeTime.parseFcpxml(json['timelineStart']! as String),
      duration: InterchangeTime.parseFcpxml(json['duration']! as String),
      outgoingClipId: json['outgoingClipId'] as String?,
      incomingClipId: json['incomingClipId'] as String?,
      wipeCode: json['wipeCode'] as int?,
      parameters: {
        for (final entry in rawParameters.entries) entry.key: '${entry.value}',
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeTransition &&
      other.id == id &&
      other.name == name &&
      other.type == type &&
      other.timelineStart == timelineStart &&
      other.duration == duration &&
      other.outgoingClipId == outgoingClipId &&
      other.incomingClipId == incomingClipId &&
      other.wipeCode == wipeCode &&
      _mapEquals(other.parameters, parameters);

  @override
  int get hashCode => Object.hash(
        id,
        name,
        type,
        timelineStart,
        duration,
        outgoingClipId,
        incomingClipId,
        wipeCode,
        Object.hashAll(parameters.entries),
      );
}

final class InterchangeTrack {
  InterchangeTrack({
    required this.id,
    required this.name,
    required this.kind,
    List<InterchangeItem> items = const [],
    this.enabled = true,
    this.locked = false,
  }) : items = List.unmodifiable(items);

  final String id;
  final String name;
  final TrackKind kind;
  final List<InterchangeItem> items;
  final bool enabled;
  final bool locked;

  List<InterchangeClip> get clips =>
      [for (final item in items) if (item is InterchangeClip) item];

  List<InterchangeTransition> get transitions =>
      [for (final item in items) if (item is InterchangeTransition) item];

  InterchangeTime get extent {
    var end = InterchangeTime.zero;
    for (final item in items) {
      if (item.timelineEnd > end) {
        end = item.timelineEnd;
      }
    }
    return end;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'enabled': enabled,
        'locked': locked,
        'items': [for (final item in items) item.toJson()],
      };

  factory InterchangeTrack.fromJson(Map<String, Object?> json) {
    final rawItems = json['items'] as List<Object?>? ?? const [];
    return InterchangeTrack(
      id: json['id']! as String,
      name: json['name']! as String,
      kind: TrackKind.values.byName(json['kind']! as String),
      enabled: json['enabled'] as bool? ?? true,
      locked: json['locked'] as bool? ?? false,
      items: [for (final item in rawItems) _itemFromJson(item! as Map)],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeTrack &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      other.enabled == enabled &&
      other.locked == locked &&
      _listEquals(other.items, items);

  @override
  int get hashCode =>
      Object.hash(id, name, kind, enabled, locked, Object.hashAll(items));
}

/// Neutral multi-track timeline used as the interchange pivot model.
final class InterchangeTimeline {
  InterchangeTimeline({
    required this.id,
    required this.name,
    required this.frameRate,
    List<InterchangeTrack> tracks = const [],
    List<InterchangeMarker> markers = const [],
    Map<String, String> metadata = const {},
    this.startTimecode,
    this.duration,
    this.width,
    this.height,
  })  : tracks = List.unmodifiable(tracks),
        markers = List.unmodifiable(markers),
        metadata = _sortedUnmodifiable(metadata);

  final String id;
  final String name;
  final FrameRate frameRate;
  final List<InterchangeTrack> tracks;
  final List<InterchangeMarker> markers;
  final Map<String, String> metadata;
  final InterchangeTime? startTimecode;
  final InterchangeTime? duration;
  final int? width;
  final int? height;

  InterchangeTime get computedDuration {
    if (duration != null) {
      return duration!;
    }
    var end = InterchangeTime.zero;
    for (final track in tracks) {
      if (track.extent > end) {
        end = track.extent;
      }
    }
    for (final marker in markers) {
      final markerEnd = marker.time + (marker.duration ?? InterchangeTime.zero);
      if (markerEnd > end) {
        end = markerEnd;
      }
    }
    return end;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'frameRate': frameRate.toJson(),
        'tracks': [for (final track in tracks) track.toJson()],
        'markers': [for (final marker in markers) marker.toJson()],
        if (metadata.isNotEmpty) 'metadata': Map<String, String>.from(metadata),
        if (startTimecode != null) 'startTimecode': startTimecode!.toFcpxml(),
        if (duration != null) 'duration': duration!.toFcpxml(),
        if (width != null) 'width': width,
        if (height != null) 'height': height,
      };

  factory InterchangeTimeline.fromJson(Map<String, Object?> json) {
    final rawTracks = json['tracks'] as List<Object?>? ?? const [];
    final rawMarkers = json['markers'] as List<Object?>? ?? const [];
    final rawMetadata = json['metadata'] as Map<String, Object?>? ?? const {};
    return InterchangeTimeline(
      id: json['id']! as String,
      name: json['name']! as String,
      frameRate: FrameRate.fromJson(
        Map<String, Object?>.from(json['frameRate']! as Map),
      ),
      tracks: [
        for (final track in rawTracks)
          InterchangeTrack.fromJson(Map<String, Object?>.from(track! as Map)),
      ],
      markers: [
        for (final marker in rawMarkers)
          InterchangeMarker.fromJson(Map<String, Object?>.from(marker! as Map)),
      ],
      metadata: {
        for (final entry in rawMetadata.entries) entry.key: '${entry.value}',
      },
      startTimecode: _timeOrNull(json['startTimecode']),
      duration: _timeOrNull(json['duration']),
      width: json['width'] as int?,
      height: json['height'] as int?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeTimeline &&
      other.id == id &&
      other.name == name &&
      other.frameRate == frameRate &&
      other.startTimecode == startTimecode &&
      other.duration == duration &&
      other.width == width &&
      other.height == height &&
      _listEquals(other.tracks, tracks) &&
      _listEquals(other.markers, markers) &&
      _mapEquals(other.metadata, metadata);

  @override
  int get hashCode => Object.hash(
        id,
        name,
        frameRate,
        startTimecode,
        duration,
        width,
        height,
        Object.hashAll(tracks),
        Object.hashAll(markers),
        Object.hashAll(metadata.entries),
      );
}

InterchangeItem _itemFromJson(Map<dynamic, dynamic> raw) {
  final json = Map<String, Object?>.from(raw);
  switch (json['type'] as String?) {
    case 'clip':
      return InterchangeClip.fromJson(json);
    case 'gap':
      return InterchangeGap.fromJson(json);
    case 'transition':
      return InterchangeTransition.fromJson(json);
    default:
      throw FormatException('unknown interchange item type: ${json['type']}');
  }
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

bool _mapEquals(Map<String, String> a, Map<String, String> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
