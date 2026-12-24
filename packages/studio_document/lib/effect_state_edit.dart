part of 'edit_algebra.dart';

/// U3 M-5: Generic effect `enabled` toggle by [effectId], respecting owner
/// track/clip/caption lock rules and returning [before] on no-op.
final class SetEffectEnabled extends EditOperation {
  const SetEffectEnabled({
    required this.effectId,
    required this.enabled,
  });

  final String effectId;
  final bool enabled;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'setEffectEnabled',
    'effectId': effectId,
    'enabled': enabled,
  };
}

ProjectDocument _setEffectEnabled(
  ProjectDocument before,
  SetEffectEnabled op,
  VersionAllocator version,
) {
  final d = before.toJson();
  Map? effect;
  for (final e in d['effects'] as List) {
    if (e is Map && e['id'] == op.effectId) {
      effect = e;
      break;
    }
  }
  if (effect == null) {
    throw const StudioException('REF_NOT_FOUND', '/effects');
  }

  final owner = effect['owner'] as Map;
  final ownerKind = owner['kind'] as String;
  final ownerId = owner['id'] as String;
  final seq = d['sequences'][0] as Map;
  final tracks = seq['tracks'] as List;
  Map? ownerEntity;

  if (ownerKind == 'clip') {
    Map? clip;
    Map? track;
    for (final t in tracks) {
      for (final c in (t as Map)['items'] as List) {
        if (c is Map && c['id'] == ownerId) {
          clip = c;
          ownerEntity = c;
          track = t;
          break;
        }
      }
      if (clip != null) break;
    }
    if (clip != null && track != null) {
      if (track['locked'] == true ||
          (clip['lockedFields'] as List).any(
            (v) =>
                v == '*' ||
                v == 'effects' ||
                v == 'effectIds' ||
                (v as String).startsWith('effects.') ||
                v.startsWith('effectIds.'),
          )) {
        throw const StudioException('FIELD_LOCKED');
      }
    }
  } else if (ownerKind == 'caption') {
    Map? caption;
    for (final c in d['captions'] as List) {
      if (c is Map && c['id'] == ownerId) {
        caption = c;
        break;
      }
    }
    ownerEntity = caption;
    final trackId = caption?['trackId'];
    if (tracks.any(
      (t) => t['id'] == trackId && t['kind'] == 'caption' && t['locked'] == true,
    )) {
      throw const StudioException('FIELD_LOCKED');
    }
  } else if (ownerKind == 'track') {
    for (final t in tracks) {
      if (t is Map && t['id'] == ownerId) ownerEntity = t;
    }
    if (tracks.any((t) => t['id'] == ownerId && t['locked'] == true)) {
      throw const StudioException('FIELD_LOCKED');
    }
  }

  if (effect['enabled'] == op.enabled) return before;
  effect['enabled'] = op.enabled;
  effect['version'] = version(op.effectId);
  // The owning clip / caption / track definition closes over its effects, so
  // its version must advance with the effect (store IMMUTABLE_VERSION_CONFLICT).
  if (ownerEntity != null) {
    ownerEntity['version'] = version(ownerEntity['id'] as String);
  }
  seq['version'] = version(seq['id'] as String);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}
