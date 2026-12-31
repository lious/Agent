/// Pure-Dart, Web-safe transition conflict scanning and sequential removal.
///
/// Covers all 10 transition kinds:
/// - `transitions[]`: `dissolve` (removable) and `audioEqualPower` (non-removable).
/// - `effects[]`: `lumaWipe`, `pushTransition`, `slideTransition`,
///   `wipeTransition`, `dipToColorTransition`, `irisWipeTransition`,
///   `clockWipeTransition`, `zoomTransition` (all 8 removable).
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// All 8 sequence-owned effect transition types.
const Set<String> allEffectTransitionTypes = {
  lumaWipeEffectType,
  pushTransitionEffectType,
  slideTransitionEffectType,
  wipeTransitionEffectType,
  dipToColorTransitionEffectType,
  irisWipeTransitionEffectType,
  clockWipeTransitionEffectType,
  zoomTransitionEffectType,
};

/// Reasons why a transition is invalid or incompatible with a candidate edit.
enum TransitionConflictReason {
  /// Left clip out-point or right clip in-point does not equal transition cut,
  /// clips are not on the same track/sequence, or a referenced clip/track is missing.
  notAdjacent,

  /// Clip timeMap is not 1x linear, clip has an enabled speed curve, track/clip
  /// profile is invalid, or transition kind is `audioEqualPower` (unsupported
  /// by local editing admission).
  profile,

  /// Transition `before`/`after` are negative, sum to <= 0, or exceed adjacent
  /// clip durations.
  range,

  /// Transition `cut`/`before`/`after` are not quantized on the sequence frame grid.
  offGrid,

  /// Source handle availability is insufficient for the required transition window.
  handleShort,
}

/// A single transition conflict discovered during raw-JSON scanning.
final class TransitionConflict {
  const TransitionConflict({
    required this.kind,
    required this.transitionId,
    required this.leftClipId,
    required this.rightClipId,
    required this.trackId,
    required this.reasons,
    required this.removable,
  });

  final String kind;
  final String transitionId;
  final String? leftClipId;
  final String? rightClipId;
  final String? trackId;
  final Set<TransitionConflictReason> reasons;
  final bool removable;

  bool get isArrayTransition =>
      kind == 'dissolve' || kind == 'audioEqualPower';

  /// Stable machine-readable reason codes for UI refusal messages.
  List<String> get reasonCodes {
    final out = <String>[];
    for (final r in reasons) {
      out.add(switch (r) {
        TransitionConflictReason.notAdjacent => 'TRANSITION_NOT_ADJACENT',
        TransitionConflictReason.profile => isArrayTransition
            ? 'TRANSITION_PROFILE_UNSUPPORTED'
            : 'UNSUPPORTED_EDIT_TECHNIQUE',
        TransitionConflictReason.range => 'TRANSITION_RANGE',
        TransitionConflictReason.offGrid => 'TRANSITION_NOT_ON_FRAME',
        TransitionConflictReason.handleShort => isArrayTransition
            ? 'TRANSITION_HANDLE_MISSING'
            : 'HANDLE_UNAVAILABLE',
      });
    }
    return out;
  }
}

Q? _tryParseQ(Object? raw) {
  if (raw is! Map) return null;
  try {
    return Q.fromJson(Map<String, dynamic>.from(raw));
  } catch (_) {
    return null;
  }
}

(Q, Q)? _tryParseRange(Map clip, String key) {
  final raw = clip[key];
  if (raw is! Map) return null;
  final start = _tryParseQ(raw['start']);
  final duration = _tryParseQ(raw['duration']);
  if (start == null || duration == null) return null;
  return (start, duration);
}

FrameRate? _tryParseFrameRate(Object? raw) {
  if (raw is! Map) return null;
  final n = raw['n'];
  final d = raw['d'];
  if (n is! int || d is! int || n <= 0 || d <= 0) return null;
  return FrameRate(n, d);
}

bool _dissolveHandlesAvailable(
  Map left,
  Map right,
  Q before,
  Q after,
  Map<String, Map> assets,
) {
  for (final pair in [
    (left, after, true),
    (right, before, false),
  ]) {
    final clip = pair.$1;
    final need = pair.$2;
    final tail = pair.$3;
    final src = clip['source'];
    final tm = clip['timeMap'];
    if (src is! Map ||
        src['kind'] != 'asset' ||
        tm is! Map ||
        tm['kind'] != 'linear') {
      continue;
    }
    final rate = _tryParseQ(tm['rate']);
    if (rate == null) continue;
    final asset = assets[src['id']];
    if (asset == null || asset['version'] != src['version']) continue;
    final rawStreams = asset['streams'];
    if (rawStreams is! List) continue;
    final matching = rawStreams
        .whereType<Map>()
        .where((s) => s['id'] == src['streamId'])
        .toList();
    if (matching.length != 1) continue;
    final streamDur = _tryParseQ(matching.single['duration']);
    final srcRange = _tryParseRange(clip, 'sourceRange');
    if (streamDur == null || srcRange == null) continue;
    final available = tail
        ? streamDur - srcRange.$1 - srcRange.$2
        : srcRange.$1;
    if (available < need * rate) {
      return false;
    }
  }
  return true;
}

bool _effectHandlesAvailable(
  Map left,
  Map right,
  Q before,
  Q after,
  Map<String, Map> assets,
) {
  try {
    return lumaHandlesAvailable(left, right, before, after, assets);
  } catch (_) {
    return false;
  }
}

/// Scans all 10 transition kinds directly on raw candidate project JSON without
/// requiring [ProjectDocument.fromJson] to succeed. Never stops at the first
/// error; returns every conflicting transition with its full reason set.
List<TransitionConflict> findTransitionConflictsInJson(
  Map<String, Object?> projectJson,
) {
  final sequences = <String, Map>{};
  final sequenceFps = <String, FrameRate>{};
  final tracks = <String, Map>{};
  final clips = <String, Map>{};
  final assets = <String, Map>{};

  final rawAssets = projectJson['assets'];
  if (rawAssets is List) {
    for (final a in rawAssets) {
      if (a is Map && a['id'] is String) {
        assets[a['id'] as String] = a;
      }
    }
  }

  final rawSequences = projectJson['sequences'];
  if (rawSequences is List) {
    for (final s in rawSequences) {
      if (s is! Map || s['id'] is! String) continue;
      final seqId = s['id'] as String;
      sequences[seqId] = s;
      final fps = _tryParseFrameRate(s['frameRate']);
      if (fps != null) sequenceFps[seqId] = fps;
      final rawTracks = s['tracks'];
      if (rawTracks is! List) continue;
      for (final t in rawTracks) {
        if (t is! Map || t['id'] is! String) continue;
        final trackId = t['id'] as String;
        tracks[trackId] = t;
        final rawItems = t['items'];
        if (rawItems is! List) continue;
        for (final item in rawItems) {
          if (item is Map && item['id'] is String && item['source'] != null) {
            clips[item['id'] as String] = item;
          }
        }
      }
    }
  }

  final speedCurveClipIds = <String>{};
  final rawEffects = projectJson['effects'];
  if (rawEffects is List) {
    for (final e in rawEffects) {
      if (e is! Map) continue;
      if (isSpeedCurveEffect(e) && e['enabled'] != false) {
        final owner = e['owner'];
        if (owner is Map && owner['kind'] == 'clip' && owner['id'] is String) {
          speedCurveClipIds.add(owner['id'] as String);
        }
      }
    }
  }

  final rootSeqId = projectJson['rootSequenceId'] as String?;
  FrameRate? fpsFor(String? seqId, Map? track) {
    if (seqId != null && sequenceFps.containsKey(seqId)) {
      return sequenceFps[seqId];
    }
    final trackSeqId = track?['sequenceId'] as String?;
    if (trackSeqId != null && sequenceFps.containsKey(trackSeqId)) {
      return sequenceFps[trackSeqId];
    }
    if (rootSeqId != null && sequenceFps.containsKey(rootSeqId)) {
      return sequenceFps[rootSeqId];
    }
    return null;
  }

  bool clipHasValidLinearProfile(Map clip) {
    final src = clip['source'];
    if (src is! Map || src['kind'] != 'asset') return false;
    if (clip['enabled'] != true) return false;
    final tm = clip['timeMap'];
    if (tm is! Map || tm['kind'] != 'linear') return false;
    final rate = _tryParseQ(tm['rate']);
    if (rate == null || rate != Q.of(1)) return false;
    final id = clip['id'];
    if (id is String && speedCurveClipIds.contains(id)) return false;
    return true;
  }

  final conflicts = <TransitionConflict>[];

  // 1. Scan transitions[] (dissolve + audioEqualPower)
  final rawTransitions = projectJson['transitions'];
  if (rawTransitions is List) {
    for (final entry in rawTransitions) {
      if (entry is! Map) continue;
      final kind = entry['kind'] is String ? entry['kind'] as String : 'unknown';
      final id = entry['id'] is String ? entry['id'] as String : '';
      final leftId = entry['leftClipId'] as String?;
      final rightId = entry['rightClipId'] as String?;
      final trackId = entry['trackId'] as String?;
      final seqId = entry['sequenceId'] as String?;
      final removable = kind == 'dissolve';

      final left = leftId == null ? null : clips[leftId];
      final right = rightId == null ? null : clips[rightId];
      final track = trackId == null ? null : tracks[trackId];

      final reasons = <TransitionConflictReason>{};

      // Profile check. audioEqualPower is admitted on audio tracks (muted
      // allowed, matching local admission); dissolve keeps its video rules.
      final audioEqualPower = kind == 'audioEqualPower';
      if ((kind != 'dissolve' && !audioEqualPower) ||
          entry['curve'] != 'linear' ||
          entry['missingHandlePolicy'] != 'reject') {
        reasons.add(TransitionConflictReason.profile);
      }
      if (track != null) {
        if (audioEqualPower) {
          if (track['kind'] != 'audio') {
            reasons.add(TransitionConflictReason.profile);
          }
        } else if (track['kind'] != 'video' || track['muted'] == true) {
          reasons.add(TransitionConflictReason.profile);
        }
      }
      if (left != null && !clipHasValidLinearProfile(left)) {
        reasons.add(TransitionConflictReason.profile);
      }
      if (right != null && !clipHasValidLinearProfile(right)) {
        reasons.add(TransitionConflictReason.profile);
      }

      // Adjacency check
      final cut = _tryParseQ(entry['cut']);
      final leftRange = left == null ? null : _tryParseRange(left, 'timelineRange');
      final rightRange =
          right == null ? null : _tryParseRange(right, 'timelineRange');
      if (left == null ||
          right == null ||
          track == null ||
          cut == null ||
          leftRange == null ||
          rightRange == null ||
          track['sequenceId'] != seqId ||
          left['trackId'] != trackId ||
          right['trackId'] != trackId ||
          (leftRange.$1 + leftRange.$2) != cut ||
          rightRange.$1 != cut) {
        reasons.add(TransitionConflictReason.notAdjacent);
      }

      // Range check
      final before = _tryParseQ(entry['before']);
      final after = _tryParseQ(entry['after']);
      if (before == null ||
          after == null ||
          before < Q.of(0) ||
          after < Q.of(0) ||
          before + after <= Q.of(0) ||
          (leftRange != null && before > leftRange.$2) ||
          (rightRange != null && after > rightRange.$2)) {
        reasons.add(TransitionConflictReason.range);
      }

      // Off-grid check
      final fps = fpsFor(seqId, track);
      if (fps != null && cut != null && before != null && after != null) {
        for (final q in [cut, before, after]) {
          if (fps.quantize(q, Rounding.tiesToEven) != q) {
            reasons.add(TransitionConflictReason.offGrid);
            break;
          }
        }
      }

      // Handle availability check
      if (left != null &&
          right != null &&
          before != null &&
          after != null &&
          entry['missingHandlePolicy'] == 'reject') {
        if (!_dissolveHandlesAvailable(left, right, before, after, assets)) {
          reasons.add(TransitionConflictReason.handleShort);
        }
      }

      if (reasons.isNotEmpty) {
        conflicts.add(
          TransitionConflict(
            kind: kind,
            transitionId: id,
            leftClipId: leftId,
            rightClipId: rightId,
            trackId: trackId,
            reasons: Set.unmodifiable(reasons),
            removable: removable,
          ),
        );
      }
    }
  }

  // 2. Scan effects[] (8 video transition effect kinds)
  if (rawEffects is List) {
    for (final entry in rawEffects) {
      if (entry is! Map) continue;
      final type = entry['type'];
      if (type is! String || !allEffectTransitionTypes.contains(type)) {
        continue;
      }
      final id = entry['id'] is String ? entry['id'] as String : '';
      final p = entry['parameters'] is Map ? entry['parameters'] as Map : null;
      final leftId = p?['leftClipId'] as String?;
      final rightId = p?['rightClipId'] as String?;
      final trackId = p?['trackId'] as String?;
      final seqId = p?['sequenceId'] as String?;

      final left = leftId == null ? null : clips[leftId];
      final right = rightId == null ? null : clips[rightId];
      final track = trackId == null ? null : tracks[trackId];

      final reasons = <TransitionConflictReason>{};

      // Profile check
      if (p == null) {
        reasons.add(TransitionConflictReason.profile);
      }
      if (track != null &&
          (track['kind'] != 'video' || track['muted'] == true)) {
        reasons.add(TransitionConflictReason.profile);
      }
      if (left != null && !clipHasValidLinearProfile(left)) {
        reasons.add(TransitionConflictReason.profile);
      }
      if (right != null && !clipHasValidLinearProfile(right)) {
        reasons.add(TransitionConflictReason.profile);
      }

      // Adjacency check
      final cut = p == null ? null : _tryParseQ(p['cut']);
      final leftRange = left == null ? null : _tryParseRange(left, 'timelineRange');
      final rightRange =
          right == null ? null : _tryParseRange(right, 'timelineRange');
      if (left == null ||
          right == null ||
          track == null ||
          cut == null ||
          leftRange == null ||
          rightRange == null ||
          track['sequenceId'] != seqId ||
          left['trackId'] != trackId ||
          right['trackId'] != trackId ||
          (leftRange.$1 + leftRange.$2) != cut ||
          rightRange.$1 != cut) {
        reasons.add(TransitionConflictReason.notAdjacent);
      }

      // Range check
      final before = p == null ? null : _tryParseQ(p['before']);
      final after = p == null ? null : _tryParseQ(p['after']);
      if (before == null ||
          after == null ||
          before < Q.of(0) ||
          after < Q.of(0) ||
          before + after <= Q.of(0) ||
          (leftRange != null && before > leftRange.$2) ||
          (rightRange != null && after > rightRange.$2)) {
        reasons.add(TransitionConflictReason.range);
      }

      // Off-grid check
      final fps = fpsFor(seqId, track);
      if (fps != null && cut != null && before != null && after != null) {
        for (final q in [cut, before, after]) {
          if (fps.quantize(q, Rounding.tiesToEven) != q) {
            reasons.add(TransitionConflictReason.offGrid);
            break;
          }
        }
      }

      // Handle availability check
      if (left != null &&
          right != null &&
          before != null &&
          after != null &&
          !_effectHandlesAvailable(left, right, before, after, assets)) {
        reasons.add(TransitionConflictReason.handleShort);
      }

      if (reasons.isNotEmpty) {
        conflicts.add(
          TransitionConflict(
            kind: type,
            transitionId: id,
            leftClipId: leftId,
            rightClipId: rightId,
            trackId: trackId,
            reasons: Set.unmodifiable(reasons),
            removable: true,
          ),
        );
      }
    }
  }

  return conflicts;
}

/// Thin wrapper over [findTransitionConflictsInJson] for a validated document.
List<TransitionConflict> findTransitionConflicts(ProjectDocument document) =>
    findTransitionConflictsInJson(document.toJson());

/// Sequentially removes every transition in [transitionIds] from [document]
/// using the existing 9 Remove edit-algebra operations.
///
/// Each step calls [applyEdit] on the latest returned [ProjectDocument] with
/// [nextVersion] and [newId], preserving lock checks (`FIELD_LOCKED`),
/// `requiredFeatures` cleanup, and version progression.
///
/// Throws [StudioException] if any id is `audioEqualPower` (non-removable
/// under local admission), missing (`NOT_FOUND`), or rejected by [applyEdit].
ProjectDocument removeTransitionsById(
  ProjectDocument document,
  Set<String> transitionIds, {
  required VersionAllocator nextVersion,
  required IdAllocator newId,
}) {
  if (transitionIds.isEmpty) return document;

  final initial = document.toJson();
  final ops = <EditOperation>[];
  final matched = <String>{};

  final rawTransitions = initial['transitions'];
  if (rawTransitions is List) {
    for (final entry in rawTransitions) {
      if (entry is! Map) continue;
      final id = entry['id'];
      if (id is! String || !transitionIds.contains(id)) continue;
      final kind = entry['kind'];
      if (kind != 'dissolve') {
        throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
      }
      matched.add(id);
      ops.add(RemoveDissolve(id));
    }
  }

  final rawEffects = initial['effects'];
  if (rawEffects is List) {
    for (final entry in rawEffects) {
      if (entry is! Map) continue;
      final id = entry['id'];
      if (id is! String || !transitionIds.contains(id)) continue;
      final type = entry['type'];
      final EditOperation? op = switch (type) {
        lumaWipeEffectType => RemoveLumaWipe(id),
        pushTransitionEffectType => RemovePushTransition(id),
        slideTransitionEffectType => RemoveSlideTransition(id),
        wipeTransitionEffectType => RemoveWipeTransition(id),
        dipToColorTransitionEffectType => RemoveDipToColorTransition(id),
        irisWipeTransitionEffectType => RemoveIrisWipeTransition(id),
        clockWipeTransitionEffectType => RemoveClockWipeTransition(id),
        zoomTransitionEffectType => RemoveZoomTransition(id),
        _ => null,
      };
      if (op == null) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      matched.add(id);
      ops.add(op);
    }
  }

  if (matched.length != transitionIds.length) {
    throw const StudioException('NOT_FOUND');
  }

  var current = document;
  for (final op in ops) {
    current = applyEdit(
      current,
      op,
      nextVersion: nextVersion,
      newId: newId,
    );
  }
  return current;
}
