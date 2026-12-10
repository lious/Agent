/// Deterministic OpenTimelineIO JSON export / import.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import '../model/time.dart';
import '../model/timeline.dart';
import '../model/warning.dart';
import 'canonical_json.dart';

/// OpenTimelineIO schema adapter (Timeline.1 / Track.1 / Clip.2 / ...).
final class OtioCodec {
  const OtioCodec();

  InterchangeExportResult export(InterchangeTimeline timeline) {
    final sink = WarningSink();
    final document = _OtioWriter(timeline, sink).write();
    return InterchangeExportResult(document: document, warnings: sink.warnings);
  }

  InterchangeImportResult import(String document) {
    final sink = WarningSink();
    try {
      final decoded = jsonDecode(document);
      if (decoded is! Map) {
        sink.add(
          code: InterchangeWarningCode.otioInvalidDocument,
          severity: WarningSeverity.error,
          message: 'OTIO document must be a JSON object.',
        );
        return InterchangeImportResult(timeline: null, warnings: sink.warnings);
      }
      final timeline = _OtioReader(
        Map<String, Object?>.from(decoded),
        sink,
      ).read();
      return InterchangeImportResult(
        timeline: timeline,
        warnings: sink.warnings,
      );
    } on FormatException catch (error) {
      sink.add(
        code: InterchangeWarningCode.otioInvalidDocument,
        severity: WarningSeverity.error,
        message: error.message,
      );
      return InterchangeImportResult(timeline: null, warnings: sink.warnings);
    } on TypeError catch (error) {
      sink.add(
        code: InterchangeWarningCode.otioInvalidDocument,
        severity: WarningSeverity.error,
        message: 'OTIO document is not valid JSON: $error',
      );
      return InterchangeImportResult(timeline: null, warnings: sink.warnings);
    }
  }
}

const _knownTimelineFields = {'OTIO_SCHEMA', 'name', 'metadata', 'tracks'};
const _knownStackFields = {
  'OTIO_SCHEMA',
  'name',
  'metadata',
  'children',
  'source_range',
  'effects',
  'markers',
  'enabled',
};
const _knownTrackFields = {
  'OTIO_SCHEMA',
  'name',
  'kind',
  'metadata',
  'children',
  'source_range',
  'effects',
  'markers',
  'enabled',
};
const _knownClipFields = {
  'OTIO_SCHEMA',
  'name',
  'metadata',
  'source_range',
  'media_reference',
  'markers',
  'effects',
  'enabled',
};
const _knownGapFields = {
  'OTIO_SCHEMA',
  'name',
  'metadata',
  'source_range',
  'effects',
  'markers',
  'enabled',
};
const _knownTransitionFields = {
  'OTIO_SCHEMA',
  'name',
  'metadata',
  'transition_type',
  'in_offset',
  'out_offset',
  'enabled',
};
const _knownMarkerFields = {
  'OTIO_SCHEMA',
  'name',
  'metadata',
  'marked_range',
  'color',
  'comment',
  'enabled',
};

final class _OtioWriter {
  _OtioWriter(this.timeline, this.sink);

  final InterchangeTimeline timeline;
  final WarningSink sink;

  String write() {
    final body = <String, Object?>{
      'OTIO_SCHEMA': 'Timeline.1',
      'name': timeline.name,
      'metadata': _studioMetadata(
        id: timeline.id,
        extra: {
          'frame_rate': timeline.frameRate.toJson(),
          if (timeline.startTimecode != null)
            'start_timecode': timeline.startTimecode!.toFcpxml(),
          if (timeline.duration != null)
            'duration': timeline.duration!.toFcpxml(),
          if (timeline.width != null) 'width': timeline.width,
          if (timeline.height != null) 'height': timeline.height,
          if (timeline.metadata.isNotEmpty) 'fields': timeline.metadata,
        },
      ),
      'tracks': <String, Object?>{
        'OTIO_SCHEMA': 'Stack.1',
        'name': 'tracks',
        'children': [for (final track in timeline.tracks) _writeTrack(track)],
        'markers': [
          for (final marker in timeline.markers) _writeMarker(marker),
        ],
      },
    };
    return '${canonicalJson(body, sortKeys: false)}\n';
  }

  Map<String, Object?> _writeTrack(InterchangeTrack track) {
    final children = <Map<String, Object?>>[];
    // OTIO tracks are a sequence. Emit items in timeline order, inserting
    // gaps for holes between non-transition items.
    final items = [...track.items]
      ..sort((a, b) => a.timelineStart.compareTo(b.timelineStart));
    var cursor = InterchangeTime.zero;
    for (final item in items) {
      if (item is InterchangeTransition) {
        children.add(_writeTransition(item));
        continue;
      }
      if (item.timelineStart > cursor) {
        children.add(
          _writeGap(
            id: '${track.id}-gap-${cursor.toFcpxml()}',
            start: cursor,
            duration: item.timelineStart - cursor,
          ),
        );
      }
      if (item is InterchangeClip) {
        children.add(_writeClip(item));
      } else if (item is InterchangeGap) {
        children.add(
          _writeGap(
            id: item.id,
            start: item.timelineStart,
            duration: item.duration,
            name: item.name,
          ),
        );
      }
      if (item.timelineEnd > cursor) {
        cursor = item.timelineEnd;
      }
    }
    return {
      'OTIO_SCHEMA': 'Track.1',
      'name': track.name,
      'kind': _kindToOtio(track.kind),
      'enabled': track.enabled,
      'metadata': _studioMetadata(
        id: track.id,
        extra: {'locked': track.locked, 'kind': track.kind.name},
      ),
      'children': children,
    };
  }

  Map<String, Object?> _writeMarker(InterchangeMarker marker) {
    return {
      'OTIO_SCHEMA': 'Marker.2',
      'name': marker.name,
      if (marker.color != null) 'color': marker.color,
      if (marker.comment != null) 'comment': marker.comment,
      'marked_range': _timeRange(
        marker.time,
        marker.duration ?? InterchangeTime.fromFrames(1, timeline.frameRate),
      ),
      'metadata': _studioMetadata(
        id: marker.id,
        extra: {if (marker.trackId != null) 'track_id': marker.trackId},
      ),
    };
  }

  Map<String, Object?> _writeClip(InterchangeClip clip) {
    return {
      'OTIO_SCHEMA': 'Clip.2',
      'name': clip.name,
      'enabled': clip.enabled,
      'source_range': _timeRange(clip.sourceIn, clip.sourceDuration),
      if (clip.media != null) 'media_reference': _media(clip.media!),
      'effects': [for (final effect in clip.effects) _effect(effect)],
      'markers': const <Object?>[],
      'metadata': _studioMetadata(
        id: clip.id,
        extra: {
          'timeline_start': clip.timelineStart.toFcpxml(),
          'duration': clip.duration.toFcpxml(),
          'speed': clip.speed.toFcpxml(),
          if (clip.metadata.isNotEmpty) 'fields': clip.metadata,
        },
      ),
    };
  }

  Map<String, Object?> _writeGap({
    required String id,
    required InterchangeTime start,
    required InterchangeTime duration,
    String name = 'Gap',
  }) {
    return {
      'OTIO_SCHEMA': 'Gap.1',
      'name': name,
      'source_range': _timeRange(InterchangeTime.zero, duration),
      'metadata': _studioMetadata(
        id: id,
        extra: {'timeline_start': start.toFcpxml()},
      ),
    };
  }

  Map<String, Object?> _writeTransition(InterchangeTransition transition) {
    final half = InterchangeTime.rational(
      transition.duration.numerator,
      transition.duration.denominator * 2,
    );
    return {
      'OTIO_SCHEMA': 'Transition.1',
      'name': transition.name,
      'transition_type': _transitionType(transition),
      'in_offset': _rational(half),
      'out_offset': _rational(half),
      'metadata': _studioMetadata(
        id: transition.id,
        extra: {
          'timeline_start': transition.timelineStart.toFcpxml(),
          'duration': transition.duration.toFcpxml(),
          'type': transition.type.name,
          if (transition.outgoingClipId != null)
            'outgoing_clip_id': transition.outgoingClipId,
          if (transition.incomingClipId != null)
            'incoming_clip_id': transition.incomingClipId,
          if (transition.wipeCode != null) 'wipe_code': transition.wipeCode,
          if (transition.parameters.isNotEmpty)
            'parameters': transition.parameters,
        },
      ),
    };
  }

  Map<String, Object?> _media(MediaReference media) {
    return {
      'OTIO_SCHEMA': 'ExternalReference.1',
      'name': media.name,
      'target_url': media.targetUrl,
      if (media.availableStart != null && media.availableDuration != null)
        'available_range': _timeRange(
          media.availableStart!,
          media.availableDuration!,
        ),
      'metadata': _studioMetadata(id: media.mediaId),
    };
  }

  Map<String, Object?> _effect(InterchangeEffect effect) {
    return {
      'OTIO_SCHEMA': 'Effect.1',
      'name': effect.name,
      'effect_name': effect.effectId,
      'metadata': _studioMetadata(
        id: effect.id,
        extra: {'parameters': effect.parameters},
      ),
    };
  }

  Map<String, Object?> _timeRange(
    InterchangeTime start,
    InterchangeTime duration,
  ) {
    return {
      'OTIO_SCHEMA': 'TimeRange.1',
      'start_time': _rational(start),
      'duration': _rational(duration),
    };
  }

  Map<String, Object?> _rational(InterchangeTime time) {
    final parts = time.toRationalTime(timeline.frameRate);
    return {
      'OTIO_SCHEMA': 'RationalTime.1',
      'rate': parts.rate,
      'value': parts.value,
    };
  }

  Map<String, Object?> _studioMetadata({
    String? id,
    Map<String, Object?>? extra,
  }) {
    return {
      'studio': {'id': ?id, ...?extra},
    };
  }

  String _kindToOtio(TrackKind kind) {
    switch (kind) {
      case TrackKind.video:
        return 'Video';
      case TrackKind.audio:
        return 'Audio';
      case TrackKind.caption:
        return 'Subtitle';
    }
  }

  String _transitionType(InterchangeTransition transition) {
    switch (transition.type) {
      case TransitionType.cut:
        return 'Custom';
      case TransitionType.dissolve:
        return 'SMPTE_Dissolve';
      case TransitionType.wipe:
        return 'SMPTE_Wipe';
      case TransitionType.audioCrossfade:
        return 'SMPTE_Dissolve';
      case TransitionType.custom:
        return transition.parameters['otio_type'] ?? 'Custom';
    }
  }
}

final class _OtioReader {
  _OtioReader(this.root, this.sink);

  final Map<String, Object?> root;
  final WarningSink sink;
  late FrameRate _rate;
  final List<InterchangeMarker> _markers = [];

  InterchangeTimeline read() {
    _warnUnknown(root, _knownTimelineFields, schema: root['OTIO_SCHEMA']);
    final schema = root['OTIO_SCHEMA'] as String? ?? '';
    if (schema.isNotEmpty && !schema.startsWith('Timeline.')) {
      sink.add(
        code: InterchangeWarningCode.otioUnknownSchema,
        message: 'Expected Timeline.* root, found $schema.',
        feature: schema,
      );
    }
    final metadata = _studio(root['metadata']);
    _rate = _readRate(metadata);
    final start = _timeFromStudio(metadata['start_timecode']);
    final duration = _timeFromStudio(metadata['duration']);
    final stack = root['tracks'];
    if (stack is! Map) {
      throw const FormatException('OTIO Timeline is missing tracks');
    }
    final stackMap = Map<String, Object?>.from(stack);
    _warnUnknown(stackMap, _knownStackFields, schema: stackMap['OTIO_SCHEMA']);
    final children = stackMap['children'] as List<Object?>? ?? const [];
    final tracks = <InterchangeTrack>[];
    for (final child in children) {
      if (child is! Map) {
        continue;
      }
      tracks.add(_readTrack(Map<String, Object?>.from(child)));
    }
    // Timeline-level markers may be attached to the stack; also collect
    // clip markers already stored in [_markers].
    _collectMarkers(stackMap, trackId: null);
    return InterchangeTimeline(
      id: (metadata['id'] as String?) ?? 'timeline',
      name: root['name'] as String? ?? 'Untitled',
      frameRate: _rate,
      tracks: tracks,
      markers: _markers,
      metadata: _stringMap(metadata['fields']),
      startTimecode: start,
      duration: duration,
      width: metadata['width'] as int?,
      height: metadata['height'] as int?,
    );
  }

  InterchangeTrack _readTrack(Map<String, Object?> json) {
    _warnUnknown(json, _knownTrackFields, schema: json['OTIO_SCHEMA']);
    final schema = json['OTIO_SCHEMA'] as String? ?? '';
    if (schema.isNotEmpty && !schema.startsWith('Track.')) {
      sink.add(
        code: InterchangeWarningCode.otioUnknownSchema,
        message: 'Expected Track.* , found $schema.',
        feature: schema,
      );
    }
    final metadata = _studio(json['metadata']);
    final kind = _kindFrom(
      json['kind'] as String?,
      metadata['kind'] as String?,
    );
    final id =
        (metadata['id'] as String?) ?? (json['name'] as String? ?? 'track');
    var cursor = InterchangeTime.zero;
    final items = <InterchangeItem>[];
    final children = json['children'] as List<Object?>? ?? const [];
    for (final child in children) {
      if (child is! Map) {
        continue;
      }
      final item = _readItem(Map<String, Object?>.from(child), cursor);
      if (item != null) {
        items.add(item);
        if (item is! InterchangeTransition) {
          cursor = item.timelineEnd;
        }
      }
    }
    _collectMarkers(json, trackId: id);
    return InterchangeTrack(
      id: id,
      name: json['name'] as String? ?? id,
      kind: kind,
      enabled: json['enabled'] as bool? ?? true,
      locked: metadata['locked'] as bool? ?? false,
      items: items,
    );
  }

  InterchangeItem? _readItem(
    Map<String, Object?> json,
    InterchangeTime cursor,
  ) {
    final schema = json['OTIO_SCHEMA'] as String? ?? '';
    if (schema.startsWith('Clip.')) {
      return _readClip(json, cursor);
    }
    if (schema.startsWith('Gap.')) {
      return _readGap(json, cursor);
    }
    if (schema.startsWith('Transition.')) {
      return _readTransition(json, cursor);
    }
    sink.add(
      code: InterchangeWarningCode.otioUnknownSchema,
      message: 'Skipping unknown OTIO schema $schema.',
      feature: schema,
    );
    return null;
  }

  InterchangeClip _readClip(Map<String, Object?> json, InterchangeTime cursor) {
    _warnUnknown(json, _knownClipFields, schema: json['OTIO_SCHEMA']);
    final metadata = _studio(json['metadata']);
    final sourceRange = _readTimeRange(json['source_range']);
    final timelineStart = _timeFromStudio(metadata['timeline_start']) ?? cursor;
    final duration =
        _timeFromStudio(metadata['duration']) ??
        sourceRange?.duration ??
        InterchangeTime.zero;
    final sourceIn = sourceRange?.start ?? InterchangeTime.zero;
    final sourceOut = sourceIn + (sourceRange?.duration ?? duration);
    final mediaJson = json['media_reference'];
    MediaReference? media;
    if (mediaJson is Map) {
      media = _readMedia(Map<String, Object?>.from(mediaJson));
    }
    final effects = <InterchangeEffect>[];
    final rawEffects = json['effects'] as List<Object?>? ?? const [];
    for (final effect in rawEffects) {
      if (effect is Map) {
        effects.add(_readEffect(Map<String, Object?>.from(effect)));
      }
    }
    final id =
        (metadata['id'] as String?) ?? (json['name'] as String? ?? 'clip');
    _collectMarkers(json, trackId: null, clipId: id);
    return InterchangeClip(
      id: id,
      name: json['name'] as String? ?? id,
      timelineStart: timelineStart,
      duration: duration,
      sourceIn: sourceIn,
      sourceOut: sourceOut,
      media: media,
      enabled: json['enabled'] as bool? ?? true,
      speed: _timeFromStudio(metadata['speed']),
      effects: effects,
      metadata: _stringMap(metadata['fields']),
    );
  }

  InterchangeGap _readGap(Map<String, Object?> json, InterchangeTime cursor) {
    _warnUnknown(json, _knownGapFields, schema: json['OTIO_SCHEMA']);
    final metadata = _studio(json['metadata']);
    final range = _readTimeRange(json['source_range']);
    final start = _timeFromStudio(metadata['timeline_start']) ?? cursor;
    final duration = range?.duration ?? InterchangeTime.zero;
    return InterchangeGap(
      id: (metadata['id'] as String?) ?? 'gap',
      name: json['name'] as String? ?? 'Gap',
      timelineStart: start,
      duration: duration,
    );
  }

  InterchangeTransition _readTransition(
    Map<String, Object?> json,
    InterchangeTime cursor,
  ) {
    _warnUnknown(json, _knownTransitionFields, schema: json['OTIO_SCHEMA']);
    final metadata = _studio(json['metadata']);
    final inOffset = _readRational(json['in_offset']) ?? InterchangeTime.zero;
    final outOffset = _readRational(json['out_offset']) ?? InterchangeTime.zero;
    final duration =
        _timeFromStudio(metadata['duration']) ?? (inOffset + outOffset);
    final start =
        _timeFromStudio(metadata['timeline_start']) ??
        (cursor - inOffset < InterchangeTime.zero
            ? InterchangeTime.zero
            : cursor - inOffset);
    final rawType = metadata['type'] as String?;
    return InterchangeTransition(
      id: (metadata['id'] as String?) ?? 'transition',
      name: json['name'] as String? ?? 'Transition',
      type: _transitionFrom(rawType, json['transition_type'] as String?),
      timelineStart: start,
      duration: duration,
      outgoingClipId: metadata['outgoing_clip_id'] as String?,
      incomingClipId: metadata['incoming_clip_id'] as String?,
      wipeCode: metadata['wipe_code'] as int?,
      parameters: _stringMap(metadata['parameters']),
    );
  }

  MediaReference _readMedia(Map<String, Object?> json) {
    final metadata = _studio(json['metadata']);
    final available = _readTimeRange(json['available_range']);
    return MediaReference(
      mediaId: metadata['id'] as String?,
      name: json['name'] as String?,
      targetUrl: json['target_url'] as String?,
      availableStart: available?.start,
      availableDuration: available?.duration,
    );
  }

  InterchangeEffect _readEffect(Map<String, Object?> json) {
    final metadata = _studio(json['metadata']);
    return InterchangeEffect(
      id: (metadata['id'] as String?) ?? (json['name'] as String? ?? 'effect'),
      effectId:
          (json['effect_name'] as String?) ??
          (json['name'] as String? ?? 'effect'),
      name: json['name'] as String? ?? 'effect',
      parameters: _stringMap(metadata['parameters']),
    );
  }

  void _collectMarkers(
    Map<String, Object?> json, {
    String? trackId,
    String? clipId,
  }) {
    final raw = json['markers'] as List<Object?>? ?? const [];
    for (final marker in raw) {
      if (marker is! Map) {
        continue;
      }
      final map = Map<String, Object?>.from(marker);
      _warnUnknown(map, _knownMarkerFields, schema: map['OTIO_SCHEMA']);
      final metadata = _studio(map['metadata']);
      final range = _readTimeRange(map['marked_range']);
      _markers.add(
        InterchangeMarker(
          id:
              (metadata['id'] as String?) ??
              (map['name'] as String? ?? 'marker'),
          time: range?.start ?? InterchangeTime.zero,
          name: map['name'] as String? ?? 'Marker',
          duration: range?.duration,
          color: map['color'] as String?,
          comment: map['comment'] as String?,
          trackId: trackId ?? metadata['track_id'] as String?,
        ),
      );
    }
  }

  void _warnUnknown(
    Map<String, Object?> json,
    Set<String> known, {
    Object? schema,
  }) {
    for (final key in json.keys) {
      if (!known.contains(key)) {
        sink.add(
          code: InterchangeWarningCode.otioUnknownField,
          message:
              'OTIO field "$key" on ${schema ?? 'object'} was preserved only if it mapped to Studio metadata.',
          feature: key,
        );
      }
    }
  }

  FrameRate _readRate(Map<String, Object?> metadata) {
    final raw = metadata['frame_rate'];
    if (raw is Map) {
      return FrameRate.fromJson(Map<String, Object?>.from(raw));
    }
    final firstRate = _findFirstRate(root);
    if (firstRate != null) {
      return FrameRate.fromTimebase(firstRate);
    }
    return FrameRate.film24;
  }

  int? _findFirstRate(Object? node) {
    if (node is Map) {
      if (node['OTIO_SCHEMA'] == 'RationalTime.1' && node['rate'] is num) {
        return (node['rate'] as num).round();
      }
      for (final value in node.values) {
        final found = _findFirstRate(value);
        if (found != null) {
          return found;
        }
      }
    } else if (node is List) {
      for (final value in node) {
        final found = _findFirstRate(value);
        if (found != null) {
          return found;
        }
      }
    }
    return null;
  }

  InterchangeRange? _readTimeRange(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final json = Map<String, Object?>.from(raw);
    final start = _readRational(json['start_time']) ?? InterchangeTime.zero;
    final duration = _readRational(json['duration']) ?? InterchangeTime.zero;
    return InterchangeRange.fromStartDuration(start: start, duration: duration);
  }

  InterchangeTime? _readRational(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final json = Map<String, Object?>.from(raw);
    final value = json['value'];
    final rate = json['rate'];
    if (value is! num || rate is! num) {
      return null;
    }
    // Prefer an exact integer rate / value pair.
    if (value is int && rate is int) {
      return InterchangeTime.fromRationalTime(value: value, rate: rate);
    }
    if (value == value.roundToDouble() && rate == rate.roundToDouble()) {
      return InterchangeTime.fromRationalTime(
        value: value.round(),
        rate: rate.round(),
      );
    }
    // Fall back to milliseconds for unexpected floats.
    final seconds = value / rate;
    return InterchangeTime.rational((seconds * 1000).round(), 1000);
  }

  InterchangeTime? _timeFromStudio(Object? raw) {
    if (raw is String) {
      return InterchangeTime.parseFcpxml(raw);
    }
    return null;
  }

  Map<String, Object?> _studio(Object? raw) {
    if (raw is Map && raw['studio'] is Map) {
      return Map<String, Object?>.from(raw['studio'] as Map);
    }
    return {};
  }

  Map<String, String> _stringMap(Object? raw) {
    if (raw is! Map) {
      return const {};
    }
    return {for (final entry in raw.entries) '${entry.key}': '${entry.value}'};
  }

  TrackKind _kindFrom(String? otioKind, String? studioKind) {
    if (studioKind != null) {
      return TrackKind.values.byName(studioKind);
    }
    switch (otioKind) {
      case 'Audio':
        return TrackKind.audio;
      case 'Subtitle':
      case 'Caption':
        return TrackKind.caption;
      default:
        return TrackKind.video;
    }
  }

  TransitionType _transitionFrom(String? studio, String? otio) {
    if (studio != null) {
      return TransitionType.values.byName(studio);
    }
    switch (otio) {
      case 'SMPTE_Dissolve':
        return TransitionType.dissolve;
      case 'SMPTE_Wipe':
        return TransitionType.wipe;
      default:
        return TransitionType.custom;
    }
  }
}
