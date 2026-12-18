part of 'edit_algebra.dart';

/// PEC G16: reversible sequence canvas background edit command.
///
/// Admits only opaque [r, g, b, 1] values accepted by the G15 render
/// admission [parseOpaqueSequenceBackgroundRgba]; transparent (a != 1),
/// out-of-range, non-finite or wrong-length values are refused fail-closed
/// with TIMELINE_BACKGROUND_UNSUPPORTED. The stored document value is the
/// caller's raw 4-tuple (quantization happens only on the render side).
final class SetSequenceBackgroundRgba extends EditOperation {
  SetSequenceBackgroundRgba(this.sequenceId, List<num> rgba)
    : rgba = List<num>.unmodifiable(rgba);

  final String sequenceId;
  final List<num> rgba;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'setSequenceBackgroundRgba',
    'sequenceId': sequenceId,
    'rgba': [...rgba],
  };
}

ProjectDocument _setSequenceBackgroundRgba(
  ProjectDocument before,
  SetSequenceBackgroundRgba operation,
  VersionAllocator nextVersion,
) {
  if (parseOpaqueSequenceBackgroundRgba(operation.rgba) == null) {
    throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');
  }
  final d = before.toJson();
  final seq = d['sequences'][0] as Map;
  if (operation.sequenceId != seq['id']) {
    throw const StudioException('PARENT_MISMATCH');
  }
  final current = seq['backgroundRGBA'];
  final next = operation.rgba;
  if (current is List &&
      current.length == next.length &&
      Iterable<int>.generate(next.length)
          .every((i) => current[i] is num && current[i] == next[i])) {
    return before;
  }
  seq['backgroundRGBA'] = <num>[...next];
  // Changing the sequence definition allocates a new sequence version
  // (repository otherwise reports IMMUTABLE_VERSION_CONFLICT).
  seq['version'] = nextVersion(seq['id'] as String);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}
