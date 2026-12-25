/// Package-internal helpers for ProjectDocument hot-path caching and
/// deferred CompoundEditOperation batch validation.
///
/// NOT exported from `studio_document.dart`. Callers holding a read-only
/// view MUST NEVER mutate it.
library;

import 'package:json_canonicalizer/json_canonicalizer.dart';

final Expando<Map<String, dynamic>> internalDecodedCache =
    Expando<Map<String, dynamic>>('ProjectDocument.decoded');

final Expando<bool> internalDeferredFlag =
    Expando<bool>('ProjectDocument.deferred');

final Expando<bool> internalLocalWritableVerified =
    Expando<bool>('ProjectDocument.localWritable');

int _compoundBatchDepth = 0;

bool get isInCompoundBatch => _compoundBatchDepth > 0;

T runCompoundBatch<T>(T Function() body) {
  _compoundBatchDepth++;
  try {
    return body();
  } finally {
    _compoundBatchDepth--;
  }
}

dynamic deepCopyJsonValue(dynamic value) {
  if (value is Map<String, dynamic>) {
    return deepCopyJsonMap(value);
  }
  if (value is Map) {
    final out = <String, dynamic>{};
    value.forEach((key, v) {
      out[key as String] = deepCopyJsonValue(v);
    });
    return out;
  }
  if (value is List) {
    return List<dynamic>.generate(
      value.length,
      (i) => deepCopyJsonValue(value[i]),
    );
  }
  return value;
}

Map<String, dynamic> deepCopyJsonMap(Map<String, dynamic> map) {
  final out = <String, dynamic>{};
  map.forEach((key, value) {
    out[key] = deepCopyJsonValue(value);
  });
  return out;
}

/// Replaces a single top-level ASCII string field in an RFC-8785 canonical JSON
/// object string without re-canonicalizing the rest of the document.
///
/// Both [oldValue] and [newValue] must be plain unescaped ASCII (e.g. decimal
/// revision digits). Returns `null` if the field is not found at depth 1 or
/// does not match [oldValue] verbatim, allowing the caller to fall back to
/// full `ProjectDocument.fromJson`.
String? replaceTopLevelAsciiStringField(
  String canonical,
  String key,
  String oldValue,
  String newValue,
) {
  final len = canonical.length;
  if (len < 2 || canonical.codeUnitAt(0) != 0x7B || canonical.codeUnitAt(len - 1) != 0x7D) {
    return null;
  }
  int skipString(int start) {
    var j = start + 1;
    while (j < len) {
      final c = canonical.codeUnitAt(j);
      if (c == 0x5C) {
        j += 2;
        continue;
      }
      if (c == 0x22) return j + 1;
      j++;
    }
    return -1;
  }

  var i = 1;
  while (i < len - 1) {
    if (canonical.codeUnitAt(i) != 0x22) return null;
    final keyEnd = skipString(i);
    if (keyEnd < 0 || keyEnd >= len || canonical.codeUnitAt(keyEnd) != 0x3A) {
      return null;
    }
    final keyMatches =
        (keyEnd - i - 2) == key.length && canonical.startsWith(key, i + 1);
    final valStart = keyEnd + 1;
    if (valStart >= len) return null;
    if (keyMatches) {
      if (canonical.codeUnitAt(valStart) != 0x22) return null;
      final valEnd = skipString(valStart);
      if (valEnd < 0) return null;
      if ((valEnd - valStart - 2) != oldValue.length ||
          !canonical.startsWith(oldValue, valStart + 1)) {
        return null;
      }
      return '${canonical.substring(0, valStart + 1)}$newValue${canonical.substring(valEnd - 1)}';
    }
    final vc = canonical.codeUnitAt(valStart);
    var next = valStart;
    if (vc == 0x22) {
      next = skipString(valStart);
      if (next < 0) return null;
    } else if (vc == 0x7B || vc == 0x5B) {
      var depth = 1;
      next = valStart + 1;
      while (next < len && depth > 0) {
        final c = canonical.codeUnitAt(next);
        if (c == 0x22) {
          next = skipString(next);
          if (next < 0) return null;
          continue;
        }
        if (c == 0x7B || c == 0x5B) {
          depth++;
        } else if (c == 0x7D || c == 0x5D) {
          depth--;
        }
        next++;
      }
      if (depth != 0) return null;
    } else {
      while (next < len) {
        final c = canonical.codeUnitAt(next);
        if (c == 0x2C || c == 0x7D) break;
        next++;
      }
    }
    if (next < len && canonical.codeUnitAt(next) == 0x2C) {
      i = next + 1;
    } else {
      break;
    }
  }
  return null;
}

/// U8d: structural deep equality of two decoded JSON values whose result is
/// exactly `canonicalize(a) == canonicalize(b)` (RFC 8785), without building
/// either canonical string.
///
/// Numbers follow the canonicalizer's ECMAScript normalization: `int` and
/// `double` compare by IEEE-754 double value, `+0`/`-0` are equal, and an `int`
/// that is not exactly representable as a double is rejected exactly as
/// [canonicalize] rejects it. Map key order is irrelevant; List order matters.
bool jsonValuesDeepEqual(dynamic a, dynamic b) {
  if (identical(a, b)) return true;
  if (a is Map) {
    if (b is! Map || a.length != b.length) return false;
    for (final entry in a.entries) {
      final key = entry.key;
      if (!b.containsKey(key)) return false;
      if (!jsonValuesDeepEqual(entry.value, b[key])) return false;
    }
    return true;
  }
  if (a is List) {
    if (b is! List || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!jsonValuesDeepEqual(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is num) {
    if (b is! num) return false;
    final da = _canonicalDouble(a);
    final db = _canonicalDouble(b);
    // `==` treats +0 and -0 as equal, matching the canonical "0".
    return da == db;
  }
  if (b is Map || b is List || b is num) return false;
  return a == b;
}

double _canonicalDouble(num value) {
  final d = value.toDouble();
  if (value is int && (!d.isFinite || d.toInt() != value)) {
    // Delegate to the canonicalizer so the exact same rejection is raised.
    canonicalize(value);
  }
  if (!d.isFinite) {
    canonicalize(value);
  }
  return d;
}

// ---------------------------------------------------------------------------
// U8e: Compound batch exclusive path-copy & batch-owned map reuse helpers.
// ---------------------------------------------------------------------------

final Expando<bool> _batchOwnedMaps = Expando<bool>('CompoundBatch.ownedMap');

/// Declared mutation footprint for `SetClipOpacity` inside a compound batch,
/// enabling `requireLocalEditingWritable` to re-verify only the modified clip
/// and opacity effect while reusing the parent document's verified admission
/// for all untouched subtrees. Any missing or uncertain precondition falls back
/// fail-closed to the full scan.
final class SetClipOpacityFootprint {
  const SetClipOpacityFootprint({
    required this.parent,
    required this.trackIndex,
    required this.clipIndex,
    required this.clipId,
    required this.effectId,
  });

  final Object parent;
  final int trackIndex;
  final int clipIndex;
  final String clipId;
  final String effectId;
}

final Expando<SetClipOpacityFootprint> internalOpacityFootprint =
    Expando<SetClipOpacityFootprint>('ProjectDocument.opacityFootprint');

int _u8eSetOpacityPathCopies = 0;
int _u8eBatchOwnedMapSkips = 0;
int _u8eAdmissionCalls = 0;
int _u8eAdmissionFastPathHits = 0;
int _u8eAdmissionFullScans = 0;

int get u8eSetOpacityPathCopies => _u8eSetOpacityPathCopies;
int get u8eBatchOwnedMapSkips => _u8eBatchOwnedMapSkips;
int get u8eAdmissionCalls => _u8eAdmissionCalls;
int get u8eAdmissionFastPathHits => _u8eAdmissionFastPathHits;
int get u8eAdmissionFullScans => _u8eAdmissionFullScans;

void recordU8eAdmissionCall() {
  _u8eAdmissionCalls++;
}

void recordU8eAdmissionFastPathHit() {
  _u8eAdmissionFastPathHits++;
}

void recordU8eAdmissionFullScan() {
  _u8eAdmissionFullScans++;
}

void resetU8eHotpathDiagnostics() {
  _u8eSetOpacityPathCopies = 0;
  _u8eBatchOwnedMapSkips = 0;
  _u8eAdmissionCalls = 0;
  _u8eAdmissionFastPathHits = 0;
  _u8eAdmissionFullScans = 0;
}

void markBatchOwnedMap(Map<String, dynamic> map) {
  if (isInCompoundBatch) {
    _batchOwnedMaps[map] = true;
  }
}

bool consumeBatchOwnedMap(Map<String, dynamic> map) {
  if (isInCompoundBatch && _batchOwnedMaps[map] == true) {
    _batchOwnedMaps[map] = null;
    _u8eBatchOwnedMapSkips++;
    return true;
  }
  return false;
}

/// Copy-on-write spine copy for SetClipOpacity inside a compound batch.
///
/// Never mutates [sourceRoot] or any nested container reachable from it;
/// only the modified spine (root, sequences, sequences[0], tracks, track,
/// items, clip, clip.effectIds, root.effects) is shallow-copied and updated.
/// Marks the returned root map as batch-owned so `ProjectDocument.fromJson`
/// inside `isInCompoundBatch` skips the redundant second deep copy.
Map<String, dynamic> pathCopyClipOpacityRoot({
  required Map<String, dynamic> sourceRoot,
  required int trackIndex,
  required int clipIndex,
  required String effectId,
  required Map<String, dynamic> nextEffect,
  required String nextClipVersion,
  required String nextSequenceVersion,
}) {
  final nextRoot = Map<String, dynamic>.of(sourceRoot);
  final srcSequences = sourceRoot['sequences'] as List;
  final nextSequences = List<dynamic>.of(srcSequences);
  final srcSeq = Map<String, dynamic>.of(srcSequences[0] as Map<String, dynamic>);
  final srcTracks = srcSeq['tracks'] as List;
  final nextTracks = List<dynamic>.of(srcTracks);
  final nextTrack = Map<String, dynamic>.of(srcTracks[trackIndex] as Map<String, dynamic>);
  final srcItems = nextTrack['items'] as List;
  final nextItems = List<dynamic>.of(srcItems);
  final nextClip = Map<String, dynamic>.of(srcItems[clipIndex] as Map<String, dynamic>);

  final oldEffectIds = nextClip['effectIds'] as List;
  nextClip['effectIds'] = <dynamic>[
    for (final i in oldEffectIds)
      if (i != effectId) i,
    effectId,
  ];
  nextClip['version'] = nextClipVersion;
  nextItems[clipIndex] = nextClip;
  nextTrack['items'] = nextItems;
  nextTracks[trackIndex] = nextTrack;
  srcSeq['tracks'] = nextTracks;
  srcSeq['version'] = nextSequenceVersion;
  nextSequences[0] = srcSeq;
  nextRoot['sequences'] = nextSequences;

  final oldEffects = sourceRoot['effects'] as List;
  nextRoot['effects'] = <dynamic>[
    for (final old in oldEffects)
      if ((old as Map)['id'] != effectId) old,
    nextEffect,
  ];

  _u8eSetOpacityPathCopies++;
  markBatchOwnedMap(nextRoot);
  return nextRoot;
}
