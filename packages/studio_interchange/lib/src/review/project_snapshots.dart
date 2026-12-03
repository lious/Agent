/// Project snapshots, canonical JSON diffs, and one-click rollback.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';
import 'dart:math' as math;

import '../formats/canonical_json.dart';
import '../formats/hash.dart';
import '../model/timeline.dart';
import '../model/warning.dart';
import 'value_codec.dart';

/// Document schema written by [ProjectSnapshotManager.exportJson].
const String projectSnapshotSchema = 'studio.project_snapshots.v1';

/// Honest boundary text: snapshots never package binary media.
const String mediaRelinkBoundaryNote =
    'Project snapshots store the interchange timeline and professional '
    'configuration only. External media files are not packaged or restored; '
    'referenced assets must be relinked (Relink) before playback or export.';

enum SnapshotChangeKind { added, removed, changed }

/// External media reference extracted from a snapshot timeline.
final class MediaRelinkHint {
  const MediaRelinkHint({
    this.mediaId,
    this.name,
    this.targetUrl,
    this.clipId,
    this.trackId,
  });

  final String? mediaId;
  final String? name;
  final String? targetUrl;
  final String? clipId;
  final String? trackId;

  Map<String, Object?> toJson() => {
        if (mediaId != null) 'mediaId': mediaId,
        if (name != null) 'name': name,
        if (targetUrl != null) 'targetUrl': targetUrl,
        if (clipId != null) 'clipId': clipId,
        if (trackId != null) 'trackId': trackId,
      };

  factory MediaRelinkHint.fromJson(Map<String, Object?> json) {
    return MediaRelinkHint(
      mediaId: json['mediaId'] as String?,
      name: json['name'] as String?,
      targetUrl: json['targetUrl'] as String?,
      clipId: json['clipId'] as String?,
      trackId: json['trackId'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MediaRelinkHint &&
      other.mediaId == mediaId &&
      other.name == name &&
      other.targetUrl == targetUrl &&
      other.clipId == clipId &&
      other.trackId == trackId;

  @override
  int get hashCode =>
      Object.hash(mediaId, name, targetUrl, clipId, trackId);
}

/// One added, removed, or changed key path in a map / entity.
final class SnapshotFieldChange {
  const SnapshotFieldChange({
    required this.path,
    required this.kind,
    this.before,
    this.after,
  });

  final String path;
  final SnapshotChangeKind kind;
  final Object? before;
  final Object? after;

  Map<String, Object?> toJson() => {
        'path': path,
        'kind': kind.name,
        'before': before,
        'after': after,
      };

  @override
  bool operator ==(Object other) =>
      other is SnapshotFieldChange &&
      other.path == path &&
      other.kind == kind &&
      deepEquals(other.before, before) &&
      deepEquals(other.after, after);

  @override
  int get hashCode => Object.hash(path, kind, before, after);
}

/// Added, removed, or changed timeline entity (track, clip, transition, …).
final class SnapshotEntityChange {
  SnapshotEntityChange({
    required this.kind,
    required this.id,
    required this.path,
    this.before,
    this.after,
    List<SnapshotFieldChange> fields = const [],
  }) : fields = List.unmodifiable(fields);

  final SnapshotChangeKind kind;
  final String id;
  final String path;
  final Map<String, Object?>? before;
  final Map<String, Object?>? after;
  final List<SnapshotFieldChange> fields;

  SnapshotFieldChange? field(String fieldPath) {
    for (final change in fields) {
      if (change.path == fieldPath || change.path.startsWith('$fieldPath/')) {
        return change;
      }
    }
    return null;
  }

  bool hasField(String fieldPath) => field(fieldPath) != null;

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'id': id,
        'path': path,
        if (before != null) 'before': before,
        if (after != null) 'after': after,
        if (fields.isNotEmpty)
          'fields': [for (final field in fields) field.toJson()],
      };
}

/// Aggregate counts for a [ProjectSnapshotDiff].
final class ProjectSnapshotDiffSummary {
  const ProjectSnapshotDiffSummary({
    required this.addedTracks,
    required this.removedTracks,
    required this.changedTracks,
    required this.addedClips,
    required this.removedClips,
    required this.changedClips,
    required this.addedTransitions,
    required this.removedTransitions,
    required this.changedTransitions,
    required this.addedGaps,
    required this.removedGaps,
    required this.changedGaps,
    required this.addedMarkers,
    required this.removedMarkers,
    required this.changedMarkers,
    required this.changedTimelineFields,
    required this.changedProConfigFields,
  });

  final int addedTracks;
  final int removedTracks;
  final int changedTracks;
  final int addedClips;
  final int removedClips;
  final int changedClips;
  final int addedTransitions;
  final int removedTransitions;
  final int changedTransitions;
  final int addedGaps;
  final int removedGaps;
  final int changedGaps;
  final int addedMarkers;
  final int removedMarkers;
  final int changedMarkers;
  final int changedTimelineFields;
  final int changedProConfigFields;

  int get totalChanges =>
      addedTracks +
      removedTracks +
      changedTracks +
      addedClips +
      removedClips +
      changedClips +
      addedTransitions +
      removedTransitions +
      changedTransitions +
      addedGaps +
      removedGaps +
      changedGaps +
      addedMarkers +
      removedMarkers +
      changedMarkers +
      changedTimelineFields +
      changedProConfigFields;

  Map<String, int> toJson() => {
        'addedTracks': addedTracks,
        'removedTracks': removedTracks,
        'changedTracks': changedTracks,
        'addedClips': addedClips,
        'removedClips': removedClips,
        'changedClips': changedClips,
        'addedTransitions': addedTransitions,
        'removedTransitions': removedTransitions,
        'changedTransitions': changedTransitions,
        'addedGaps': addedGaps,
        'removedGaps': removedGaps,
        'changedGaps': changedGaps,
        'addedMarkers': addedMarkers,
        'removedMarkers': removedMarkers,
        'changedMarkers': changedMarkers,
        'changedTimelineFields': changedTimelineFields,
        'changedProConfigFields': changedProConfigFields,
        'totalChanges': totalChanges,
      };
}

/// Structured difference between two project snapshots (or a live project).
final class ProjectSnapshotDiff {
  ProjectSnapshotDiff({
    List<SnapshotFieldChange> timelineFields = const [],
    List<SnapshotEntityChange> tracks = const [],
    List<SnapshotEntityChange> clips = const [],
    List<SnapshotEntityChange> transitions = const [],
    List<SnapshotEntityChange> gaps = const [],
    List<SnapshotEntityChange> markers = const [],
    List<SnapshotFieldChange> proConfig = const [],
  })  : timelineFields = List.unmodifiable(timelineFields),
        tracks = List.unmodifiable(tracks),
        clips = List.unmodifiable(clips),
        transitions = List.unmodifiable(transitions),
        gaps = List.unmodifiable(gaps),
        markers = List.unmodifiable(markers),
        proConfig = List.unmodifiable(proConfig);

  final List<SnapshotFieldChange> timelineFields;
  final List<SnapshotEntityChange> tracks;
  final List<SnapshotEntityChange> clips;
  final List<SnapshotEntityChange> transitions;
  final List<SnapshotEntityChange> gaps;
  final List<SnapshotEntityChange> markers;
  final List<SnapshotFieldChange> proConfig;

  bool get isEmpty =>
      timelineFields.isEmpty &&
      tracks.isEmpty &&
      clips.isEmpty &&
      transitions.isEmpty &&
      gaps.isEmpty &&
      markers.isEmpty &&
      proConfig.isEmpty;

  ProjectSnapshotDiffSummary get summary => ProjectSnapshotDiffSummary(
        addedTracks: _count(tracks, SnapshotChangeKind.added),
        removedTracks: _count(tracks, SnapshotChangeKind.removed),
        changedTracks: _count(tracks, SnapshotChangeKind.changed),
        addedClips: _count(clips, SnapshotChangeKind.added),
        removedClips: _count(clips, SnapshotChangeKind.removed),
        changedClips: _count(clips, SnapshotChangeKind.changed),
        addedTransitions: _count(transitions, SnapshotChangeKind.added),
        removedTransitions: _count(transitions, SnapshotChangeKind.removed),
        changedTransitions: _count(transitions, SnapshotChangeKind.changed),
        addedGaps: _count(gaps, SnapshotChangeKind.added),
        removedGaps: _count(gaps, SnapshotChangeKind.removed),
        changedGaps: _count(gaps, SnapshotChangeKind.changed),
        addedMarkers: _count(markers, SnapshotChangeKind.added),
        removedMarkers: _count(markers, SnapshotChangeKind.removed),
        changedMarkers: _count(markers, SnapshotChangeKind.changed),
        changedTimelineFields: timelineFields.length,
        changedProConfigFields: proConfig.length,
      );

  SnapshotEntityChange? clip(String id) => _entity(clips, id);

  SnapshotEntityChange? track(String id) => _entity(tracks, id);

  SnapshotEntityChange? transition(String id) => _entity(transitions, id);

  SnapshotEntityChange? marker(String id) => _entity(markers, id);

  SnapshotFieldChange? proConfigField(String path) {
    for (final change in proConfig) {
      if (change.path == path || change.path.startsWith('$path/')) {
        return change;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'timelineFields': [
          for (final field in timelineFields) field.toJson(),
        ],
        'tracks': [for (final change in tracks) change.toJson()],
        'clips': [for (final change in clips) change.toJson()],
        'transitions': [for (final change in transitions) change.toJson()],
        'gaps': [for (final change in gaps) change.toJson()],
        'markers': [for (final change in markers) change.toJson()],
        'proConfig': [for (final field in proConfig) field.toJson()],
        'summary': summary.toJson(),
      };
}

/// Immutable lightweight snapshot of a timeline + professional config.
final class ProjectSnapshot {
  ProjectSnapshot({
    required this.id,
    required this.timestamp,
    required this.description,
    required InterchangeTimeline timeline,
    Map<String, Object?> proConfig = const {},
    List<MediaRelinkHint>? mediaReferences,
    String? contentChecksum,
  })  : timeline = cloneTimeline(timeline),
        proConfig = freezeMap(proConfig),
        mediaReferences = List.unmodifiable(
          mediaReferences ?? extractMediaHints(timeline),
        ),
        contentChecksum =
            contentChecksum ?? checksumFor(timeline, freezeMap(proConfig));

  final String id;
  final String timestamp;
  final String description;
  final InterchangeTimeline timeline;
  final Map<String, Object?> proConfig;
  final List<MediaRelinkHint> mediaReferences;
  final String contentChecksum;

  bool get hasExternalMedia => mediaReferences.isNotEmpty;

  Map<String, Object?> toJson() => {
        'id': id,
        'timestamp': timestamp,
        'description': description,
        'contentChecksum': contentChecksum,
        'timeline': timeline.toJson(),
        'proConfig': proConfig,
        'mediaReferences': [
          for (final hint in mediaReferences) hint.toJson(),
        ],
      };

  factory ProjectSnapshot.fromJson(Map<String, Object?> json) {
    final timeline = cloneTimeline(
      InterchangeTimeline.fromJson(
        asJsonMap(json['timeline'], context: 'timeline'),
      ),
    );
    final proConfig = json['proConfig'] == null
        ? <String, Object?>{}
        : freezeMap(asJsonMap(json['proConfig'], context: 'proConfig'));
    final checksum = json['contentChecksum'] as String?;
    final expected = checksumFor(timeline, proConfig);
    if (checksum != null && checksum != expected) {
      throw FormatException(
        'snapshot checksum mismatch for ${json['id']}: '
        'documented $checksum, computed $expected',
      );
    }
    return ProjectSnapshot(
      id: requireNonEmpty('${json['id'] ?? ''}', 'id'),
      timestamp: canonicalizeTimestamp(
            json['timestamp'] as String?,
            context: 'timestamp',
          ) ??
          (throw const FormatException('snapshot is missing timestamp')),
      description: json['description'] as String? ??
          json['note'] as String? ??
          '',
      timeline: timeline,
      proConfig: proConfig,
      mediaReferences: _hintsFromJson(json['mediaReferences']),
      contentChecksum: expected,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ProjectSnapshot &&
      other.id == id &&
      other.timestamp == timestamp &&
      other.description == description &&
      other.timeline == timeline &&
      deepEquals(other.proConfig, proConfig) &&
      other.contentChecksum == contentChecksum;

  @override
  int get hashCode =>
      Object.hash(id, timestamp, description, timeline, contentChecksum);
}

/// Result of rolling a project back to a stored snapshot.
final class ProjectRollbackResult {
  ProjectRollbackResult({
    required this.snapshotId,
    required InterchangeTimeline timeline,
    required Map<String, Object?> proConfig,
    required List<MediaRelinkHint> mediaReferences,
    this.boundaryNote = mediaRelinkBoundaryNote,
  })  : timeline = cloneTimeline(timeline),
        proConfig = freezeMap(proConfig),
        mediaReferences = List.unmodifiable(mediaReferences);

  final String snapshotId;
  final InterchangeTimeline timeline;
  final Map<String, Object?> proConfig;
  final List<MediaRelinkHint> mediaReferences;
  final String boundaryNote;

  /// Snapshots never restore binary media; callers must Relink when
  /// the recovered timeline still references external assets.
  bool get requiresMediaRelink => mediaReferences.isNotEmpty;

  Map<String, Object?> toJson() => {
        'snapshotId': snapshotId,
        'requiresMediaRelink': requiresMediaRelink,
        'boundaryNote': boundaryNote,
        'mediaReferences': [
          for (final hint in mediaReferences) hint.toJson(),
        ],
        'timeline': timeline.toJson(),
        'proConfig': proConfig,
      };
}

/// Structured import of a snapshot collection.
final class ProjectSnapshotImportResult {
  const ProjectSnapshotImportResult({
    required this.snapshots,
    required this.warnings,
  });

  final List<ProjectSnapshot> snapshots;
  final List<InterchangeWarning> warnings;

  bool get ok => !hasErrors;
  bool get hasErrors =>
      warnings.any((warning) => warning.severity == WarningSeverity.error);
}

/// Registry of immutable project snapshots with diff and rollback.
final class ProjectSnapshotManager {
  ProjectSnapshotManager();

  final Map<String, ProjectSnapshot> _byId = {};
  int _nextSerial = 1;

  int get length => _byId.length;

  bool get isEmpty => _byId.isEmpty;

  ProjectSnapshot? get(String id) => _byId[id];

  /// Snapshots ordered by timestamp, then by stable id.
  List<ProjectSnapshot> list() {
    final snapshots = _byId.values.toList()
      ..sort((a, b) {
        final byTime = a.timestamp.compareTo(b.timestamp);
        if (byTime != 0) {
          return byTime;
        }
        return a.id.compareTo(b.id);
      });
    return List.unmodifiable(snapshots);
  }

  ProjectSnapshot create({
    String? id,
    String? timestamp,
    String description = '',
    String note = '',
    required InterchangeTimeline timeline,
    Map<String, Object?> proConfig = const {},
  }) {
    final snapshot = ProjectSnapshot(
      id: id ?? _allocateId(),
      timestamp: canonicalizeTimestamp(
            timestamp,
            context: 'timestamp',
          ) ??
          DateTime.now().toUtc().toIso8601String(),
      description: description.isNotEmpty ? description : note,
      timeline: timeline,
      proConfig: proConfig,
    );
    if (_byId.containsKey(snapshot.id)) {
      throw ArgumentError('snapshot id already exists: ${snapshot.id}');
    }
    _byId[snapshot.id] = snapshot;
    return snapshot;
  }

  bool remove(String id) => _byId.remove(id) != null;

  void clear() => _byId.clear();

  ProjectSnapshotDiff diff(String fromId, String toId) {
    return diffSnapshots(_require(fromId), _require(toId));
  }

  ProjectSnapshotDiff diffAgainstCurrent({
    required String snapshotId,
    required InterchangeTimeline currentTimeline,
    Map<String, Object?> currentProConfig = const {},
  }) {
    return compareProject(
      beforeTimeline: _require(snapshotId).timeline,
      beforeProConfig: _require(snapshotId).proConfig,
      afterTimeline: currentTimeline,
      afterProConfig: currentProConfig,
    );
  }

  ProjectSnapshotDiff diffSnapshots(ProjectSnapshot from, ProjectSnapshot to) {
    return compareProject(
      beforeTimeline: from.timeline,
      beforeProConfig: from.proConfig,
      afterTimeline: to.timeline,
      afterProConfig: to.proConfig,
    );
  }

  /// Compare two live project states without first creating snapshots.
  static ProjectSnapshotDiff compareProject({
    required InterchangeTimeline beforeTimeline,
    Map<String, Object?> beforeProConfig = const {},
    required InterchangeTimeline afterTimeline,
    Map<String, Object?> afterProConfig = const {},
  }) {
    return ProjectSnapshotDiff(
      timelineFields: _diffMaps(
        _timelineIdentity(beforeTimeline),
        _timelineIdentity(afterTimeline),
      ),
      tracks: _diffEntities(
        _trackFields(beforeTimeline),
        _trackFields(afterTimeline),
        pathPrefix: 'tracks',
        compareKeys: const ['name', 'kind', 'enabled', 'locked'],
      ),
      clips: _diffEntities(
        _clipFields(beforeTimeline),
        _clipFields(afterTimeline),
        pathPrefix: 'clips',
      ),
      transitions: _diffEntities(
        _transitionFields(beforeTimeline),
        _transitionFields(afterTimeline),
        pathPrefix: 'transitions',
      ),
      gaps: _diffEntities(
        _gapFields(beforeTimeline),
        _gapFields(afterTimeline),
        pathPrefix: 'gaps',
      ),
      markers: _diffEntities(
        _markerFields(beforeTimeline),
        _markerFields(afterTimeline),
        pathPrefix: 'markers',
      ),
      proConfig: _diffMaps(
        freezeMap(beforeProConfig),
        freezeMap(afterProConfig),
      ),
    );
  }

  ProjectRollbackResult rollbackTo(String snapshotId) {
    final snapshot = _require(snapshotId);
    return ProjectRollbackResult(
      snapshotId: snapshot.id,
      timeline: snapshot.timeline,
      proConfig: snapshot.proConfig,
      mediaReferences: snapshot.mediaReferences,
    );
  }

  String exportJson() => '${canonicalJson(_documentJson())}\n';

  ProjectSnapshotImportResult importJson(
    String document, {
    bool replace = true,
  }) {
    final result = parseJson(document);
    if (result.ok) {
      if (replace) {
        _byId.clear();
      }
      for (final snapshot in result.snapshots) {
        if (!replace && _byId.containsKey(snapshot.id)) {
          throw ArgumentError('snapshot id already exists: ${snapshot.id}');
        }
        _byId[snapshot.id] = snapshot;
      }
    }
    return result;
  }

  static ProjectSnapshotImportResult parseJson(String document) {
    final warnings = <InterchangeWarning>[];
    try {
      final decoded = jsonDecode(document);
      if (decoded is! Map) {
        return ProjectSnapshotImportResult(
          snapshots: const [],
          warnings: [
            const InterchangeWarning(
              code: InterchangeWarningCode.snapshotInvalidDocument,
              severity: WarningSeverity.error,
              message: 'Project snapshot document must be a JSON object.',
            ),
          ],
        );
      }
      final json = asJsonMap(decoded);
      if (json['schema'] != projectSnapshotSchema) {
        warnings.add(
          InterchangeWarning(
            code: InterchangeWarningCode.snapshotInvalidDocument,
            severity: json['schema'] == null
                ? WarningSeverity.error
                : WarningSeverity.warning,
            message: 'Unexpected project snapshot schema: ${json['schema']}.',
            feature: 'schema',
          ),
        );
        if (json['schema'] == null) {
          return ProjectSnapshotImportResult(
            snapshots: const [],
            warnings: List.unmodifiable(warnings),
          );
        }
      }
      final raw = json['snapshots'];
      if (raw is! List) {
        warnings.add(
          const InterchangeWarning(
            code: InterchangeWarningCode.snapshotInvalidDocument,
            severity: WarningSeverity.error,
            message: 'snapshots must be a JSON array.',
            feature: 'snapshots',
          ),
        );
        return ProjectSnapshotImportResult(
          snapshots: const [],
          warnings: List.unmodifiable(warnings),
        );
      }
      final snapshots = <ProjectSnapshot>[];
      final seen = <String>{};
      for (var i = 0; i < raw.length; i++) {
        try {
          final snapshot = ProjectSnapshot.fromJson(
            asJsonMap(raw[i], context: 'snapshots[$i]'),
          );
          if (!seen.add(snapshot.id)) {
            throw FormatException('duplicate snapshot id: ${snapshot.id}');
          }
          snapshots.add(snapshot);
        } on FormatException catch (error) {
          final mismatch = error.message.contains('checksum mismatch');
          warnings.add(
            InterchangeWarning(
              code: mismatch
                  ? InterchangeWarningCode.snapshotChecksumMismatch
                  : InterchangeWarningCode.snapshotInvalidDocument,
              severity: WarningSeverity.error,
              message: error.message,
              feature: 'snapshots[$i]',
            ),
          );
        } on ArgumentError catch (error) {
          warnings.add(
            InterchangeWarning(
              code: InterchangeWarningCode.snapshotInvalidDocument,
              severity: WarningSeverity.error,
              message: '${error.message}',
              feature: 'snapshots[$i]',
            ),
          );
        }
      }
      snapshots.sort((a, b) {
        final byTime = a.timestamp.compareTo(b.timestamp);
        if (byTime != 0) {
          return byTime;
        }
        return a.id.compareTo(b.id);
      });
      return ProjectSnapshotImportResult(
        snapshots: List.unmodifiable(snapshots),
        warnings: List.unmodifiable(warnings),
      );
    } on FormatException catch (error) {
      return ProjectSnapshotImportResult(
        snapshots: const [],
        warnings: [
          InterchangeWarning(
            code: InterchangeWarningCode.snapshotInvalidDocument,
            severity: WarningSeverity.error,
            message: error.message,
          ),
        ],
      );
    }
  }

  Map<String, Object?> _documentJson() => {
        'schema': projectSnapshotSchema,
        'snapshots': [for (final snapshot in list()) snapshot.toJson()],
      };

  String _allocateId() {
    while (true) {
      final id = 'snap-$_nextSerial';
      _nextSerial++;
      if (!_byId.containsKey(id)) {
        return id;
      }
    }
  }

  ProjectSnapshot _require(String id) {
    final existing = _byId[id];
    if (existing == null) {
      throw ArgumentError('unknown snapshot id: $id');
    }
    return existing;
  }
}

InterchangeTimeline cloneTimeline(InterchangeTimeline timeline) {
  return InterchangeTimeline.fromJson(asJsonMap(timeline.toJson()));
}

String checksumFor(
  InterchangeTimeline timeline,
  Map<String, Object?> proConfig,
) {
  return fnv1a64(
    canonicalJson({
      'proConfig': proConfig,
      'timeline': timeline.toJson(),
    }),
  );
}

List<MediaRelinkHint> extractMediaHints(InterchangeTimeline timeline) {
  final hints = <MediaRelinkHint>[];
  for (final track in timeline.tracks) {
    for (final clip in track.clips) {
      final media = clip.media;
      if (media == null) {
        continue;
      }
      if (media.mediaId == null &&
          media.name == null &&
          media.targetUrl == null) {
        continue;
      }
      hints.add(
        MediaRelinkHint(
          mediaId: media.mediaId,
          name: media.name,
          targetUrl: media.targetUrl,
          clipId: clip.id,
          trackId: track.id,
        ),
      );
    }
  }
  hints.sort((a, b) {
    final byTrack = (a.trackId ?? '').compareTo(b.trackId ?? '');
    if (byTrack != 0) {
      return byTrack;
    }
    return (a.clipId ?? '').compareTo(b.clipId ?? '');
  });
  return hints;
}

List<MediaRelinkHint>? _hintsFromJson(Object? raw) {
  if (raw is! List) {
    return null;
  }
  return [
    for (final item in raw)
      MediaRelinkHint.fromJson(asJsonMap(item, context: 'mediaReferences')),
  ];
}

Map<String, Object?> _timelineIdentity(InterchangeTimeline timeline) {
  return {
    'id': timeline.id,
    'name': timeline.name,
    'frameRate': timeline.frameRate.toJson(),
    'startTimecode': timeline.startTimecode?.toFcpxml(),
    'duration': timeline.duration?.toFcpxml(),
    'width': timeline.width,
    'height': timeline.height,
    'metadata': Map<String, String>.from(timeline.metadata),
  };
}

Map<String, Map<String, Object?>> _trackFields(InterchangeTimeline timeline) {
  return {
    for (final track in timeline.tracks)
      track.id: {
        'id': track.id,
        'name': track.name,
        'kind': track.kind.name,
        'enabled': track.enabled,
        'locked': track.locked,
      },
  };
}

Map<String, Map<String, Object?>> _clipFields(InterchangeTimeline timeline) {
  final fields = <String, Map<String, Object?>>{};
  for (final track in timeline.tracks) {
    for (final clip in track.clips) {
      fields[clip.id] = {
        'id': clip.id,
        'trackId': track.id,
        'name': clip.name,
        'timelineStart': clip.timelineStart.toFcpxml(),
        'duration': clip.duration.toFcpxml(),
        'sourceIn': clip.sourceIn.toFcpxml(),
        'sourceOut': clip.sourceOut.toFcpxml(),
        'enabled': clip.enabled,
        'speed': clip.speed.toFcpxml(),
        'media': clip.media?.toJson(),
        'effects': [for (final effect in clip.effects) effect.toJson()],
        'metadata': Map<String, String>.from(clip.metadata),
      };
    }
  }
  return fields;
}

Map<String, Map<String, Object?>> _transitionFields(
  InterchangeTimeline timeline,
) {
  final fields = <String, Map<String, Object?>>{};
  for (final track in timeline.tracks) {
    for (final item in track.transitions) {
      fields[item.id] = {
        'id': item.id,
        'trackId': track.id,
        'name': item.name,
        'transitionType': item.type.name,
        'timelineStart': item.timelineStart.toFcpxml(),
        'duration': item.duration.toFcpxml(),
        'outgoingClipId': item.outgoingClipId,
        'incomingClipId': item.incomingClipId,
        'wipeCode': item.wipeCode,
        'parameters': Map<String, String>.from(item.parameters),
      };
    }
  }
  return fields;
}

Map<String, Map<String, Object?>> _gapFields(InterchangeTimeline timeline) {
  final fields = <String, Map<String, Object?>>{};
  for (final track in timeline.tracks) {
    for (final item in track.items) {
      if (item is! InterchangeGap) {
        continue;
      }
      fields[item.id] = {
        'id': item.id,
        'trackId': track.id,
        'name': item.name,
        'timelineStart': item.timelineStart.toFcpxml(),
        'duration': item.duration.toFcpxml(),
      };
    }
  }
  return fields;
}

Map<String, Map<String, Object?>> _markerFields(InterchangeTimeline timeline) {
  return {
    for (final marker in timeline.markers)
      marker.id: {
        'id': marker.id,
        'time': marker.time.toFcpxml(),
        'name': marker.name,
        'duration': marker.duration?.toFcpxml(),
        'color': marker.color,
        'comment': marker.comment,
        'trackId': marker.trackId,
      },
  };
}

List<SnapshotEntityChange> _diffEntities(
  Map<String, Map<String, Object?>> before,
  Map<String, Map<String, Object?>> after, {
  required String pathPrefix,
  List<String>? compareKeys,
}) {
  final changes = <SnapshotEntityChange>[];
  final ids = {...before.keys, ...after.keys}.toList()..sort();
  for (final id in ids) {
    final left = before[id];
    final right = after[id];
    final path = '$pathPrefix/$id';
    if (left == null) {
      changes.add(
        SnapshotEntityChange(
          kind: SnapshotChangeKind.added,
          id: id,
          path: path,
          after: Map<String, Object?>.from(right!),
        ),
      );
      continue;
    }
    if (right == null) {
      changes.add(
        SnapshotEntityChange(
          kind: SnapshotChangeKind.removed,
          id: id,
          path: path,
          before: Map<String, Object?>.from(left),
        ),
      );
      continue;
    }
    final scopedLeft =
        compareKeys == null ? left : {for (final key in compareKeys) key: left[key]};
    final scopedRight = compareKeys == null
        ? right
        : {for (final key in compareKeys) key: right[key]};
    final fields = _diffMaps(scopedLeft, scopedRight);
    if (fields.isNotEmpty) {
      changes.add(
        SnapshotEntityChange(
          kind: SnapshotChangeKind.changed,
          id: id,
          path: path,
          before: Map<String, Object?>.from(left),
          after: Map<String, Object?>.from(right),
          fields: fields,
        ),
      );
    }
  }
  return changes;
}

List<SnapshotFieldChange> _diffMaps(
  Map<dynamic, dynamic> before,
  Map<dynamic, dynamic> after, {
  String prefix = '',
}) {
  final changes = <SnapshotFieldChange>[];
  void collect(
    Object? value,
    String path,
    SnapshotChangeKind kind,
    List<SnapshotFieldChange> out,
  ) {
    if (value is Map && value.isNotEmpty) {
      final keys = value.keys.map((key) => '$key').toList()..sort();
      for (final key in keys) {
        collect(value[key], '$path/$key', kind, out);
      }
      return;
    }
    if (value is List && value.isNotEmpty) {
      for (var i = 0; i < value.length; i++) {
        collect(value[i], '$path/$i', kind, out);
      }
      return;
    }
    out.add(
      SnapshotFieldChange(
        path: path,
        kind: kind,
        before: kind == SnapshotChangeKind.removed ? value : null,
        after: kind == SnapshotChangeKind.added ? value : null,
      ),
    );
  }

  void walk(Object? left, Object? right, String path) {
    if (deepEquals(left, right)) {
      return;
    }
    if (left is Map && right is Map) {
      final keys = <String>{
        for (final key in left.keys) '$key',
        for (final key in right.keys) '$key',
      }.toList()
        ..sort();
      for (final key in keys) {
        final child = path.isEmpty ? key : '$path/$key';
        final hasLeft = left.containsKey(key);
        final hasRight = right.containsKey(key);
        if (!hasLeft) {
          collect(right[key], child, SnapshotChangeKind.added, changes);
        } else if (!hasRight) {
          collect(left[key], child, SnapshotChangeKind.removed, changes);
        } else {
          walk(left[key], right[key], child);
        }
      }
      return;
    }
    if (left is List && right is List) {
      final n = math.max(left.length, right.length);
      for (var i = 0; i < n; i++) {
        final child = path.isEmpty ? '$i' : '$path/$i';
        if (i >= left.length) {
          collect(right[i], child, SnapshotChangeKind.added, changes);
        } else if (i >= right.length) {
          collect(left[i], child, SnapshotChangeKind.removed, changes);
        } else {
          walk(left[i], right[i], child);
        }
      }
      return;
    }
    final kind = left == null
        ? SnapshotChangeKind.added
        : right == null
            ? SnapshotChangeKind.removed
            : SnapshotChangeKind.changed;
    changes.add(
      SnapshotFieldChange(
        path: path,
        kind: kind,
        before: left,
        after: right,
      ),
    );
  }

  walk(before, after, prefix);
  changes.sort((a, b) => a.path.compareTo(b.path));
  return changes;
}

int _count(List<SnapshotEntityChange> changes, SnapshotChangeKind kind) =>
    changes.where((change) => change.kind == kind).length;

SnapshotEntityChange? _entity(List<SnapshotEntityChange> changes, String id) {
  for (final change in changes) {
    if (change.id == id) {
      return change;
    }
  }
  return null;
}
