/// Pure-Dart Web-safe timeline edit port abstraction and in-memory test port.
library;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'agent_codes.dart';

/// Unified timeline edit port bridged by WorkspaceTimelineEditPort (SDK) and
/// CommandPortTimelineEditPort (workbench) in A4.
abstract interface class TimelineEditPort {
  ProjectDocument get current;
  BigInt get revision;
  bool get supportsCompound;
  Future<ProjectDocument> commit(
    EditOperation op, {
    required BigInt expectedRevision,
  });
  Future<ProjectDocument> undo({required BigInt expectedRevision});
  Future<ProjectDocument> redo({required BigInt expectedRevision});
}

/// In-memory [TimelineEditPort] backed by the official [applyEdit] algebra.
/// Used for Slice A1 tests and Web-safe sandboxes.
final class MemoryTimelineEditPort implements TimelineEditPort {
  MemoryTimelineEditPort(
    ProjectDocument seed, {
    this.supportsCompound = false,
  }) : _current = seed {
    _ingestVersions(seed);
  }

  ProjectDocument _current;
  final List<ProjectDocument> _undo = [];
  final List<ProjectDocument> _redo = [];
  final Map<String, BigInt> _versions = {};
  int _nextId = 0;
  int _commandCount = 0;

  @override
  final bool supportsCompound;

  @override
  ProjectDocument get current => _current;

  @override
  BigInt get revision => _current.revision;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  int get commandCount => _commandCount;

  @override
  Future<ProjectDocument> commit(
    EditOperation op, {
    required BigInt expectedRevision,
  }) async {
    if (_current.revision != expectedRevision) {
      throw const StudioException(revisionConflict);
    }
    final before = _current;
    final after = applyEdit(
      before,
      op,
      nextVersion: _nextVersion,
      newId: () => 'mem-id-${++_nextId}',
    );
    if (after.hash == before.hash) {
      return before;
    }
    final next = after.withTitle(after.title, before.revision + BigInt.one);
    _undo.add(before);
    _redo.clear();
    _current = next;
    _commandCount++;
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

  void _ingestVersions(ProjectDocument doc) {
    void scan(Object? x) {
      if (x is Map) {
        final id = x['id'];
        if (id is String && id.startsWith('mem-id-')) {
          final parsedId = int.tryParse(id.substring('mem-id-'.length));
          if (parsedId != null && parsedId > _nextId) {
            _nextId = parsedId;
          }
        }
        final ver = x['version'];
        if (id is String && ver is String) {
          final parsed = BigInt.tryParse(ver);
          if (parsed != null) {
            final cur = _versions[id];
            if (cur == null || parsed > cur) {
              _versions[id] = parsed;
            }
          }
        }
        for (final v in x.values) {
          scan(v);
        }
      } else if (x is List) {
        for (final v in x) {
          scan(v);
        }
      }
    }

    scan(doc.toJson());
  }
}
