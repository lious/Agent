import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'codes.dart';

/// Web-safe project mutation port used by the collaboration session.
/// Implementations apply one [EditOperation] per call as a single undoable
/// transaction and refuse a mismatched [expectedRevision] with
/// [revisionConflict].
abstract interface class CollabProjectPort {
  ProjectDocument get current;
  bool get canUndo;
  bool get canRedo;
  bool get manualEditingAvailable;

  Future<ProjectDocument> edit(
    EditOperation operation, {
    required BigInt expectedRevision,
  });

  Future<ProjectDocument> undo({required BigInt expectedRevision});

  Future<ProjectDocument> redo({required BigInt expectedRevision});
}

/// In-memory command stack using official [applyEdit], bumping revision once
/// per successful mutation (including undo/redo).
final class MemoryCollabProjectPort implements CollabProjectPort {
  MemoryCollabProjectPort(ProjectDocument seed) : _current = seed {
    _ingestVersions(seed);
  }

  ProjectDocument _current;
  final _undo = <ProjectDocument>[];
  final _redo = <ProjectDocument>[];
  final _versions = <String, BigInt>{};
  var _nextId = 0;

  @override
  ProjectDocument get current => _current;
  @override
  bool get canUndo => _undo.isNotEmpty;
  @override
  bool get canRedo => _redo.isNotEmpty;
  @override
  bool get manualEditingAvailable => true;

  @override
  Future<ProjectDocument> edit(
    EditOperation operation, {
    required BigInt expectedRevision,
  }) async {
    if (_current.revision != expectedRevision) {
      throw const StudioException(revisionConflict);
    }
    final before = _current;
    final after = applyEdit(
      before,
      operation,
      nextVersion: _nextVersion,
      newId: () => 'collab-id-${++_nextId}',
    );
    if (after.hash == before.hash) {
      return before;
    }
    final next = after.withTitle(after.title, before.revision + BigInt.one);
    _undo.add(before);
    _redo.clear();
    _current = next;
    _ingestVersions(next);
    return next;
  }

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) async {
    if (_current.revision != expectedRevision) {
      throw const StudioException(revisionConflict);
    }
    if (_undo.isEmpty) {
      throw const StudioException('NOTHING_TO_UNDO');
    }
    final previous = _undo.removeLast();
    _redo.add(_current);
    _current = previous.withTitle(
      previous.title,
      _current.revision + BigInt.one,
    );
    return _current;
  }

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) async {
    if (_current.revision != expectedRevision) {
      throw const StudioException(revisionConflict);
    }
    if (_redo.isEmpty) {
      throw const StudioException('NOTHING_TO_REDO');
    }
    final next = _redo.removeLast();
    _undo.add(_current);
    _current = next.withTitle(next.title, _current.revision + BigInt.one);
    return _current;
  }

  String _nextVersion(String key) {
    final next = (_versions[key] ?? BigInt.zero) + BigInt.one;
    _versions[key] = next;
    return next.toString();
  }

  void _ingestVersions(ProjectDocument project) {
    final d = project.toJson();
    void take(dynamic raw) {
      if (raw is! Map) return;
      final id = raw['id'];
      final version = raw['version'];
      if (id is String && version is String) {
        final parsed = BigInt.parse(version);
        final known = _versions[id] ?? BigInt.zero;
        if (parsed > known) _versions[id] = parsed;
      }
    }

    for (final sequence in d['sequences'] as List) {
      take(sequence);
      for (final track in (sequence as Map)['tracks'] as List) {
        take(track);
        for (final item in (track as Map)['items'] as List) {
          take(item);
        }
      }
    }
    for (final cue in d['captions'] as List) {
      take(cue);
    }
    for (final marker in d['markers'] as List) {
      take(marker);
    }
  }
}
