import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'codes.dart';

enum CollabTargetKind {
  document,
  projectTitle,
  clip,
  track,
  caption,
  captionsCollection,
  marker,
  markersCollection,
  parameter,
  aiWriteback,
  audioBus,
}

/// A read or write set entry used by the deterministic conflict classifier.
final class CollabTarget {
  const CollabTarget._(this.kind, this.id, this.parameterName, this.range);

  factory CollabTarget.documentWide() =>
      const CollabTarget._(CollabTargetKind.document, null, null, null);

  factory CollabTarget.projectTitle() =>
      const CollabTarget._(CollabTargetKind.projectTitle, 'title', null, null);

  factory CollabTarget.clip(String id) {
    requireId(id);
    return CollabTarget._(CollabTargetKind.clip, id, null, null);
  }

  factory CollabTarget.track(String id) {
    requireId(id);
    return CollabTarget._(CollabTargetKind.track, id, null, null);
  }

  factory CollabTarget.caption(String id, {TimeRange? range}) {
    requireId(id);
    return CollabTarget._(CollabTargetKind.caption, id, null, range);
  }

  factory CollabTarget.captionsCollection() => const CollabTarget._(
    CollabTargetKind.captionsCollection,
    'captions',
    null,
    null,
  );

  factory CollabTarget.marker(String id, {TimeRange? range}) {
    requireId(id);
    return CollabTarget._(CollabTargetKind.marker, id, null, range);
  }

  factory CollabTarget.markersCollection() => const CollabTarget._(
    CollabTargetKind.markersCollection,
    'markers',
    null,
    null,
  );

  factory CollabTarget.parameter(String ownerId, String name) {
    requireId(ownerId);
    if (name.isEmpty) {
      throw const StudioException('INVALID_ID');
    }
    return CollabTarget._(CollabTargetKind.parameter, ownerId, name, null);
  }

  factory CollabTarget.aiWriteback({String? id, TimeRange? range}) {
    if (id != null) requireId(id);
    return CollabTarget._(CollabTargetKind.aiWriteback, id, null, range);
  }

  factory CollabTarget.audioBus(String id) {
    requireId(id);
    return CollabTarget._(CollabTargetKind.audioBus, id, null, null);
  }

  final CollabTargetKind kind;
  final String? id;
  final String? parameterName;
  final TimeRange? range;

  String get fingerprint {
    final rangeKey = range == null
        ? ''
        : '${range!.start.toJson()}-${range!.duration.toJson()}';
    return '${kind.name}:${id ?? ''}:${parameterName ?? ''}:$rangeKey';
  }

  /// Deterministic overlap. Structural clip edits conflict with each other on
  /// the same clip; parameter edits only conflict on the same parameter name;
  /// a structural clip edit does not overlap a parameter edit on that clip.
  /// Caption and AI-writeback targets overlap on the same id or range.
  /// A collection target overlaps every item in that collection.
  /// `document` overlaps everything (unknown operations).
  bool overlaps(CollabTarget other) {
    if (kind == CollabTargetKind.document ||
        other.kind == CollabTargetKind.document) {
      return true;
    }
    if (kind == CollabTargetKind.projectTitle &&
        other.kind == CollabTargetKind.projectTitle) {
      return true;
    }
    if (_captionFamily && other._captionFamily) {
      if (_isCollection(kind) || _isCollection(other.kind)) return true;
      if (id != null && id == other.id) return true;
      if (range != null && other.range != null && range!.overlaps(other.range!)) {
        return true;
      }
      return false;
    }
    if (_markerFamily && other._markerFamily) {
      if (_isCollection(kind) || _isCollection(other.kind)) return true;
      return id != null && id == other.id;
    }
    if (kind == CollabTargetKind.clip && other.kind == CollabTargetKind.clip) {
      return id == other.id;
    }
    if (kind == CollabTargetKind.track && other.kind == CollabTargetKind.track) {
      return id == other.id;
    }
    if (kind == CollabTargetKind.audioBus &&
        other.kind == CollabTargetKind.audioBus) {
      return id == other.id;
    }
    if (kind == CollabTargetKind.parameter &&
        other.kind == CollabTargetKind.parameter) {
      return id == other.id && parameterName == other.parameterName;
    }
    return false;
  }

  bool get _captionFamily =>
      kind == CollabTargetKind.caption ||
      kind == CollabTargetKind.captionsCollection ||
      kind == CollabTargetKind.aiWriteback;

  bool get _markerFamily =>
      kind == CollabTargetKind.marker ||
      kind == CollabTargetKind.markersCollection;

  static bool _isCollection(CollabTargetKind kind) =>
      kind == CollabTargetKind.captionsCollection ||
      kind == CollabTargetKind.markersCollection;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    if (id != null) 'id': id,
    if (parameterName != null) 'parameterName': parameterName,
    if (range != null)
      'range': {
        'start': range!.start.toJson(),
        'duration': range!.duration.toJson(),
      },
  };

  factory CollabTarget.fromJson(Map<String, dynamic> json) {
    final kind = CollabTargetKind.values.byName(json['kind'] as String);
    TimeRange? range;
    final rawRange = json['range'];
    if (rawRange is Map) {
      range = TimeRange(
        Q.fromJson(Map<String, dynamic>.from(rawRange['start'] as Map)),
        Q.fromJson(Map<String, dynamic>.from(rawRange['duration'] as Map)),
      );
    }
    return CollabTarget._(
      kind,
      json['id'] as String?,
      json['parameterName'] as String?,
      range,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CollabTarget && fingerprint == other.fingerprint;

  @override
  int get hashCode => fingerprint.hashCode;

  @override
  String toString() => fingerprint;
}

String overlapCode(CollabTarget a, CollabTarget b) {
  if (a.kind == CollabTargetKind.aiWriteback ||
      b.kind == CollabTargetKind.aiWriteback) {
    // Manual vs automatic writeback on the same caption/range is a lock, not
    // an automatic overwrite.
    if (a.kind == CollabTargetKind.caption ||
        b.kind == CollabTargetKind.caption ||
        a.kind == CollabTargetKind.captionsCollection ||
        b.kind == CollabTargetKind.captionsCollection) {
      return fieldLocked;
    }
  }
  if (a.range != null &&
      b.range != null &&
      a.range!.overlaps(b.range!) &&
      (a.id != b.id || a.id == null)) {
    return rangeOverlap;
  }
  return targetOverlap;
}
