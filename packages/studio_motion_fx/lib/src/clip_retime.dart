import 'dart:convert';

/// Error code for an invalid or damaged clip retime (reverse / freeze) config.
const clipRetimeInvalidCode = 'CLIP_RETIME_INVALID';

/// Structured exception thrown by [ClipRetimeSpec] and clip retime parsing so
/// desktop and Web callers can map directly to `StudioException(error.code)`
/// without adding a `studio_contracts` dependency to `studio_motion_fx`.
final class ClipRetimeException implements Exception {
  const ClipRetimeException(this.code, [this.detail])
    : assert(code == clipRetimeInvalidCode);

  final String code;
  final String? detail;

  @override
  String toString() => detail == null
      ? 'ClipRetimeException($code)'
      : 'ClipRetimeException($code: $detail)';
}

/// Whitelist of per-clip professional PEC retime keys carried in
/// `NormalizedTimelineSnapshot.clipRetimeByClipId`.
///
/// Legacy keys `reverse` and `freeze` are intentionally ignored here.
const Set<String> clipRetimeWhitelistKeys = {
  'pecReverse',
  'pecFreeze',
  'preservePitch',
};

Object? _deepCopyJsonValue(Object? value) {
  if (value == null || value is bool || value is num || value is String) {
    return value;
  }
  if (value is List) {
    return [for (final item in value) _deepCopyJsonValue(item)];
  }
  if (value is Map) {
    return <String, dynamic>{
      for (final entry in value.entries)
        '${entry.key}': _deepCopyJsonValue(entry.value),
    };
  }
  return jsonDecode(jsonEncode(value));
}

/// Extract whitelisted per-clip PEC retime configs (`pecReverse` / `pecFreeze`)
/// from a `professionalData['clips']` map.
///
/// Legacy `reverse` / `freeze` keys are ignored. Entries where neither
/// `pecReverse` nor `pecFreeze` is present with a non-`false` value are
/// omitted. Non-bool values are passed through (deep-copied) so parsing fails
/// closed with [clipRetimeInvalidCode]. Returns `null` when no clip qualifies.
Map<String, Map<String, dynamic>>? extractClipRetimeByClipId(
  Object? rawClips, {
  Set<String>? clipIds,
}) {
  if (rawClips is! Map || rawClips.isEmpty) return null;
  final out = <String, Map<String, dynamic>>{};
  for (final entry in rawClips.entries) {
    final key = entry.key;
    final value = entry.value;
    if (key is! String || value is! Map) continue;
    if (clipIds != null && !clipIds.contains(key)) continue;

    final hasReverse =
        value.containsKey('pecReverse') && value['pecReverse'] != false;
    final hasFreeze =
        value.containsKey('pecFreeze') && value['pecFreeze'] != false;
    final hasPreservePitch =
        value.containsKey('preservePitch') && value['preservePitch'] != false;
    if (!hasReverse && !hasFreeze && !hasPreservePitch) continue;

    final copy = <String, dynamic>{};
    for (final field in clipRetimeWhitelistKeys) {
      if (!value.containsKey(field)) continue;
      copy[field] = _deepCopyJsonValue(value[field]);
    }
    if (copy.isNotEmpty) {
      out[key] = copy;
    }
  }
  return out.isEmpty ? null : out;
}

/// Per-clip PEC video picture retime specification (`pecReverse` / `pecFreeze`).
///
/// Affects video picture source-time sampling only; does not alter clip
/// duration, timeline range, audio playback, or motion/mask/adjustment
/// keyframe timeline-local time.
final class ClipRetimeSpec {
  const ClipRetimeSpec({this.reverse = false, this.freeze = false});

  static const ClipRetimeSpec identity = ClipRetimeSpec();

  final bool reverse;
  final bool freeze;

  /// True when neither reverse nor freeze is active.
  bool get isIdentity => !reverse && !freeze;

  /// Parse from a professional per-clip config map.
  ///
  /// Missing or `false` keys are treated as disabled. Any non-bool value for
  /// `pecReverse` or `pecFreeze` fails closed with [ClipRetimeException]
  /// (`CLIP_RETIME_INVALID`). Legacy `reverse` / `freeze` keys are ignored.
  factory ClipRetimeSpec.fromProfessionalClipConfig(Object? raw) {
    if (raw == null) return ClipRetimeSpec.identity;
    if (raw is! Map) {
      throw const ClipRetimeException(
        clipRetimeInvalidCode,
        'clip retime config must be a Map',
      );
    }

    bool parseFlag(String key) {
      if (!raw.containsKey(key)) return false;
      final value = raw[key];
      if (value is bool) return value;
      throw ClipRetimeException(
        clipRetimeInvalidCode,
        '$key must be a bool',
      );
    }

    return ClipRetimeSpec(
      reverse: parseFlag('pecReverse'),
      freeze: parseFlag('pecFreeze'),
    );
  }

  /// Remap a quantized frame index within `[firstFrameIndex, lastFrameIndex]`.
  ///
  /// Freeze takes precedence over reverse when both are true.
  int remapFrameIndex(
    int frameIndex, {
    required int firstFrameIndex,
    required int lastFrameIndex,
  }) {
    if (freeze) return firstFrameIndex;
    if (reverse) return firstFrameIndex + lastFrameIndex - frameIndex;
    return frameIndex;
  }

  /// Remap a quantized timeline time in seconds within `[tFirst, tLast]`.
  ///
  /// Freeze takes precedence over reverse when both are true.
  double remapTimelineSeconds(
    double tq, {
    required double tFirst,
    required double tLast,
  }) {
    if (freeze) return tFirst;
    if (reverse) return tFirst + tLast - tq;
    return tq;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClipRetimeSpec &&
          other.reverse == reverse &&
          other.freeze == freeze;

  @override
  int get hashCode => Object.hash(reverse, freeze);

  @override
  String toString() => 'ClipRetimeSpec(reverse: $reverse, freeze: $freeze)';
}

/// Convenience parser matching [ClipRetimeSpec.fromProfessionalClipConfig].
ClipRetimeSpec parseClipRetimeSpec(Object? raw) =>
    ClipRetimeSpec.fromProfessionalClipConfig(raw);

/// Parse the per-clip `preservePitch` flag from a professional clip config map.
///
/// Missing or `false` returns `false`; `true` returns `true`. Any non-bool
/// value (or non-Map non-null config) fails closed with [ClipRetimeException]
/// ([clipRetimeInvalidCode]).
bool parseClipPreservePitch(Object? raw) {
  if (raw == null) return false;
  if (raw is! Map) {
    throw const ClipRetimeException(
      clipRetimeInvalidCode,
      'clip retime config must be a Map',
    );
  }
  if (!raw.containsKey('preservePitch')) return false;
  final value = raw['preservePitch'];
  if (value is bool) return value;
  throw const ClipRetimeException(
    clipRetimeInvalidCode,
    'preservePitch must be a bool',
  );
}
