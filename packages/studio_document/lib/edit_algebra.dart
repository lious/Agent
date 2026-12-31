import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';

import 'src/document_internal.dart';
import 'studio_document.dart';

export 'transition_conflicts.dart';

part 'persistent_audio.dart';
part 'multi_move.dart';
part 'clipboard.dart';
part 'overwrite.dart';
part 'insert.dart';
part 'ripple.dart';
part 'ripple_trim.dart';
part 'track_state.dart';
part 'audio_routes.dart';
part 'clip_gain_edit.dart';
part 'transform_edit.dart';
part 'raster_keyframe_edit.dart';
part 'sequence_background_edit.dart';
part 'nest_edit.dart';
part 'compound_edit.dart';
part 'clip_mask_edit.dart';
part 'caption_style_edit.dart';
part 'effect_state_edit.dart';

typedef VersionAllocator = String Function(String entityId);
typedef IdAllocator = String Function();

sealed class EditOperation {
  const EditOperation();
  Map<String, Object?> toJson();
}

/// Detach only explicit current-head derived references; never deletes CAS bytes.
final class DiscardPreviewProxies extends EditOperation {
  const DiscardPreviewProxies(this.assetId);
  final String assetId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'discardPreviewProxies',
    'assetId': assetId,
  };
}

ProjectDocument _discardPreviewProxies(
  ProjectDocument before,
  DiscardPreviewProxies op,
  VersionAllocator nextVersion,
) {
  final d = before.toJson();
  final matches = (d['assets'] as List).where((a) => a['id'] == op.assetId);
  if (matches.length != 1) throw const StudioException('REF_NOT_FOUND');
  final asset = matches.single;
  if ((asset['proxyRefs'] as List).isEmpty) return before;
  final removed = <String>{
    for (final p in asset['proxyRefs']) p['blobHash'] as String,
    for (final p in asset['proxyRefs']) p['ptsMapBlobHash'] as String,
  };
  asset['proxyRefs'] = [];
  final version = nextVersion(asset['id']);
  asset['version'] = version;
  final used = <String>{
    for (final a in d['assets']) ...[
      if (a['originalBlobHash'] != null) a['originalBlobHash'] as String,
      for (final p in a['proxyRefs']) p['blobHash'] as String,
      for (final p in a['proxyRefs']) p['ptsMapBlobHash'] as String,
    ],
  };
  (d['blobs'] as List).removeWhere(
    (b) =>
        {'proxy', 'ptsMap'}.contains(b['role']) &&
        removed.contains(b['hash']) &&
        !used.contains(b['hash']),
  );
  for (final sequence in d['sequences']) {
    var changed = false;
    for (final track in sequence['tracks']) {
      for (final clip in track['items']) {
        final source = clip['source'];
        if (source != null &&
            source['kind'] == 'asset' &&
            source['id'] == op.assetId) {
          source['version'] = version;
          clip['version'] = nextVersion(clip['id']);
          changed = true;
        }
      }
    }
    if (changed) sequence['version'] = nextVersion(sequence['id']);
  }
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

/// SDK-controlled, fully byte-validated CAS resources, committed with revision CAS.
final class AttachPreviewProxies extends EditOperation {
  AttachPreviewProxies(List<Map<String, dynamic>> resources)
    : _json = jsonEncode(resources);
  final String _json;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'attachPreviewProxies',
    'resources': jsonDecode(_json),
  };
}

ProjectDocument _attachPreviewProxies(
  ProjectDocument before,
  AttachPreviewProxies op,
  VersionAllocator nextVersion,
) {
  final d = before.toJson();
  final changed = <String, String>{};
  for (final raw in op.toJson()['resources'] as List) {
    final a = (d['assets'] as List).singleWhere(
      (a) => a['id'] == raw['assetId'],
    );
    if (changed.containsKey(a['id']) ||
        a['originalBlobHash'] != raw['sourceHash'] ||
        (a['proxyRefs'] as List).isNotEmpty) {
      throw const StudioException('PROXY_ADOPTION_CONFLICT');
    }
    final v = nextVersion(a['id']);
    a['version'] = v;
    changed[a['id'] as String] = v;
    a['proxyRefs'] = [
      {...Map<String, dynamic>.from(raw['proxy'] as Map), 'sourceVersion': v},
    ];
    for (final blob in raw['blobs']) {
      final previous = (d['blobs'] as List).where(
        (b) => b['hash'] == blob['hash'],
      );
      if (previous.isEmpty) {
        d['blobs'].add(blob);
      } else if (contentHash(previous.single) != contentHash(blob)) {
        throw const StudioException('BLOB_METADATA_INVALID');
      }
    }
  }
  if (changed.isEmpty) return before;
  for (final s in d['sequences']) {
    for (final t in s['tracks']) {
      for (final c in t['items']) {
        final source = c['source'];
        if (source != null &&
            source['kind'] == 'asset' &&
            changed.containsKey(source['id'])) {
          source['version'] = changed[source['id']];
          c['version'] = nextVersion(c['id']);
        }
      }
    }
    s['version'] = nextVersion(s['id']);
  }
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

final class SetClipOpacity extends EditOperation {
  const SetClipOpacity(this.clipId, this.value);
  final String clipId;
  final double value;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setClipOpacity',
    'clipId': clipId,
    'value': value,
  };
}

final class SetDissolve extends EditOperation {
  const SetDissolve(this.leftClipId, this.rightClipId, this.before, this.after);
  final String leftClipId, rightClipId;
  final Q before, after;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setDissolve',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
  };
}

final class RemoveDissolve extends EditOperation {
  const RemoveDissolve(this.transitionId);
  final String transitionId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeDissolve',
    'transitionId': transitionId,
  };
}

final class SetLumaWipe extends EditOperation {
  const SetLumaWipe(
    this.leftClipId,
    this.rightClipId,
    this.before,
    this.after, {
    required this.softness,
    this.invert = false,
  });
  final String leftClipId, rightClipId;
  final Q before, after;
  final double softness;
  final bool invert;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setLumaWipe',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
    'softness': softness,
    'invert': invert,
  };
}

final class RemoveLumaWipe extends EditOperation {
  const RemoveLumaWipe(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeLumaWipe',
    'effectId': effectId,
  };
}

final class SetPushTransition extends EditOperation {
  const SetPushTransition(
    this.leftClipId,
    this.rightClipId,
    this.before,
    this.after, {
    this.direction = pushTransitionDefaultDirection,
  });
  final String leftClipId, rightClipId;
  final Q before, after;
  final String direction;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setPushTransition',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
    'direction': direction,
  };
}

final class RemovePushTransition extends EditOperation {
  const RemovePushTransition(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removePushTransition',
    'effectId': effectId,
  };
}

final class SetSlideTransition extends EditOperation {
  const SetSlideTransition(
    this.leftClipId,
    this.rightClipId,
    this.before,
    this.after, {
    this.direction = slideTransitionDefaultDirection,
  });
  final String leftClipId, rightClipId;
  final Q before, after;
  final String direction;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setSlideTransition',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
    'direction': direction,
  };
}

final class RemoveSlideTransition extends EditOperation {
  const RemoveSlideTransition(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeSlideTransition',
    'effectId': effectId,
  };
}

final class SetWipeTransition extends EditOperation {
  const SetWipeTransition(
    this.leftClipId,
    this.rightClipId,
    this.before,
    this.after, {
    this.direction = wipeTransitionDefaultDirection,
  });
  final String leftClipId, rightClipId;
  final Q before, after;
  final String direction;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setWipeTransition',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
    'direction': direction,
  };
}

final class RemoveWipeTransition extends EditOperation {
  const RemoveWipeTransition(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeWipeTransition',
    'effectId': effectId,
  };
}

final class SetDipToColorTransition extends EditOperation {
  const SetDipToColorTransition(
    this.leftClipId,
    this.rightClipId,
    this.before,
    this.after, {
    this.colorRgb = dipToColorDefaultRgb,
  });
  final String leftClipId, rightClipId;
  final Q before, after;
  final List<int> colorRgb;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setDipToColorTransition',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
    'colorRgb': colorRgb,
  };
}

final class RemoveDipToColorTransition extends EditOperation {
  const RemoveDipToColorTransition(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeDipToColorTransition',
    'effectId': effectId,
  };
}

final class SetIrisWipeTransition extends EditOperation {
  const SetIrisWipeTransition(
    this.leftClipId,
    this.rightClipId,
    this.before,
    this.after, {
    this.mode = irisWipeTransitionDefaultMode,
  });
  final String leftClipId, rightClipId;
  final Q before, after;
  final String mode;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setIrisWipeTransition',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
    'mode': mode,
  };
}

final class RemoveIrisWipeTransition extends EditOperation {
  const RemoveIrisWipeTransition(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeIrisWipeTransition',
    'effectId': effectId,
  };
}

final class SetClockWipeTransition extends EditOperation {
  const SetClockWipeTransition(
    this.leftClipId,
    this.rightClipId,
    this.before,
    this.after, {
    this.direction = clockWipeTransitionDefaultDirection,
  });
  final String leftClipId, rightClipId;
  final Q before, after;
  final String direction;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setClockWipeTransition',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
    'direction': direction,
  };
}

final class RemoveClockWipeTransition extends EditOperation {
  const RemoveClockWipeTransition(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeClockWipeTransition',
    'effectId': effectId,
  };
}

final class SetZoomTransition extends EditOperation {
  const SetZoomTransition(
    this.leftClipId,
    this.rightClipId,
    this.before,
    this.after, {
    this.mode = zoomTransitionDefaultMode,
  });
  final String leftClipId, rightClipId;
  final Q before, after;
  final String mode;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setZoomTransition',
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
    'mode': mode,
  };
}

final class RemoveZoomTransition extends EditOperation {
  const RemoveZoomTransition(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeZoomTransition',
    'effectId': effectId,
  };
}

final class SetSpeedCurve extends EditOperation {
  const SetSpeedCurve(this.clipId, this.points);
  final String clipId;
  final List<SpeedCurvePoint> points;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setSpeedCurve',
    'clipId': clipId,
    'points': [for (final p in points) p.toJson()],
  };
}

final class RemoveSpeedCurve extends EditOperation {
  const RemoveSpeedCurve(this.effectId);
  final String effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeSpeedCurve',
    'effectId': effectId,
  };
}


final class SetFileLut extends EditOperation {
  const SetFileLut(this.cubeText);
  final String cubeText;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setFileLut',
    'cubeText': cubeText,
  };
}

final class RemoveFileLut extends EditOperation {
  const RemoveFileLut([this.effectId]);
  final String? effectId;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeFileLut',
    if (effectId != null) 'effectId': effectId,
  };
}

bool _lumaFieldLocked(Map clip) =>
    clip['source'] != null &&
    (clip['lockedFields'] as List).any(
      (f) =>
          f == '*' ||
          f == 'transitions' ||
          f == 'effects' ||
          (f as String).startsWith('transitions.') ||
          f.startsWith('effects.'),
    );

void _requireLumaTargetsUnlocked(Map track, Iterable<String> clipIds) {
  if (track['locked'] == true) throw const StudioException('FIELD_LOCKED');
  for (final c in (track['items'] as List).where(
    (c) => clipIds.contains(c['id']),
  )) {
    if (_lumaFieldLocked(c as Map)) {
      throw const StudioException('FIELD_LOCKED');
    }
  }
}

ProjectDocument _lumaWipeEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final effects = d['effects'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemoveLumaWipe) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isLumaWipeEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final p = found.single['parameters'] as Map;
    final matches = tracks.where((t) => t['id'] == p['trackId']).toList();
    if (matches.length != 1) throw const StudioException('NOT_FOUND');
    _requireLumaTargetsUnlocked(matches.single, [
      p['leftClipId'] as String,
      p['rightClipId'] as String,
    ]);
    effects.removeWhere((e) => e['id'] == op.effectId);
  } else {
    final x = op as SetLumaWipe;
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    _requireLumaTargetsUnlocked(track, [x.leftClipId, x.rightClipId]);
    final items = track['items'] as List;
    if (!items.any((c) => c['id'] == x.rightClipId)) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    final left = items.singleWhere((c) => c['id'] == x.leftClipId);
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final old = effects
        .where(
          (e) =>
              isLumaWipeEffect(e as Map) &&
              e['parameters']['leftClipId'] == x.leftClipId &&
              e['parameters']['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['parameters']['before']) == x.before &&
        Q.fromJson(old.single['parameters']['after']) == x.after &&
        (old.single['parameters']['softness'] as num).toDouble() ==
            x.softness &&
        old.single['parameters']['invert'] == x.invert &&
        old.single['enabled'] == true) {
      return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': seq['id']},
      'pluginVersion': lumaWipePluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': lumaWipeEffectType,
      'parameters': {
        'sequenceId': seq['id'],
        'trackId': track['id'],
        'leftClipId': x.leftClipId,
        'rightClipId': x.rightClipId,
        'cut': cut.toJson(),
        'before': x.before.toJson(),
        'after': x.after.toJson(),
        'maskMode': lumaWipeMaskIncoming,
        'maskAssetRef': null,
        'softness': x.softness,
        'invert': x.invert,
      },
    });
  }
  if (hasLumaWipeEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(lumaWipeRequiredFeature)) {
      d['requiredFeatures'] = [...features, lumaWipeRequiredFeature];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != lumaWipeRequiredFeature) f,
    ];
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _pushTransitionEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final effects = d['effects'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemovePushTransition) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isPushTransitionEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final p = found.single['parameters'] as Map;
    final matches = tracks.where((t) => t['id'] == p['trackId']).toList();
    if (matches.length != 1) throw const StudioException('NOT_FOUND');
    _requireLumaTargetsUnlocked(matches.single, [
      p['leftClipId'] as String,
      p['rightClipId'] as String,
    ]);
    effects.removeWhere((e) => e['id'] == op.effectId);
  } else {
    final x = op as SetPushTransition;
    if (!pushTransitionDirections.contains(x.direction)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    _requireLumaTargetsUnlocked(track, [x.leftClipId, x.rightClipId]);
    final items = track['items'] as List;
    if (!items.any((c) => c['id'] == x.rightClipId)) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    final left = items.singleWhere((c) => c['id'] == x.leftClipId);
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final old = effects
        .where(
          (e) =>
              isPushTransitionEffect(e as Map) &&
              e['parameters']['leftClipId'] == x.leftClipId &&
              e['parameters']['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['parameters']['before']) == x.before &&
        Q.fromJson(old.single['parameters']['after']) == x.after &&
        old.single['parameters']['direction'] == x.direction &&
        old.single['enabled'] == true) {
      return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': seq['id']},
      'pluginVersion': pushTransitionPluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': pushTransitionEffectType,
      'parameters': {
        'sequenceId': seq['id'],
        'trackId': track['id'],
        'leftClipId': x.leftClipId,
        'rightClipId': x.rightClipId,
        'cut': cut.toJson(),
        'before': x.before.toJson(),
        'after': x.after.toJson(),
        'direction': x.direction,
      },
    });
  }
  if (hasPushTransitionEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(pushTransitionRequiredFeature)) {
      d['requiredFeatures'] = [...features, pushTransitionRequiredFeature];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != pushTransitionRequiredFeature) f,
    ];
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _slideTransitionEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final effects = d['effects'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemoveSlideTransition) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isSlideTransitionEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final p = found.single['parameters'] as Map;
    final matches = tracks.where((t) => t['id'] == p['trackId']).toList();
    if (matches.length != 1) throw const StudioException('NOT_FOUND');
    _requireLumaTargetsUnlocked(matches.single, [
      p['leftClipId'] as String,
      p['rightClipId'] as String,
    ]);
    effects.removeWhere((e) => e['id'] == op.effectId);
  } else {
    final x = op as SetSlideTransition;
    if (!slideTransitionDirections.contains(x.direction)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    _requireLumaTargetsUnlocked(track, [x.leftClipId, x.rightClipId]);
    final items = track['items'] as List;
    if (!items.any((c) => c['id'] == x.rightClipId)) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    final left = items.singleWhere((c) => c['id'] == x.leftClipId);
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final old = effects
        .where(
          (e) =>
              isSlideTransitionEffect(e as Map) &&
              e['parameters']['leftClipId'] == x.leftClipId &&
              e['parameters']['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['parameters']['before']) == x.before &&
        Q.fromJson(old.single['parameters']['after']) == x.after &&
        old.single['parameters']['direction'] == x.direction &&
        old.single['enabled'] == true) {
      return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': seq['id']},
      'pluginVersion': slideTransitionPluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': slideTransitionEffectType,
      'parameters': {
        'sequenceId': seq['id'],
        'trackId': track['id'],
        'leftClipId': x.leftClipId,
        'rightClipId': x.rightClipId,
        'cut': cut.toJson(),
        'before': x.before.toJson(),
        'after': x.after.toJson(),
        'direction': x.direction,
      },
    });
  }
  if (hasSlideTransitionEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(slideTransitionRequiredFeature)) {
      d['requiredFeatures'] = [...features, slideTransitionRequiredFeature];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != slideTransitionRequiredFeature) f,
    ];
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _wipeTransitionEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final effects = d['effects'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemoveWipeTransition) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isWipeTransitionEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final p = found.single['parameters'] as Map;
    final matches = tracks.where((t) => t['id'] == p['trackId']).toList();
    if (matches.length != 1) throw const StudioException('NOT_FOUND');
    _requireLumaTargetsUnlocked(matches.single, [
      p['leftClipId'] as String,
      p['rightClipId'] as String,
    ]);
    effects.removeWhere((e) => e['id'] == op.effectId);
  } else {
    final x = op as SetWipeTransition;
    if (!wipeTransitionDirections.contains(x.direction)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    _requireLumaTargetsUnlocked(track, [x.leftClipId, x.rightClipId]);
    final items = track['items'] as List;
    if (!items.any((c) => c['id'] == x.rightClipId)) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    final left = items.singleWhere((c) => c['id'] == x.leftClipId);
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final old = effects
        .where(
          (e) =>
              isWipeTransitionEffect(e as Map) &&
              e['parameters']['leftClipId'] == x.leftClipId &&
              e['parameters']['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['parameters']['before']) == x.before &&
        Q.fromJson(old.single['parameters']['after']) == x.after &&
        old.single['parameters']['direction'] == x.direction &&
        old.single['enabled'] == true) {
      return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': seq['id']},
      'pluginVersion': wipeTransitionPluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': wipeTransitionEffectType,
      'parameters': {
        'sequenceId': seq['id'],
        'trackId': track['id'],
        'leftClipId': x.leftClipId,
        'rightClipId': x.rightClipId,
        'cut': cut.toJson(),
        'before': x.before.toJson(),
        'after': x.after.toJson(),
        'direction': x.direction,
      },
    });
  }
  if (hasWipeTransitionEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(wipeTransitionRequiredFeature)) {
      d['requiredFeatures'] = [...features, wipeTransitionRequiredFeature];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != wipeTransitionRequiredFeature) f,
    ];
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _dipToColorTransitionEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final effects = d['effects'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemoveDipToColorTransition) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isDipToColorTransitionEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final p = found.single['parameters'] as Map;
    final matches = tracks.where((t) => t['id'] == p['trackId']).toList();
    if (matches.length != 1) throw const StudioException('NOT_FOUND');
    _requireLumaTargetsUnlocked(matches.single, [
      p['leftClipId'] as String,
      p['rightClipId'] as String,
    ]);
    effects.removeWhere((e) => e['id'] == op.effectId);
  } else {
    final x = op as SetDipToColorTransition;
    final rgb = requireValidDipToColorRgb(x.colorRgb);
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    _requireLumaTargetsUnlocked(track, [x.leftClipId, x.rightClipId]);
    final items = track['items'] as List;
    if (!items.any((c) => c['id'] == x.rightClipId)) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    final left = items.singleWhere((c) => c['id'] == x.leftClipId);
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final old = effects
        .where(
          (e) =>
              isDipToColorTransitionEffect(e as Map) &&
              e['parameters']['leftClipId'] == x.leftClipId &&
              e['parameters']['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['parameters']['before']) == x.before &&
        Q.fromJson(old.single['parameters']['after']) == x.after &&
        dipToColorRgbEquals(old.single['parameters']['colorRgb'], rgb) &&
        old.single['enabled'] == true) {
      return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': seq['id']},
      'pluginVersion': dipToColorTransitionPluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': dipToColorTransitionEffectType,
      'parameters': {
        'sequenceId': seq['id'],
        'trackId': track['id'],
        'leftClipId': x.leftClipId,
        'rightClipId': x.rightClipId,
        'cut': cut.toJson(),
        'before': x.before.toJson(),
        'after': x.after.toJson(),
        'colorRgb': rgb,
      },
    });
  }
  if (hasDipToColorTransitionEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(dipToColorTransitionRequiredFeature)) {
      d['requiredFeatures'] = [...features, dipToColorTransitionRequiredFeature];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != dipToColorTransitionRequiredFeature) f,
    ];
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _irisWipeTransitionEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final effects = d['effects'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemoveIrisWipeTransition) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isIrisWipeTransitionEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final p = found.single['parameters'] as Map;
    final matches = tracks.where((t) => t['id'] == p['trackId']).toList();
    if (matches.length != 1) throw const StudioException('NOT_FOUND');
    _requireLumaTargetsUnlocked(matches.single, [
      p['leftClipId'] as String,
      p['rightClipId'] as String,
    ]);
    effects.removeWhere((e) => e['id'] == op.effectId);
  } else {
    final x = op as SetIrisWipeTransition;
    final mode = requireValidIrisWipeMode(x.mode);
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    _requireLumaTargetsUnlocked(track, [x.leftClipId, x.rightClipId]);
    final items = track['items'] as List;
    if (!items.any((c) => c['id'] == x.rightClipId)) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    final left = items.singleWhere((c) => c['id'] == x.leftClipId);
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final old = effects
        .where(
          (e) =>
              isIrisWipeTransitionEffect(e as Map) &&
              e['parameters']['leftClipId'] == x.leftClipId &&
              e['parameters']['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['parameters']['before']) == x.before &&
        Q.fromJson(old.single['parameters']['after']) == x.after &&
        old.single['parameters']['mode'] == mode &&
        old.single['enabled'] == true) {
      return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': seq['id']},
      'pluginVersion': irisWipeTransitionPluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': irisWipeTransitionEffectType,
      'parameters': {
        'sequenceId': seq['id'],
        'trackId': track['id'],
        'leftClipId': x.leftClipId,
        'rightClipId': x.rightClipId,
        'cut': cut.toJson(),
        'before': x.before.toJson(),
        'after': x.after.toJson(),
        'mode': mode,
      },
    });
  }
  if (hasIrisWipeTransitionEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(irisWipeTransitionRequiredFeature)) {
      d['requiredFeatures'] = [...features, irisWipeTransitionRequiredFeature];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != irisWipeTransitionRequiredFeature) f,
    ];
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _clockWipeTransitionEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final effects = d['effects'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemoveClockWipeTransition) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isClockWipeTransitionEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final p = found.single['parameters'] as Map;
    final matches = tracks.where((t) => t['id'] == p['trackId']).toList();
    if (matches.length != 1) throw const StudioException('NOT_FOUND');
    _requireLumaTargetsUnlocked(matches.single, [
      p['leftClipId'] as String,
      p['rightClipId'] as String,
    ]);
    effects.removeWhere((e) => e['id'] == op.effectId);
  } else {
    final x = op as SetClockWipeTransition;
    final direction = requireValidClockWipeDirection(x.direction);
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    _requireLumaTargetsUnlocked(track, [x.leftClipId, x.rightClipId]);
    final items = track['items'] as List;
    if (!items.any((c) => c['id'] == x.rightClipId)) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    final left = items.singleWhere((c) => c['id'] == x.leftClipId);
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final old = effects
        .where(
          (e) =>
              isClockWipeTransitionEffect(e as Map) &&
              e['parameters']['leftClipId'] == x.leftClipId &&
              e['parameters']['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['parameters']['before']) == x.before &&
        Q.fromJson(old.single['parameters']['after']) == x.after &&
        old.single['parameters']['direction'] == direction &&
        old.single['enabled'] == true) {
      return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': seq['id']},
      'pluginVersion': clockWipeTransitionPluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': clockWipeTransitionEffectType,
      'parameters': {
        'sequenceId': seq['id'],
        'trackId': track['id'],
        'leftClipId': x.leftClipId,
        'rightClipId': x.rightClipId,
        'cut': cut.toJson(),
        'before': x.before.toJson(),
        'after': x.after.toJson(),
        'direction': direction,
      },
    });
  }
  if (hasClockWipeTransitionEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(clockWipeTransitionRequiredFeature)) {
      d['requiredFeatures'] = [
        ...features,
        clockWipeTransitionRequiredFeature,
      ];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != clockWipeTransitionRequiredFeature) f,
    ];
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _zoomTransitionEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final effects = d['effects'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemoveZoomTransition) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isZoomTransitionEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final p = found.single['parameters'] as Map;
    final matches = tracks.where((t) => t['id'] == p['trackId']).toList();
    if (matches.length != 1) throw const StudioException('NOT_FOUND');
    _requireLumaTargetsUnlocked(matches.single, [
      p['leftClipId'] as String,
      p['rightClipId'] as String,
    ]);
    effects.removeWhere((e) => e['id'] == op.effectId);
  } else {
    final x = op as SetZoomTransition;
    final mode = requireValidZoomMode(x.mode);
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    _requireLumaTargetsUnlocked(track, [x.leftClipId, x.rightClipId]);
    final items = track['items'] as List;
    if (!items.any((c) => c['id'] == x.rightClipId)) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    final left = items.singleWhere((c) => c['id'] == x.leftClipId);
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final old = effects
        .where(
          (e) =>
              isZoomTransitionEffect(e as Map) &&
              e['parameters']['leftClipId'] == x.leftClipId &&
              e['parameters']['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['parameters']['before']) == x.before &&
        Q.fromJson(old.single['parameters']['after']) == x.after &&
        old.single['parameters']['mode'] == mode &&
        old.single['enabled'] == true) {
      return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': seq['id']},
      'pluginVersion': zoomTransitionPluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': zoomTransitionEffectType,
      'parameters': {
        'sequenceId': seq['id'],
        'trackId': track['id'],
        'leftClipId': x.leftClipId,
        'rightClipId': x.rightClipId,
        'cut': cut.toJson(),
        'before': x.before.toJson(),
        'after': x.after.toJson(),
        'mode': mode,
      },
    });
  }
  if (hasZoomTransitionEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(zoomTransitionRequiredFeature)) {
      d['requiredFeatures'] = [
        ...features,
        zoomTransitionRequiredFeature,
      ];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != zoomTransitionRequiredFeature) f,
    ];
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _speedCurveEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson();
  final sequences = d['sequences'] as List;
  final effects = d['effects'] as List;
  Map? ownerSeq;
  if (op is RemoveSpeedCurve) {
    final found = effects.where((e) => e['id'] == op.effectId).toList();
    if (found.isEmpty || !isSpeedCurveEffect(found.single as Map)) {
      throw const StudioException('NOT_FOUND');
    }
    final ownerId = found.single['owner']['id'] as String;
    for (final rawSeq in sequences) {
      final s = rawSeq as Map;
      for (final rawTrack in s['tracks'] as List) {
        final t = rawTrack as Map;
        for (final rawClip in t['items'] as List) {
          final c = rawClip as Map;
          if (c['id'] != ownerId) continue;
          if (t['locked'] == true) {
            throw const StudioException('FIELD_LOCKED');
          }
          if ((c['lockedFields'] as List).any(
            (v) =>
                v == '*' ||
                v == 'effects' ||
                v == 'effectIds' ||
                v == 'timeMap' ||
                (v as String).startsWith('effects.') ||
                v.startsWith('effectIds.'),
          )) {
            throw const StudioException('FIELD_LOCKED');
          }
          ownerSeq = s;
        }
      }
    }
    effects.removeWhere((e) => e['id'] == op.effectId);
    // project_semantics owner invariant: drop the id from the owning clip.
    for (final rawSeq in sequences) {
      final s = rawSeq as Map;
      for (final rawTrack in s['tracks'] as List) {
        final t = rawTrack as Map;
        for (final rawClip in t['items'] as List) {
          final c = rawClip as Map;
          if (c['id'] != ownerId) continue;
          c['effectIds'] = [
            for (final i in c['effectIds'] as List)
              if (i != op.effectId) i,
          ];
          // Immutable entity versions: the owning clip changed (effectIds),
          // so its version must advance or the store rejects the commit with
          // IMMUTABLE_VERSION_CONFLICT.
          c['version'] = version(ownerId);
        }
      }
    }
  } else {
    final x = op as SetSpeedCurve;
    final map = SpeedCurveMap.fromPoints(x.points);
    Map? clip;
    Map? track;
    for (final rawSeq in sequences) {
      final s = rawSeq as Map;
      for (final rawTrack in s['tracks'] as List) {
        final t = rawTrack as Map;
        for (final rawClip in t['items'] as List) {
          final c = rawClip as Map;
          if (c['id'] == x.clipId) {
            clip = c;
            track = t;
            ownerSeq = s;
            break;
          }
        }
        if (clip != null) break;
      }
      if (clip != null) break;
    }
    if (clip == null || track == null) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
    if (track['locked'] == true) {
      throw const StudioException('FIELD_LOCKED');
    }
    if ((clip['lockedFields'] as List).any(
      (v) =>
          v == '*' ||
          v == 'effects' ||
          v == 'effectIds' ||
          v == 'timeMap' ||
          v == 'sourceRange' ||
          v == 'timelineRange' ||
          (v as String).startsWith('effects.') ||
          v.startsWith('effectIds.'),
    )) {
      throw const StudioException('FIELD_LOCKED');
    }
    final trDur = Q.fromJson(clip['timelineRange']['duration']);
    if (map.duration != trDur) {
      throw const StudioException('TIME_MAP_MISMATCH');
    }
    if (clip['timeMap']['kind'] != 'linear') {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    for (final t in d['transitions'] as List? ?? const []) {
      final tr = t as Map;
      if (tr['leftClipId'] == x.clipId || tr['rightClipId'] == x.clipId) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    for (final e in effects) {
      final type = (e as Map)['type'];
      if (type != lumaWipeEffectType &&
          type != pushTransitionEffectType &&
          type != slideTransitionEffectType &&
          type != wipeTransitionEffectType &&
          type != dipToColorTransitionEffectType &&
          type != irisWipeTransitionEffectType &&
          type != clockWipeTransitionEffectType &&
          type != zoomTransitionEffectType) {
        continue;
      }
      final p = e['parameters'] as Map?;
      if (p == null) continue;
      if (p['leftClipId'] == x.clipId || p['rightClipId'] == x.clipId) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    final old = effects
        .where(
          (e) =>
              isSpeedCurveEffect(e as Map) &&
              e['owner']['kind'] == 'clip' &&
              e['owner']['id'] == x.clipId,
        )
        .toList();
    if (old.length > 1) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (old.isNotEmpty) {
      final existing = old.single as Map;
      final existingPoints = [
        for (final p in existing['parameters']['points'] as List)
          SpeedCurvePoint.fromJson(Map<String, dynamic>.from(p as Map)),
      ];
      final same = existing['enabled'] == true &&
          existingPoints.length == x.points.length &&
          List.generate(
            x.points.length,
            (i) =>
                existingPoints[i].u == x.points[i].u &&
                existingPoints[i].rate == x.points[i].rate,
          ).every((v) => v);
      if (same) return before;
    }
    final eid = old.isEmpty ? id() : old.single['id'] as String;
    effects.removeWhere((e) => e['id'] == eid);
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'clip', 'id': x.clipId},
      'pluginVersion': speedCurvePluginVersion,
      'enabled': true,
      'keyframes': [],
      'extensions': <String, dynamic>{},
      'type': speedCurveEffectType,
      'parameters': {
        'points': [for (final p in x.points) p.toJson()],
      },
    });
    clip['timeMap'] = {
      'kind': 'linear',
      'rate': map.averageRate.toJson(),
    };
    clip['sourceRange'] = {
      'start': clip['sourceRange']['start'],
      'duration': map.sourceDuration.toJson(),
    };
    // project_semantics owner invariant: clip-owned effect must be listed.
    final ids = List<dynamic>.from(clip['effectIds'] as List);
    if (!ids.contains(eid)) ids.add(eid);
    clip['effectIds'] = ids;
    clip['version'] = version(x.clipId);
  }
  if (hasSpeedCurveEffects(d)) {
    final features = List<String>.from(d['requiredFeatures'] as List);
    if (!features.contains(speedCurveRequiredFeature)) {
      d['requiredFeatures'] = [...features, speedCurveRequiredFeature];
    }
  } else {
    d['requiredFeatures'] = [
      for (final f in d['requiredFeatures'] as List)
        if (f != speedCurveRequiredFeature) f,
    ];
  }
  final seq = ownerSeq ?? sequences.first as Map;
  final oldSeqVersion = seq['version'] as String;
  final newSeqVersion = version(seq['id'] as String);
  seq['version'] = newSeqVersion;

  final queue = <({String id, String oldVer, String newVer})>[
    (
      id: seq['id'] as String,
      oldVer: oldSeqVersion,
      newVer: newSeqVersion,
    ),
  ];
  final visited = <String>{seq['id'] as String};
  while (queue.isNotEmpty) {
    final cur = queue.removeAt(0);
    for (final rawHost in sequences) {
      final host = rawHost as Map;
      var hostChanged = false;
      for (final rawTrack in host['tracks'] as List) {
        final t = rawTrack as Map;
        for (final rawItem in t['items'] as List) {
          final item = rawItem as Map;
          final src = item['source'];
          if (src is Map &&
              src['kind'] == 'sequence' &&
              src['id'] == cur.id &&
              src['version'] == cur.oldVer) {
            if (t['locked'] == true) {
              throw const StudioException('FIELD_LOCKED');
            }
            src['version'] = cur.newVer;
            item['version'] = version(item['id'] as String);
            hostChanged = true;
          }
        }
      }
      final hostId = host['id'] as String;
      if (hostChanged && visited.add(hostId)) {
        final oldHostVer = host['version'] as String;
        final newHostVer = version(hostId);
        host['version'] = newHostVer;
        queue.add((id: hostId, oldVer: oldHostVer, newVer: newHostVer));
      }
    }
  }

  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

void _requireFirstSequenceVideoTracksUnlocked(Map seq) {
  for (final t in seq['tracks'] as List) {
    if (t['kind'] == 'video' && t['locked'] == true) {
      throw const StudioException('FIELD_LOCKED');
    }
  }
}

bool _isSequenceFileLutEffect(Map effect, String sequenceId) {
  if (effect['enabled'] == false) return false;
  final type = effect['type'];
  if (type is! String || !isS2FileLutEffectType(type)) return false;
  final owner = effect['owner'];
  if (owner is! Map || owner['kind'] != 'sequence') return false;
  if (owner['id'] != sequenceId) return false;
  return true;
}

ProjectDocument _fileLutEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson();
  final seq = d['sequences'][0] as Map;
  final effects = d['effects'] as List;
  _requireFirstSequenceVideoTracksUnlocked(seq);
  final sequenceId = seq['id'] as String;

  if (op is RemoveFileLut) {
    final existing = [
      for (final e in effects)
        if (_isSequenceFileLutEffect(e as Map, sequenceId)) e,
    ];
    if (existing.isEmpty) throw const StudioException('NOT_FOUND');
    if (op.effectId != null) {
      final match = existing.where((e) => e['id'] == op.effectId).toList();
      if (match.isEmpty) throw const StudioException('NOT_FOUND');
      effects.removeWhere((e) => e['id'] == op.effectId);
    } else {
      final ids = {for (final e in existing) e['id'] as String};
      effects.removeWhere((e) => ids.contains((e as Map)['id']));
    }
  } else {
    final x = op as SetFileLut;
    validateS2FileLutCubeTextForWrite(x.cubeText);
    final existing = [
      for (final e in effects)
        if (_isSequenceFileLutEffect(e as Map, sequenceId)) e,
    ];
    final eid = existing.isEmpty ? id() : existing.first['id'] as String;
    // Replace: remove all sequence file LUTs, then add one.
    final removeIds = {for (final e in existing) e['id'] as String};
    effects.removeWhere((e) => removeIds.contains((e as Map)['id']));
    effects.add({
      'id': eid,
      'version': version(eid),
      'owner': {'kind': 'sequence', 'id': sequenceId},
      'pluginVersion': '1.0.0',
      'enabled': true,
      'keyframes': <dynamic>[],
      'extensions': <String, dynamic>{},
      'type': 'fileLut',
      'parameters': <String, dynamic>{
        'cubeText': x.cubeText,
      },
    });
  }
  seq['version'] = version(sequenceId);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _dissolveEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), seq = d['sequences'][0];
  final list = d['transitions'] as List;
  final tracks = seq['tracks'] as List;
  if (op is RemoveDissolve) {
    final found = list.where((t) => t['id'] == op.transitionId).toList();
    if (found.isEmpty) throw const StudioException('NOT_FOUND');
    final track = tracks.singleWhere((t) => t['id'] == found.single['trackId']);
    if (track['locked'] == true) throw const StudioException('FIELD_LOCKED');
    for (final c in track['items']) {
      if ([
            found.single['leftClipId'],
            found.single['rightClipId'],
          ].contains(c['id']) &&
          (c['lockedFields'] as List).any(
            (f) =>
                f == '*' ||
                f == 'transitions' ||
                (f as String).startsWith('transitions.'),
          )) {
        throw const StudioException('FIELD_LOCKED');
      }
    }
    list.removeWhere((t) => t['id'] == op.transitionId);
  } else {
    final x = op as SetDissolve;
    final matches = tracks
        .where((t) => (t['items'] as List).any((c) => c['id'] == x.leftClipId))
        .toList();
    if (matches.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final track = matches.single;
    if (track['locked'] == true) throw const StudioException('FIELD_LOCKED');
    final left = (track['items'] as List).singleWhere(
      (c) => c['id'] == x.leftClipId,
    );
    for (final c in (track['items'] as List).where(
      (c) => [x.leftClipId, x.rightClipId].contains(c['id']),
    )) {
      if (c['source'] != null &&
          (c['lockedFields'] as List).any(
            (f) =>
                f == '*' ||
                f == 'transitions' ||
                (f as String).startsWith('transitions.'),
          )) {
        throw const StudioException('FIELD_LOCKED');
      }
    }
    // Refuse speedCurve / non-1 linear before fromJson handle checks so the
    // surface code matches requireDissolveProfile (TRANSITION_PROFILE_UNSUPPORTED)
    // rather than TRANSITION_HANDLE_MISSING from average-rate contraction.
    for (final cid in [x.leftClipId, x.rightClipId]) {
      final c = (track['items'] as List).cast<Map?>().firstWhere(
            (c) => c?['id'] == cid,
            orElse: () => null,
          );
      if (c == null) throw const StudioException('CLIP_NOT_FOUND');
      if (c['timeMap']['kind'] != 'linear' ||
          Q.fromJson(c['timeMap']['rate']) != Q.of(1) ||
          clipHasSpeedCurveEffect(d, cid)) {
        throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
      }
    }
    final old = list
        .where(
          (t) =>
              t['leftClipId'] == x.leftClipId &&
              t['rightClipId'] == x.rightClipId,
        )
        .toList();
    if (old.isNotEmpty &&
        Q.fromJson(old.single['before']) == x.before &&
        Q.fromJson(old.single['after']) == x.after &&
        old.single['enabled'] == true) {
      return before;
    }
    final tid = old.isEmpty ? id() : old.single['id'] as String;
    list.removeWhere((t) => t['id'] == tid);
    list.add({
      'id': tid,
      'version': version(tid),
      'sequenceId': seq['id'],
      'trackId': track['id'],
      'leftClipId': x.leftClipId,
      'rightClipId': x.rightClipId,
      'cut':
          (Q.fromJson(left['timelineRange']['start']) +
                  Q.fromJson(left['timelineRange']['duration']))
              .toJson(),
      'before': x.before.toJson(),
      'after': x.after.toJson(),
      'kind': track['kind'] == 'audio' ? 'audioEqualPower' : 'dissolve',
      'curve': 'linear',
      'missingHandlePolicy': 'reject',
      'enabled': true,
    });
  }
  seq['version'] = version(seq['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

final class SetClipTransform extends EditOperation {
  SetClipTransform(this.clipId, Map<String, double> parameters)
    : parameters = Map.unmodifiable(parameters) {
    validateTransform2d(this.parameters);
  }
  final String clipId;
  final Map<String, double> parameters;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setClipTransform',
    'clipId': clipId,
    'parameters': parameters,
  };
}

final class SetClipCrop extends EditOperation {
  SetClipCrop(this.clipId, Map<String, double> value)
    : parameters = Map.unmodifiable(value) {
    validateStaticRaster('crop', parameters);
  }
  final String clipId;
  final Map<String, double> parameters;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setClipCrop',
    'clipId': clipId,
    'parameters': parameters,
  };
}

final class SetClipColorBasic extends EditOperation {
  SetClipColorBasic(this.clipId, Map<String, double> value)
    : parameters = Map.unmodifiable(value) {
    validateStaticRaster('colorBasic', parameters);
  }
  final String clipId;
  final Map<String, double> parameters;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setClipColorBasic',
    'clipId': clipId,
    'parameters': parameters,
  };
}

ProjectDocument _setStaticVisual(
  ProjectDocument before,
  String clipId,
  String type,
  Map<String, double> parameters,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson(), s = d['sequences'][0];
  for (final t in s['tracks']) {
    for (final c in t['items']) {
      if (c['id'] != clipId || c['source'] == null) continue;
      if (t['kind'] != 'video') {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (t['locked'] == true ||
          (c['lockedFields'] as List).any(
            (v) =>
                v == '*' ||
                v == 'effects' ||
                v == 'effectIds' ||
                (v as String).startsWith('effects.') ||
                v.startsWith('effectIds.'),
          )) {
        throw const StudioException('FIELD_LOCKED');
      }
      final existing = admittedClipEffects(
        d,
        c,
      ).where((e) => e['type'] == type);
      final Map? old = existing.isEmpty ? null : existing.single;
      if (type == 'transform2d' &&
          old != null &&
          (old['keyframes'] as List).isNotEmpty) {
        throw const StudioException(
          'ANIMATED_TRANSFORM_REQUIRES_EXPLICIT_KEYFRAME_EDIT',
        );
      }
      if (old != null &&
          old['enabled'] == true &&
          contentHash(old['parameters']) == contentHash(parameters)) {
        return before;
      }
      final eid = old?['id'] as String? ?? id();
      final effect = {
        'id': eid,
        'version': version(eid),
        'owner': {'kind': 'clip', 'id': c['id']},
        'type': type,
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': parameters,
        'keyframes': <dynamic>[],
        'extensions': <String, dynamic>{},
      };
      d['effects'] = [
        for (final e in d['effects'])
          if (e['id'] != eid) e,
        effect,
      ];
      c['effectIds'] = [
        eid,
        for (final i in c['effectIds'])
          if (i != eid) i,
      ];
      (c['effectIds'] as List).sort(
        (a, b) => visualEffectOrder
            .indexOf(
              (d['effects'] as List).singleWhere((e) => e['id'] == a)['type'],
            )
            .compareTo(
              visualEffectOrder.indexOf(
                (d['effects'] as List).singleWhere((e) => e['id'] == b)['type'],
              ),
            ),
      );
      c['version'] = version(c['id']);
      s['version'] = version(s['id']);
      final result = ProjectDocument.fromJson(d);
      requireLocalEditingWritable(result);
      return result;
    }
  }
  throw const StudioException('CLIP_NOT_FOUND');
}

final class SetOpacityKeyframe extends EditOperation {
  const SetOpacityKeyframe(
    this.clipId,
    this.time,
    this.value, {
    this.interpolation = 'linear',
  });
  final String clipId;
  final Q time;
  final double value;
  final String interpolation;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setOpacityKeyframe',
    'clipId': clipId,
    'localTime': time.toJson(),
    'value': value,
    'interpolation': interpolation,
  };
}

final class RemoveOpacityKeyframe extends EditOperation {
  const RemoveOpacityKeyframe(this.clipId, this.time);
  final String clipId;
  final Q time;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeOpacityKeyframe',
    'clipId': clipId,
    'localTime': time.toJson(),
  };
}

ProjectDocument _opacityKeyframeEdit(
  ProjectDocument before,
  EditOperation operation,
  VersionAllocator version,
  IdAllocator id,
) {
  final adding = operation is SetOpacityKeyframe;
  final clipId = adding
      ? operation.clipId
      : (operation as RemoveOpacityKeyframe).clipId;
  final time = adding
      ? operation.time
      : (operation as RemoveOpacityKeyframe).time;
  var d = before.toJson();
  final sequence = d['sequences'][0];
  Map? selected;
  Map? track;
  for (final t in sequence['tracks']) {
    for (final c in t['items']) {
      if (c['id'] == clipId && c['source'] != null) {
        selected = c;
        track = t;
      }
    }
  }
  if (selected == null) throw const StudioException('CLIP_NOT_FOUND');
  if (track!['kind'] != 'video') {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  if (track['locked'] == true ||
      (selected['lockedFields'] as List).any(
        (v) =>
            v == '*' ||
            v == 'effects' ||
            v == 'effectIds' ||
            (v as String).startsWith('effects.') ||
            v.startsWith('effectIds.'),
      )) {
    throw const StudioException('FIELD_LOCKED');
  }
  if (time < Q.of(0) ||
      time > Q.fromJson(selected['timelineRange']['duration'])) {
    throw const StudioException('KEYFRAME_OUT_OF_RANGE');
  }
  final fps = FrameRate(sequence['frameRate']['n'], sequence['frameRate']['d']);
  if (fps.quantize(time, Rounding.tiesToEven) != time) {
    throw const StudioException('KEYFRAME_NOT_ON_FRAME');
  }
  if (adding &&
      (!operation.value.isFinite ||
          operation.value < 0 ||
          operation.value > 1)) {
    throw const StudioException('OPACITY_RANGE');
  }
  if (adding && !['hold', 'linear'].contains(operation.interpolation)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final allIds = selected['effectIds'] as List;
  final ids = admittedClipEffects(
    d,
    selected,
  ).where((e) => e['type'] == 'opacity').map((e) => e['id']).toList();
  Map effect;
  if (ids.isEmpty) {
    if (!adding) throw const StudioException('KEYFRAME_NOT_FOUND');
    final eid = id();
    effect = {
      'id': eid,
      'version': '0',
      'owner': {'kind': 'clip', 'id': clipId},
      'type': 'opacity',
      'pluginVersion': '1.0.0',
      'enabled': true,
      'parameters': {'value': operation.value},
      'keyframes': <Map>[],
      'extensions': <String, dynamic>{},
    };
    (d['effects'] as List).add(effect);
    selected['effectIds'] = [...allIds, eid];
  } else {
    effect =
        (d['effects'] as List).singleWhere((e) => e['id'] == ids.single) as Map;
  }
  final points = List<Map>.from(effect['keyframes']);
  final index = points.indexWhere((k) => Q.fromJson(k['localTime']) == time);
  if (adding) {
    final op = operation;
    if (index >= 0 &&
        points[index]['value'] == op.value &&
        points[index]['interpolation'] == op.interpolation) {
      return before;
    }
    final key = {
      'id': index >= 0 ? points[index]['id'] : id(),
      'param': 'value',
      'localTime': time.toJson(),
      'value': op.value,
      'interpolation': op.interpolation,
      'easing': null,
    };
    if (index >= 0) {
      points[index] = key;
    } else {
      points.add(key);
    }
  } else {
    if (index < 0) throw const StudioException('KEYFRAME_NOT_FOUND');
    points.removeAt(index);
  }
  points.sort(
    (a, b) => Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime'])),
  );
  effect['keyframes'] = points;
  effect['version'] = version(effect['id']);
  selected['version'] = version(clipId);
  sequence['version'] = version(sequence['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

void _normalizeOpacityOwners(
  Map<String, dynamic> d,
  VersionAllocator version,
  IdAllocator id,
  ProjectDocument before,
  EditOperation operation,
) {
  final previous = before.toJson();
  final oldClips = {
    for (final sequence in previous['sequences'])
      for (final track in sequence['tracks'])
        for (final c in track['items'])
          if (c['source'] != null) c['id']: c,
  };
  final effects = {for (final e in d['effects']) e['id']: e};
  final kept = <String, Map>{};
  for (final s in d['sequences']) {
    for (final t in s['tracks']) {
      for (final c in t['items']) {
        if (c['source'] == null) continue;
        final ids = <String>[];
        for (final eid in c['effectIds']) {
          var e = effects[eid] as Map;
          if (e['owner']['id'] != c['id']) {
            final fresh = id();
            e = {
              ...e,
              'id': fresh,
              'version': version(fresh),
              'owner': {'kind': 'clip', 'id': c['id']},
            };
          }
          final old =
              oldClips[c['id']] ?? oldClips[effects[eid]['owner']['id']];
          if ((e['keyframes'] as List).isNotEmpty && old != null) {
            final ownerChanged = e['id'] != eid;
            final duration = Q.fromJson(c['timelineRange']['duration']);
            var offset = Q.of(0);
            if (operation is SplitClip) {
              offset =
                  Q.fromJson(c['timelineRange']['start']) -
                  Q.fromJson(old['timelineRange']['start']);
            } else if (operation is TrimClip ||
                operation is RollCut ||
                operation is SlideClip) {
              offset =
                  (Q.fromJson(c['sourceRange']['start']) -
                      Q.fromJson(old['sourceRange']['start'])) /
                  Q.fromJson(old['timeMap']['rate']);
            }
            final crop =
                offset != Q.of(0) ||
                duration != Q.fromJson(old['timelineRange']['duration']);
            if (crop &&
                (old['lockedFields'] as List).any(
                  (v) =>
                      v == '*' ||
                      v == 'effects' ||
                      v == 'effectIds' ||
                      (e['type'] == 'gain' && v == 'gain') ||
                      (v as String).startsWith('effects.') ||
                      v.startsWith('effectIds.'),
                )) {
              throw const StudioException('FIELD_LOCKED');
            }
            if (crop || ownerChanged) {
              e = {
                ...e,
                'version': ownerChanged ? e['version'] : version(e['id']),
                'keyframes': crop
                    ? switch (e['type']) {
                        'opacity' => cropOpacityPoints(e, offset, duration, id),
                        'gain' => cropGainPoints(e, offset, duration, id),
                        'transform2d' => cropTransformPoints(
                          e,
                          offset,
                          duration,
                          id,
                        ),
                        _ => throw const StudioException(
                          'UNSUPPORTED_EDIT_TECHNIQUE',
                        ),
                      }
                    : List<Map>.from(e['keyframes']),
              };
              if (ownerChanged) {
                e['keyframes'] = [
                  for (final k in e['keyframes']) {...k, 'id': id()},
                ];
              }
            }
          }
          ids.add(e['id'] as String);
          kept[e['id'] as String] = e;
        }
        c['effectIds'] = ids;
      }
    }
  }
  d['effects'] = kept.values.toList();
  syncSpeedCurveRequiredFeature(d);
}

ProjectDocument _setOpacity(
  ProjectDocument before,
  SetClipOpacity op,
  VersionAllocator version,
  IdAllocator id,
) {
  if (!op.value.isFinite || op.value < 0 || op.value > 1) {
    throw const StudioException('OPACITY_RANGE');
  }
  final cached = isInCompoundBatch ? internalDecodedCache[before] : null;
  final usePathCopy = cached != null;
  final d = usePathCopy ? cached : before.toJson();
  final s = d['sequences'][0];
  final tracks = s['tracks'] as List;
  for (var trackIdx = 0; trackIdx < tracks.length; trackIdx++) {
    final t = tracks[trackIdx];
    final items = t['items'] as List;
    for (var clipIdx = 0; clipIdx < items.length; clipIdx++) {
      final c = items[clipIdx];
      if (c['id'] != op.clipId || c['source'] == null) continue;
      if (t['kind'] != 'video') {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (t['locked'] == true ||
          (c['lockedFields'] as List).any(
            (v) =>
                v == 'effectIds' ||
                v == 'effects' ||
                v == '*' ||
                (v as String).startsWith('effectIds.') ||
                v.startsWith('effects.'),
          )) {
        throw const StudioException('FIELD_LOCKED');
      }
      final allIds = c['effectIds'] as List;
      final ids = admittedClipEffects(
        d,
        c,
      ).where((e) => e['type'] == 'opacity').map((e) => e['id']).toList();
      if (ids.isNotEmpty &&
          ((d['effects'] as List).singleWhere(
                    (e) => e['id'] == ids.single,
                  )['keyframes']
                  as List)
              .isNotEmpty) {
        throw const StudioException(
          'ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT',
        );
      }
      if (ids.isEmpty && op.value == 1) return before;
      Map? existing = ids.isEmpty
          ? null
          : (d['effects'] as List).singleWhere((e) => e['id'] == ids.single)
                as Map;
      if (existing != null &&
          existing['parameters']['value'] == op.value &&
          existing['enabled'] == true) {
        return before;
      }
      final eid = existing?['id'] as String? ?? id();
      final e = <String, dynamic>{
        'id': eid,
        'version': version(eid),
        'owner': {'kind': 'clip', 'id': c['id']},
        'type': 'opacity',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {'value': op.value},
        'keyframes': <dynamic>[],
        'extensions': <String, dynamic>{},
      };
      final nextClipVersion = version(c['id']);
      final nextSeqVersion = version(s['id']);
      final Map<String, dynamic> nextRoot;
      if (usePathCopy) {
        nextRoot = pathCopyClipOpacityRoot(
          sourceRoot: d,
          trackIndex: trackIdx,
          clipIndex: clipIdx,
          effectId: eid,
          nextEffect: e,
          nextClipVersion: nextClipVersion,
          nextSequenceVersion: nextSeqVersion,
        );
      } else {
        d['effects'] = [
          for (final old in d['effects'])
            if (old['id'] != eid) old,
          e,
        ];
        c['effectIds'] = [
          for (final i in allIds)
            if (i != eid) i,
          eid,
        ];
        c['version'] = nextClipVersion;
        s['version'] = nextSeqVersion;
        nextRoot = d;
      }
      final result = ProjectDocument.fromJson(nextRoot);
      if (usePathCopy) {
        final collided = existing == null &&
            ((d['effects'] as List).any((old) => (old as Map)['id'] == eid) ||
                allIds.contains(eid));
        if (!collided) {
          internalOpacityFootprint[result] = SetClipOpacityFootprint(
            parent: before,
            trackIndex: trackIdx,
            clipIndex: clipIdx,
            clipId: op.clipId,
            effectId: eid,
          );
        }
      }
      requireLocalEditingWritable(result);
      return result;
    }
  }
  throw const StudioException('CLIP_NOT_FOUND');
}

final class SetMasterAudio extends EditOperation {
  const SetMasterAudio({
    this.gainDb = 0,
    this.pan = 0,
    this.muted = false,
    this.solo = false,
  });
  final double gainDb, pan;
  final bool muted, solo;
  @override
  Map<String, Object?> toJson() {
    AudioBus(
      id: 'validation',
      inputs: const [],
      gainDb: gainDb,
      pan: pan,
      muted: muted,
      solo: solo,
    );
    return {
      'kind': 'setMasterAudio',
      'gainDb': gainDb,
      'pan': pan,
      'muted': muted,
      'solo': solo,
    };
  }
}

final class RenameProject extends EditOperation {
  const RenameProject(this.title);
  final String title;
  @override
  Map<String, Object?> toJson() => {'kind': 'renameProject', 'title': title};
}

/// One atomic caption-set command; rich unsupported fields are never discarded.
final class SetCaptions extends EditOperation {
  SetCaptions(CaptionStore value, {this.automatic = false})
    : _json = jsonEncode([
        for (final c in value.cues) c.toProjectJson('pending'),
      ]);
  final String _json;
  final bool automatic;
  List<CaptionCue> get cues => (jsonDecode(_json) as List)
      .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
      .toList();
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setCaptions',
    'automatic': automatic,
    'cues': jsonDecode(_json),
  };
}

/// Explicit source-interval crop of one source-anchored caption, recorded as
/// one repository command. The crop itself is [applyExplicitSourceCaptionCrop];
/// a refusal without a code returns the unchanged document, so the repository
/// inserts no command. A refusal with an existing code throws.
/// Sets or clears `studio.captionMotion.v2` for a single project caption cue.
///
/// Undo/redo uses repository snapshot `before_ref` / `after_ref`; never alters
/// `field_invert`.
final class SetCaptionMotion extends EditOperation {
  const SetCaptionMotion({required this.captionId, required this.spec});
  final String captionId;
  final CaptionMotionSpec? spec;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'setCaptionMotion',
    'captionId': captionId,
    'spec': spec?.toJson(),
  };
}

final class ExplicitSourceCaptionCrop extends EditOperation {
  const ExplicitSourceCaptionCrop({
    required this.captionId,
    required this.removeStart,
    required this.removeDuration,
    required this.confirmed,
  });
  final String captionId;
  final Q removeStart;
  final Q removeDuration;
  final bool confirmed;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'explicitSourceCaptionCrop',
    'captionId': captionId,
    'removeStart': removeStart.toJson(),
    'removeDuration': removeDuration.toJson(),
    'confirmed': confirmed,
  };
}

/// One atomic marker-set command. Labels stay as project metadata and are
/// never burned into preview or export media.
final class SetMarkers extends EditOperation {
  SetMarkers(MarkerStore value)
    : _json = jsonEncode([for (final m in value.markers) m.toJson()]);
  final String _json;
  List<TimelineMarker> get markers => (jsonDecode(_json) as List)
      .map((m) => TimelineMarker.fromJson(m as Map<String, dynamic>))
      .toList();
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setMarkers',
    'markers': jsonDecode(_json),
  };
}

final class AppendVideoAsset extends EditOperation {
  AppendVideoAsset({
    required Map<String, dynamic> asset,
    required Map<String, dynamic> blob,
    required Map<String, dynamic> rights,
    required this.clipId,
    this.matchEmptySequence = false,
  }) : _encoded = jsonEncode({'asset': asset, 'blob': blob, 'rights': rights});
  final String _encoded, clipId;
  final bool matchEmptySequence;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'appendVideoAsset',
    ...Map<String, Object?>.from(jsonDecode(_encoded) as Map),
    'clipId': clipId,
    'matchEmptySequence': matchEmptySequence,
  };
}

final class SplitClip extends EditOperation {
  const SplitClip(this.clipId, this.at, this.rightId);
  final String clipId, rightId;
  final Q at;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'splitClip',
    'clipId': clipId,
    'at': at.toJson(),
    'rightId': rightId,
  };
}

final class MoveClip extends EditOperation {
  const MoveClip(this.clipId, this.delta);
  final String clipId;
  final Q delta;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'moveClip',
    'clipId': clipId,
    'delta': delta.toJson(),
  };
}

final class DeleteClip extends EditOperation {
  const DeleteClip(this.clipId, {this.ripple = false});
  final String clipId;
  final bool ripple;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'deleteClip',
    'clipId': clipId,
    'ripple': ripple,
  };
}

final class TrimClip extends EditOperation {
  const TrimClip(this.clipId, this.edge, this.delta, {this.ripple = false});
  final String clipId, edge;
  final Q delta;
  final bool ripple;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'trimClip',
    'clipId': clipId,
    'edge': edge,
    'delta': delta.toJson(),
    'ripple': ripple,
  };
}

final class SlipClip extends EditOperation {
  const SlipClip(this.clipId, this.sourceDelta);
  final String clipId;
  final Q sourceDelta;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'slipClip',
    'clipId': clipId,
    'sourceDelta': sourceDelta.toJson(),
  };
}

final class RollCut extends EditOperation {
  const RollCut(this.leftId, this.rightId, this.delta);
  final String leftId, rightId;
  final Q delta;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'rollCut',
    'leftId': leftId,
    'rightId': rightId,
    'delta': delta.toJson(),
  };
}

final class SlideClip extends EditOperation {
  const SlideClip(this.leftId, this.clipId, this.rightId, this.delta);
  final String leftId, clipId, rightId;
  final Q delta;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'slideClip',
    'leftId': leftId,
    'clipId': clipId,
    'rightId': rightId,
    'delta': delta.toJson(),
  };
}

/// Pure edit algebra over detached documents. IDs/version allocations are explicit
/// dependencies. No DB, network, media writes or source mutation occurs here.
ProjectDocument applyEdit(
  ProjectDocument before,
  EditOperation operation, {
  required VersionAllocator nextVersion,
  required IdAllocator newId,
}) {
  if (!isInCompoundBatch) {
    requireLocalEditingWritable(before);
  }
  if (operation is CompoundEditOperation) {
    return _applyCompoundEdit(before, operation, nextVersion, newId);
  }
  if (operation is MakeCompound) {
    return _makeCompound(before, operation, nextVersion, newId);
  }
  if (operation is UpgradeNest) {
    return _upgradeNest(before, operation, nextVersion, newId);
  }
  if (operation is CommitNestedWriteback) {
    return _commitNestedWriteback(before, operation, nextVersion, newId);
  }
  if (operation is SetTrackState) {
    return _setTrackState(before, operation, nextVersion);
  }
  if (operation is SetVisualTrackMuteSolo) {
    return _setVisualTrackMuteSolo(before, operation, nextVersion);
  }
  if (operation is AddTrack) {
    return _addTrack(before, operation, nextVersion);
  }
  if (operation is RemoveTrack) {
    return _removeTrack(before, operation, nextVersion);
  }
  if (operation is AppendAudioAsset) {
    return _appendAudioAsset(before, operation, nextVersion, newId);
  }
  if (operation is MoveClips) {
    return _moveClips(before, operation, nextVersion, newId);
  }
  if (operation is RippleDeleteClips) {
    return _rippleDeleteClips(before, operation, nextVersion, newId);
  }
  if (operation is RippleTrimClip) {
    return _rippleTrimClip(before, operation, nextVersion, newId);
  }
  if (operation is GroupClips ||
      operation is UngroupClips ||
      operation is LiftClips ||
      operation is PasteClips) {
    return _clipboardEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetOpacityKeyframe || operation is RemoveOpacityKeyframe) {
    return _opacityKeyframeEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetGainKeyframe || operation is RemoveGainKeyframe) {
    return _gainKeyframeEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetTransformKeyframe ||
      operation is RemoveTransformKeyframe) {
    return _transformKeyframeEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetRasterEffectKeyframe ||
      operation is RemoveRasterEffectKeyframe) {
    return _rasterKeyframeEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetSequenceBackgroundRgba) {
    return _setSequenceBackgroundRgba(before, operation, nextVersion);
  }
  if (operation is SetDissolve || operation is RemoveDissolve) {
    return _dissolveEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetLumaWipe || operation is RemoveLumaWipe) {
    return _lumaWipeEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetPushTransition || operation is RemovePushTransition) {
    return _pushTransitionEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetSlideTransition || operation is RemoveSlideTransition) {
    return _slideTransitionEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetWipeTransition || operation is RemoveWipeTransition) {
    return _wipeTransitionEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetDipToColorTransition ||
      operation is RemoveDipToColorTransition) {
    return _dipToColorTransitionEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetIrisWipeTransition ||
      operation is RemoveIrisWipeTransition) {
    return _irisWipeTransitionEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetClockWipeTransition ||
      operation is RemoveClockWipeTransition) {
    return _clockWipeTransitionEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetZoomTransition ||
      operation is RemoveZoomTransition) {
    return _zoomTransitionEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetSpeedCurve || operation is RemoveSpeedCurve) {
    return _speedCurveEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetFileLut || operation is RemoveFileLut) {
    return _fileLutEdit(before, operation, nextVersion, newId);
  }
  // G3: Split/Trim/Roll/Slide (and rate-based topology) refuse on speed-curve clips.
  if (operation is SplitClip ||
      operation is TrimClip ||
      operation is RollCut ||
      operation is SlideClip ||
      operation is RippleTrimClip) {
    final d = before.toJson();
    final ids = <String>[
      if (operation is SplitClip) operation.clipId,
      if (operation is TrimClip) operation.clipId,
      if (operation is RollCut) ...[operation.leftId, operation.rightId],
      if (operation is SlideClip) ...[
        operation.leftId,
        operation.clipId,
        operation.rightId,
      ],
      if (operation is RippleTrimClip) operation.clipId,
    ];
    for (final id in ids) {
      if (clipHasSpeedCurveEffect(d, id)) {
        throw const StudioException(speedCurveEditRequiresConstantRate);
      }
    }
  }
  // Do not silently move/drop a transition or luma pair operator when editing
  // its topology. Explicit removal is reversible; slip remains allowed if
  // handles revalidate.
  if (((before.toJson()['transitions'] as List).isNotEmpty ||
          hasLumaWipeEffects(before.toJson())) &&
      (operation is SplitClip ||
          operation is TrimClip ||
          operation is MoveClip ||
          operation is RollCut ||
          operation is SlideClip)) {
    throw const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL');
  }
  if (operation is SetClipTransform) {
    return _setStaticVisual(
      before,
      operation.clipId,
      'transform2d',
      operation.parameters,
      nextVersion,
      newId,
    );
  }
  if (operation is SetClipCrop) {
    return _setStaticVisual(
      before,
      operation.clipId,
      'crop',
      operation.parameters,
      nextVersion,
      newId,
    );
  }
  if (operation is SetClipColorBasic) {
    return _setStaticVisual(
      before,
      operation.clipId,
      'colorBasic',
      operation.parameters,
      nextVersion,
      newId,
    );
  }
  if (operation is SetClipOpacity) {
    return _setOpacity(before, operation, nextVersion, newId);
  }
  if (operation is SetClipGain) {
    return _setClipGain(before, operation, nextVersion, newId);
  }
  if (operation is SetClipMask) {
    return _setClipMask(before, operation, nextVersion, newId);
  }
  if (operation is RemoveClipMask) {
    return _removeClipMask(before, operation, nextVersion);
  }
  if (operation is SetClipMaskTransform) {
    return _setClipMaskTransform(before, operation, nextVersion);
  }
  if (operation is SetClipMaskTransformKeyframe ||
      operation is RemoveClipMaskTransformKeyframe) {
    return _clipMaskTransformKeyframeEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetCaptionStyle) {
    return _setCaptionStyle(before, operation, nextVersion, newId);
  }
  if (operation is RemoveCaptionStyle) {
    return _removeCaptionStyle(before, operation, nextVersion);
  }
  if (operation is SetEffectEnabled) {
    return _setEffectEnabled(before, operation, nextVersion);
  }
  if (operation is DiscardPreviewProxies) {
    return _discardPreviewProxies(before, operation, nextVersion);
  }
  if (operation is AttachPreviewProxies) {
    return _attachPreviewProxies(before, operation, nextVersion);
  }
  if (operation is SetCaptionMotion) {
    final d = before.toJson();
    final captions = (d['captions'] as List).cast<Map>();
    Map? target;
    for (final c in captions) {
      if (c['id'] == operation.captionId) {
        target = c;
        break;
      }
    }
    if (target == null) {
      throw const StudioException('REF_NOT_FOUND', '/captions');
    }
    final trackId = target['trackId'] as String?;
    final locked = (d['sequences'][0]['tracks'] as List).any(
      (t) =>
          t['id'] == trackId && t['kind'] == 'caption' && t['locked'] == true,
    );
    if (locked) {
      throw const StudioException('FIELD_LOCKED');
    }
    final currentMotion = readProjectCaptionMotion(d);
    final nextMotion = operation.spec == null
        ? currentMotion.remove(operation.captionId)
        : currentMotion.upsert(operation.captionId, operation.spec!);
    final updated = writeProjectCaptionMotion(d, nextMotion);
    if (contentHash(updated['extensions']) == contentHash(d['extensions'])) {
      return before;
    }
    for (final seq in updated['sequences'] as List) {
      seq['version'] = nextVersion(seq['id'] as String);
    }
    return ProjectDocument.fromJson(updated);
  }
  if (operation is ExplicitSourceCaptionCrop) {
    final result = applyExplicitSourceCaptionCrop(
      before,
      captionId: operation.captionId,
      removeStart: operation.removeStart,
      removeDuration: operation.removeDuration,
      confirmed: operation.confirmed,
      newId: newId,
    );
    if (!result.applied) return before;
    // The repository requires a changed sequence definition to carry a new
    // sequence version (IMMUTABLE_VERSION_CONFLICT). Allocate it here so the
    // passed crop algorithm in explicit_source_caption_crop.dart is untouched.
    final d = result.document.toJson();
    final previous = {
      for (final c in before.toJson()['captions'] as List) c['id']: c,
    };
    for (final c in d['captions'] as List) {
      final prev = previous[c['id']];
      final left = prev == null
          ? null
          : (Map<String, dynamic>.from(prev)..remove('version'));
      final right = Map<String, dynamic>.from(c)..remove('version');
      if (left == null || contentHash(left) != contentHash(right)) {
        c['version'] = nextVersion(c['id'] as String);
      }
    }
    for (final seq in d['sequences'] as List) {
      seq['version'] = nextVersion(seq['id'] as String);
    }
    return ProjectDocument.fromJson(d);
  }
  if (operation is ExtractAudioClip ||
      operation is LinkAudioVideo ||
      operation is UnlinkAudioVideo ||
      operation is SetAudioTrackState ||
      ((before.toJson()['sequences'][0]['tracks'] as List).any(
            (t) => t['kind'] == 'audio',
          ) &&
          operation is! SetMasterAudio &&
          operation is! SetAudioBusRoutes &&
          operation is! SetClipGain &&
          operation is! SetGainKeyframe &&
          operation is! RemoveGainKeyframe &&
          operation is! SetTransformKeyframe &&
          operation is! RemoveTransformKeyframe &&
          operation is! SetRasterEffectKeyframe &&
          operation is! RemoveRasterEffectKeyframe &&
          operation is! RenameProject &&
          operation is! SetCaptions &&
          operation is! SetMarkers &&
          operation is! ExplicitSourceCaptionCrop &&
          operation is! SetCaptionMotion &&
          operation is! AppendVideoAsset &&
          operation is! MakeCompound &&
          operation is! UpgradeNest &&
          operation is! AddTrack &&
          operation is! RemoveTrack &&
          operation is! SetTrackState &&
          operation is! SetVisualTrackMuteSolo &&
          operation is! AppendAudioAsset)) {
    return _persistentAudioEdit(before, operation, nextVersion, newId);
  }
  if (operation is SetAudioBusRoutes) {
    return _setAudioBusRoutes(before, operation, nextVersion);
  }
  if (operation is SetMasterAudio) {
    AudioBus(
      id: 'validated-master',
      inputs: [],
      gainDb: operation.gainDb,
      pan: operation.pan,
      muted: operation.muted,
      solo: operation.solo,
    );
    final d = before.toJson(),
        buses = d['audioBuses'] as List,
        masterId = d['sequences'][0]['masterBusId'],
        index = buses.indexWhere((b) => b['id'] == masterId);
    if (index < 0) {
      throw const StudioException('AUDIO_MASTER_INVALID');
    }
    final b = Map<String, dynamic>.from(buses[index] as Map);
    if (b['gainDb'] == operation.gainDb &&
        b['pan'] == operation.pan &&
        b['muted'] == operation.muted &&
        b['solo'] == operation.solo) {
      return before;
    }
    b['gainDb'] = operation.gainDb;
    b['pan'] = operation.pan;
    b['muted'] = operation.muted;
    b['solo'] = operation.solo;
    buses[index] = b;
    d['audioBuses'] = buses;
    // AudioBus is unversioned, but its rendered sequence definition is not.
    for (final sequence in d['sequences']) {
      sequence['version'] = nextVersion(sequence['id'] as String);
    }
    final result = ProjectDocument.fromJson(d);
    requireLocalEditingWritable(result);
    return result;
  }
  if (operation is RenameProject) {
    return before.withTitle(operation.title, before.revision);
  }
  if (operation is SetCaptions) {
    return _setCaptions(before, operation, nextVersion, newId);
  }
  if (operation is SetMarkers) {
    return _setMarkers(before, operation, nextVersion);
  }
  if ((before.toJson()['captions'] as List).isNotEmpty &&
      operation is! AppendVideoAsset &&
      operation is! SplitClip &&
      operation is! TrimClip &&
      operation is! DeleteClip &&
      operation is! MoveClip &&
      operation is! SlipClip &&
      operation is! RollCut &&
      operation is! SlideClip) {
    throw const StudioException('CAPTION_SYNC_EDIT_NOT_IMPLEMENTED');
  }
  final zeroDelta = switch (operation) {
    MoveClip(:final delta) => delta == Q.of(0),
    TrimClip(:final delta) => delta == Q.of(0),
    SlipClip(:final sourceDelta) => sourceDelta == Q.of(0),
    RollCut(:final delta) => delta == Q.of(0),
    SlideClip(:final delta) => delta == Q.of(0),
    _ => false,
  };
  final d = before.toJson();
  final sourceAbs = snapshotSourceCaptionAbsolutes(d);
  final markerLocals = snapshotClipLocalMarkerLocals(d);
  ({Q start, Q end})? leaveGapBounds;
  ({Q at, Q length, bool opening})? rippleTrimBounds;
  ({Q at, Q length})? rippleDeleteBounds;
  if (operation is DeleteClip && operation.ripple) {
    for (final track in d['sequences'][0]['tracks'] as List) {
      for (final item in track['items']) {
        if (item['id'] == operation.clipId && item['source'] != null) {
          final start = Q.fromJson(item['timelineRange']['start']);
          final span = Q.fromJson(item['timelineRange']['duration']);
          if (span > Q.of(0)) {
            rippleDeleteBounds = (at: start, length: span);
          }
        }
      }
    }
  }
  if (operation is TrimClip && operation.ripple) {
    for (final track in d['sequences'][0]['tracks'] as List) {
      for (final item in track['items']) {
        if (item['id'] == operation.clipId && item['source'] != null) {
          final start = Q.fromJson(item['timelineRange']['start']);
          final oldEnd = start + Q.fromJson(item['timelineRange']['duration']);
          final durationDelta = operation.edge == 'out'
              ? operation.delta
              : Q.of(0) - operation.delta;
          final closeStart = durationDelta < Q.of(0)
              ? oldEnd + durationDelta
              : oldEnd;
          final span = durationDelta < Q.of(0)
              ? Q.of(0) - durationDelta
              : durationDelta;
          if (span > Q.of(0)) {
            rippleTrimBounds = (
              at: closeStart,
              length: span,
              opening: durationDelta > Q.of(0),
            );
          }
        }
      }
    }
  }
  final leaveGapClipId = switch (operation) {
    TrimClip(:final clipId, ripple: false) => clipId,
    DeleteClip(:final clipId, ripple: false) => clipId,
    _ => null,
  };
  if (leaveGapClipId != null) {
    for (final track in d['sequences'][0]['tracks'] as List) {
      for (final item in track['items']) {
        if (item['id'] == leaveGapClipId && item['source'] != null) {
          final start = Q.fromJson(item['timelineRange']['start']);
          leaveGapBounds = (
            start: start,
            end: start + Q.fromJson(item['timelineRange']['duration']),
          );
        }
      }
    }
  }
  final s = d['sequences'][0];
  final tracks = s['tracks'] as List;
  if (tracks.isEmpty && operation is! AppendVideoAsset) {
    throw const StudioException('CLIP_NOT_FOUND');
  }
  if (tracks.isNotEmpty && tracks[0]['locked'] == true) {
    throw const StudioException('FIELD_LOCKED');
  }
  final changed = <String>{};
  var retainedEnd = Q.fromJson(s['duration']);
  if ((d['captions'] as List).isNotEmpty) {
    retainedEnd = Q.of(0);
    for (final track in tracks.where((t) => t['kind'] == 'video')) {
      for (final item in track['items']) {
        final r = item['timelineRange'];
        final end = Q.fromJson(r['start']) + Q.fromJson(r['duration']);
        if (end > retainedEnd) retainedEnd = end;
      }
    }
  }
  Map<String, dynamic> clip(String id, List<String> paths) {
    final found = (s['tracks'][0]['items'] as List).where(
      (c) => c['id'] == id && c['source'] != null,
    );
    if (found.length != 1) throw const StudioException('CLIP_NOT_FOUND');
    final c = found.single as Map<String, dynamic>;
    for (final lock in c['lockedFields'] as List) {
      if (paths.any(
        (p) =>
            p == lock ||
            p.startsWith('$lock.') ||
            (lock as String).startsWith('$p.'),
      )) {
        throw const StudioException('FIELD_LOCKED');
      }
    }
    changed.add(id);
    return c;
  }

  Q get(Map c, String range, String field) => Q.fromJson(c[range][field]);
  void set(Map c, String range, String field, Q value) {
    c[range][field] = value.toJson();
  }

  void shiftAfter(Q boundary, Q delta, Set<String> excluded) {
    for (final c in s['tracks'][0]['items']) {
      if (excluded.contains(c['id']) ||
          get(c, 'timelineRange', 'start') < boundary) {
        continue;
      }
      if (c['source'] != null) {
        clip(c['id'] as String, ['timelineRange']);
      }
      set(
        c,
        'timelineRange',
        'start',
        get(c, 'timelineRange', 'start') + delta,
      );
    }
  }

  if (zeroDelta) {
    switch (operation) {
      case MoveClips():
      case GroupClips():
      case UngroupClips():
      case LiftClips():
      case PasteClips():
      case RippleDeleteClips():
      case RippleTrimClip():
      case DiscardPreviewProxies():
      case AttachPreviewProxies():
        throw StateError("handled above");
      case MoveClip():
        clip(operation.clipId, ['timelineRange']);
      case TrimClip():
        if (operation.edge != 'in' && operation.edge != 'out') {
          throw const StudioException('INVALID_EDGE');
        }
        clip(operation.clipId, ['timelineRange', 'sourceRange']);
      case SlipClip():
        clip(operation.clipId, ['sourceRange']);
      case RollCut():
        final a = clip(operation.leftId, ['timelineRange', 'sourceRange']),
            b = clip(operation.rightId, ['timelineRange', 'sourceRange']);
        if (get(a, 'timelineRange', 'start') +
                get(a, 'timelineRange', 'duration') !=
            get(b, 'timelineRange', 'start')) {
          throw const StudioException('NOT_ADJACENT');
        }
      case SlideClip():
        final a = clip(operation.leftId, ['timelineRange', 'sourceRange']),
            b = clip(operation.clipId, ['timelineRange']),
            c = clip(operation.rightId, ['timelineRange', 'sourceRange']);
        if (get(a, 'timelineRange', 'start') +
                    get(a, 'timelineRange', 'duration') !=
                get(b, 'timelineRange', 'start') ||
            get(b, 'timelineRange', 'start') +
                    get(b, 'timelineRange', 'duration') !=
                get(c, 'timelineRange', 'start')) {
          throw const StudioException('NOT_ADJACENT');
        }
      default:
        throw StateError('Non-delta operation');
    }
    return before;
  }
  switch (operation) {
    case MoveClips():
    case GroupClips():
    case UngroupClips():
    case LiftClips():
    case PasteClips():
    case RippleDeleteClips():
    case RippleTrimClip():
    case DiscardPreviewProxies():
    case AttachPreviewProxies():
      throw StateError("handled above");
    case ExtractAudioClip():
    case LinkAudioVideo():
    case UnlinkAudioVideo():
    case SetAudioTrackState():
      throw StateError('persistent audio dispatch');
    case SetDissolve():
    case RemoveDissolve():
    case SetLumaWipe():
    case RemoveLumaWipe():
    case SetPushTransition():
    case RemovePushTransition():
    case SetSlideTransition():
    case RemoveSlideTransition():
    case SetWipeTransition():
    case RemoveWipeTransition():
    case SetDipToColorTransition():
    case RemoveDipToColorTransition():
    case SetIrisWipeTransition():
    case RemoveIrisWipeTransition():
    case SetClockWipeTransition():
    case RemoveClockWipeTransition():
    case SetZoomTransition():
    case RemoveZoomTransition():
    case SetSpeedCurve():
    case RemoveSpeedCurve():
    case SetFileLut():
    case RemoveFileLut():
    case SetClipCrop():
    case SetClipColorBasic():
    case SetClipTransform():
    case SetClipOpacity():
    case SetOpacityKeyframe():
    case RemoveOpacityKeyframe():
    case SetClipGain():
    case SetGainKeyframe():
    case RemoveGainKeyframe():
    case SetTransformKeyframe():
    case RemoveTransformKeyframe():
    case SetRasterEffectKeyframe():
    case RemoveRasterEffectKeyframe():
    case SetSequenceBackgroundRgba():
      throw StateError('Handled sequence background edit');
    case SetMasterAudio():
    case SetAudioBusRoutes():
      throw StateError('Handled master audio edit');
    case SetCaptions():
      throw StateError('Handled caption edit');
    case ExplicitSourceCaptionCrop():
      throw StateError('Handled explicit source caption crop');
    case SetCaptionMotion():
      throw StateError('Handled caption motion edit');
    case SetClipMask():
    case RemoveClipMask():
    case SetClipMaskTransform():
    case SetClipMaskTransformKeyframe():
    case RemoveClipMaskTransformKeyframe():
      throw StateError('Handled clip mask edit');
    case SetCaptionStyle():
    case RemoveCaptionStyle():
      throw StateError('Handled caption style edit');
    case SetEffectEnabled():
      throw StateError('Handled effect enabled edit');
    case SetMarkers():
      throw StateError('Handled marker edit');
    case SetTrackState():
      throw StateError('Handled track state edit');
    case SetVisualTrackMuteSolo():
      throw StateError('Handled visual track mute/solo edit');
    case AddTrack():
    case RemoveTrack():
      throw StateError('Handled add/remove track edit');
    case AppendAudioAsset():
      throw StateError('Handled append audio asset');
    case RenameProject():
      throw StateError('Handled before sequence edit');
    case CompoundEditOperation():
    case MakeCompound():
      throw StateError('Handled compound edit');
    case UpgradeNest():
      throw StateError('Handled nest upgrade');
    case CommitNestedWriteback():
      throw StateError('Handled nested writeback');
    case AppendVideoAsset():
      final p = operation.toJson();
      final a = p['asset'] as Map<String, dynamic>;
      if ((d['assets'] as List).any((v) => v['id'] == a['id'])) {
        throw const StudioException('DUPLICATE_ID');
      }
      final videos = (a['streams'] as List).where((v) => v['type'] == 'video');
      if (videos.isEmpty) throw const StudioException('VIDEO_STREAM_REQUIRED');
      final stream = videos.first;
      if (tracks.isEmpty || tracks[0]['kind'] != 'video') {
        for (final t in tracks) {
          t['order'] = (t['order'] as int) + 1;
        }
        tracks.insert(0, {
          'id': newId(),
          'sequenceId': s['id'],
          'name': 'Video 1',
          'kind': 'video',
          'order': 0,
          'locked': false,
          'muted': false,
          'solo': false,
          'syncLock': true,
          'targeted': true,
          'busId': null,
          'items': [],
        });
      }
      if (operation.matchEmptySequence &&
          (tracks[0]['items'] as List).isEmpty) {
        s['canvas']['width'] = stream['width'];
        s['canvas']['height'] = stream['height'];
        if (stream['nominalFrameRate'] != null) {
          s['frameRate'] = stream['nominalFrameRate'];
        }
      }
      final fps = FrameRate(
        s['frameRate']['n'] as int,
        s['frameRate']['d'] as int,
      );
      final duration = fps.quantize(
        Q.fromJson(stream['duration']),
        Rounding.floor,
      );
      if (duration <= Q.of(0)) throw const StudioException('CLIP_TOO_SHORT');
      (d['assets'] as List).add(a);
      (d['rightsRecords'] as List).add(p['rights']);
      if (!(d['blobs'] as List).any(
        (v) => v['hash'] == (p['blob'] as Map)['hash'],
      )) {
        (d['blobs'] as List).add(p['blob']);
      }
      tracks[0]['items'].add({
        'id': operation.clipId,
        'version': '1',
        'trackId': tracks[0]['id'],
        'name': a['name'],
        'source': {
          'kind': 'asset',
          'id': a['id'],
          'version': a['version'],
          'streamId': stream['id'],
        },
        'timelineRange': {
          'start': retainedEnd.toJson(),
          'duration': duration.toJson(),
        },
        'sourceRange': {
          'start': Q.of(0).toJson(),
          'duration': duration.toJson(),
        },
        'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
        'enabled': true,
        'lockedFields': [],
        'linkGroupId': null,
        'selectionGroupId': null,
        'effectIds': [],
        'shotId': null,
        'candidateId': null,
        'provenanceId': null,
      });
    case SplitClip():
      final c = clip(operation.clipId, ['timelineRange', 'sourceRange']);
      final start = get(c, 'timelineRange', 'start'),
          duration = get(c, 'timelineRange', 'duration');
      final left = operation.at - start;
      if (left <= Q.of(0) || left >= duration) {
        throw const StudioException('SPLIT_BOUNDARY');
      }
      final right = jsonDecode(jsonEncode(c)) as Map<String, dynamic>;
      final rate = Q.fromJson(c['timeMap']['rate']);
      right['id'] = operation.rightId;
      right['version'] = '1';
      set(right, 'timelineRange', 'start', operation.at);
      set(right, 'timelineRange', 'duration', duration - left);
      set(
        right,
        'sourceRange',
        'start',
        get(c, 'sourceRange', 'start') + rate * left,
      );
      set(right, 'sourceRange', 'duration', rate * (duration - left));
      set(c, 'timelineRange', 'duration', left);
      set(c, 'sourceRange', 'duration', rate * left);
      tracks[0]['items'].add(right);
    case MoveClip():
      final c = clip(operation.clipId, ['timelineRange']);
      set(
        c,
        'timelineRange',
        'start',
        get(c, 'timelineRange', 'start') + operation.delta,
      );
    case DeleteClip():
      final c = clip(operation.clipId, ['timelineRange', 'sourceRange']);
      final end =
          get(c, 'timelineRange', 'start') +
          get(c, 'timelineRange', 'duration');
      (tracks[0]['items'] as List).remove(c);
      if (operation.ripple) {
        retainedEnd = retainedEnd - get(c, 'timelineRange', 'duration');
        shiftAfter(end, Q.of(0) - get(c, 'timelineRange', 'duration'), {});
      }
    case TrimClip():
      if (operation.edge != 'in' && operation.edge != 'out') {
        throw const StudioException('INVALID_EDGE');
      }
      final c = clip(operation.clipId, ['timelineRange', 'sourceRange']);
      final start = get(c, 'timelineRange', 'start'),
          duration = get(c, 'timelineRange', 'duration');
      final delta = operation.delta, rate = Q.fromJson(c['timeMap']['rate']);
      if (operation.edge == 'in') {
        if (!operation.ripple) set(c, 'timelineRange', 'start', start + delta);
        set(c, 'timelineRange', 'duration', duration - delta);
        set(
          c,
          'sourceRange',
          'start',
          get(c, 'sourceRange', 'start') + rate * delta,
        );
        set(
          c,
          'sourceRange',
          'duration',
          get(c, 'sourceRange', 'duration') - rate * delta,
        );
        if (operation.ripple) {
          retainedEnd = retainedEnd - delta;
          shiftAfter(start + duration, Q.of(0) - delta, {c['id'] as String});
        }
      } else {
        set(c, 'timelineRange', 'duration', duration + delta);
        set(
          c,
          'sourceRange',
          'duration',
          get(c, 'sourceRange', 'duration') + rate * delta,
        );
        if (operation.ripple) {
          retainedEnd = retainedEnd + delta;
          shiftAfter(start + duration, delta, {c['id'] as String});
        }
      }
    case SlipClip():
      final c = clip(operation.clipId, ['sourceRange']);
      set(
        c,
        'sourceRange',
        'start',
        get(c, 'sourceRange', 'start') + operation.sourceDelta,
      );
    case RollCut():
      final a = clip(operation.leftId, ['timelineRange', 'sourceRange']),
          b = clip(operation.rightId, ['timelineRange', 'sourceRange']);
      final cut =
          get(a, 'timelineRange', 'start') +
          get(a, 'timelineRange', 'duration');
      if (cut != get(b, 'timelineRange', 'start')) {
        throw const StudioException('NOT_ADJACENT');
      }
      final delta = operation.delta,
          ra = Q.fromJson(a['timeMap']['rate']),
          rb = Q.fromJson(b['timeMap']['rate']);
      set(
        a,
        'timelineRange',
        'duration',
        get(a, 'timelineRange', 'duration') + delta,
      );
      set(
        a,
        'sourceRange',
        'duration',
        get(a, 'sourceRange', 'duration') + ra * delta,
      );
      set(
        b,
        'timelineRange',
        'start',
        get(b, 'timelineRange', 'start') + delta,
      );
      set(
        b,
        'timelineRange',
        'duration',
        get(b, 'timelineRange', 'duration') - delta,
      );
      set(
        b,
        'sourceRange',
        'start',
        get(b, 'sourceRange', 'start') + rb * delta,
      );
      set(
        b,
        'sourceRange',
        'duration',
        get(b, 'sourceRange', 'duration') - rb * delta,
      );
    case SlideClip():
      final a = clip(operation.leftId, ['timelineRange', 'sourceRange']),
          c = clip(operation.clipId, ['timelineRange']),
          b = clip(operation.rightId, ['timelineRange', 'sourceRange']);
      if (get(a, 'timelineRange', 'start') +
                  get(a, 'timelineRange', 'duration') !=
              get(c, 'timelineRange', 'start') ||
          get(c, 'timelineRange', 'start') +
                  get(c, 'timelineRange', 'duration') !=
              get(b, 'timelineRange', 'start')) {
        throw const StudioException('NOT_ADJACENT');
      }
      final delta = operation.delta,
          ra = Q.fromJson(a['timeMap']['rate']),
          rb = Q.fromJson(b['timeMap']['rate']);
      set(
        a,
        'timelineRange',
        'duration',
        get(a, 'timelineRange', 'duration') + delta,
      );
      set(
        a,
        'sourceRange',
        'duration',
        get(a, 'sourceRange', 'duration') + ra * delta,
      );
      set(
        c,
        'timelineRange',
        'start',
        get(c, 'timelineRange', 'start') + delta,
      );
      set(
        b,
        'timelineRange',
        'start',
        get(b, 'timelineRange', 'start') + delta,
      );
      set(
        b,
        'timelineRange',
        'duration',
        get(b, 'timelineRange', 'duration') - delta,
      );
      set(
        b,
        'sourceRange',
        'start',
        get(b, 'sourceRange', 'start') + rb * delta,
      );
      set(
        b,
        'sourceRange',
        'duration',
        get(b, 'sourceRange', 'duration') - rb * delta,
      );
  }
  final items = tracks[0]['items'] as List;
  // Gaps are transparent domain intervals, not source references. Rebuild internal
  // gaps after applying the entire operation; reject overlap, never clamp silently.
  final clips = items.where((v) => v['source'] != null).toList()
    ..sort(
      (a, b) => get(
        a,
        'timelineRange',
        'start',
      ).compareTo(get(b, 'timelineRange', 'start')),
    );
  final normalized = <dynamic>[];
  var end = Q.of(0);
  for (final c in clips) {
    final start = get(c, 'timelineRange', 'start'),
        duration = get(c, 'timelineRange', 'duration');
    if (start < Q.of(0) || duration <= Q.of(0)) {
      throw const StudioException('INVALID_RANGE');
    }
    if (start < end) throw const StudioException('COLLISION');
    if (start > end) {
      normalized.add({
        'id': newId(),
        'trackId': tracks[0]['id'],
        'timelineRange': {
          'start': end.toJson(),
          'duration': (start - end).toJson(),
        },
      });
    }
    if (changed.contains(c['id'])) {
      c['version'] = nextVersion(c['id'] as String);
    }
    normalized.add(c);
    end = start + duration;
  }
  if (end < retainedEnd) {
    normalized.add({
      'id': newId(),
      'trackId': tracks[0]['id'],
      'timelineRange': {
        'start': end.toJson(),
        'duration': (retainedEnd - end).toJson(),
      },
    });
    end = retainedEnd;
  }
  tracks[0]['items'] = normalized;
  for (final c in d['captions'] as List) {
    final r = c['timelineRange'];
    final captionEnd = Q.fromJson(r['start']) + Q.fromJson(r['duration']);
    if (captionEnd > end) end = captionEnd;
  }
  s['duration'] = end.toJson();
  s['version'] = nextVersion(s['id'] as String);
  _normalizeOpacityOwners(d, nextVersion, newId, before, operation);
  if (operation is SplitClip) {
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
    applyCaptionsAfterSplit(d, nextVersion: nextVersion);
    applyMarkersAfterSplit(d);
  } else if (operation is TrimClip && !operation.ripple) {
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
    if (leaveGapBounds != null) {
      Q start = Q.of(0);
      Q end = Q.of(0);
      var found = false;
      for (final track in d['sequences'][0]['tracks'] as List) {
        for (final item in track['items']) {
          if (item['id'] == operation.clipId && item['source'] != null) {
            start = Q.fromJson(item['timelineRange']['start']);
            end = start + Q.fromJson(item['timelineRange']['duration']);
            found = true;
          }
        }
      }
      if (found) {
        applyCaptionsAfterLeaveGapTrim(
          d,
          hostId: operation.clipId,
          oldStart: leaveGapBounds.start,
          oldEnd: leaveGapBounds.end,
          newStart: start,
          newEnd: end,
          newId: newId,
          nextVersion: nextVersion,
        );
        applyMarkersAfterLeaveGapTrim(
          d,
          hostId: operation.clipId,
          newStart: start,
          newEnd: end,
        );
      }
    }
  } else if (operation is DeleteClip &&
      !operation.ripple &&
      leaveGapBounds != null) {
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
    applyCaptionsAfterLeaveGapDelete(
      d,
      hostId: operation.clipId,
      nextVersion: nextVersion,
    );
    applyMarkersAfterLeaveGapDelete(d, hostId: operation.clipId);
  } else if (operation is TrimClip &&
      operation.ripple &&
      rippleTrimBounds != null) {
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
    applyCaptionIntervalEdit(
      d,
      at: rippleTrimBounds.at,
      length: rippleTrimBounds.length,
      opening: rippleTrimBounds.opening,
      newId: newId,
      nextVersion: nextVersion,
    );
    applyClipLocalMarkerLocals(d, markerLocals, refuseUncovered: false);
    applyMarkerIntervalEdit(
      d,
      at: rippleTrimBounds.at,
      length: rippleTrimBounds.length,
      opening: rippleTrimBounds.opening,
      newId: newId,
    );
  } else if (operation is DeleteClip &&
      operation.ripple &&
      rippleDeleteBounds != null) {
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
    applyCaptionIntervalEdit(
      d,
      at: rippleDeleteBounds.at,
      length: rippleDeleteBounds.length,
      opening: false,
      newId: newId,
      nextVersion: nextVersion,
    );
    applyClipLocalMarkerLocals(d, markerLocals, refuseUncovered: false);
    applyMarkerIntervalEdit(
      d,
      at: rippleDeleteBounds.at,
      length: rippleDeleteBounds.length,
      opening: false,
      newId: newId,
    );
  } else if (operation is MoveClip) {
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
    followClipLocalCaptions(d, nextVersion: nextVersion);
    applyClipLocalMarkerLocals(d, markerLocals);
  } else if (operation is SlipClip) {
    // clipLocal cues stay put because timelineRange is unchanged.
    // Source-anchored cues reproject from the still-covering source window.
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
  } else if (operation is RollCut) {
    // Left start is unchanged, so clipLocal cues on the left stay put.
    // clipLocal cues on the right follow the moved right start.
    // Source-anchored cues reproject from the still-covering source window.
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
    followClipLocalCaptions(d, nextVersion: nextVersion);
    applyClipLocalMarkerLocals(d, markerLocals);
  } else if (operation is SlideClip) {
    // Left start is unchanged, so clipLocal cues on the left stay put.
    // clipLocal cues on the middle and right follow the moved starts.
    // Source-anchored cues reproject from the still-covering source window.
    applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: nextVersion);
    followClipLocalCaptions(d, nextVersion: nextVersion);
    applyClipLocalMarkerLocals(d, markerLocals);
  }
  var covered = Q.of(0);
  for (final track in d['sequences'][0]['tracks'] as List) {
    for (final item in track['items']) {
      final itemEnd =
          Q.fromJson(item['timelineRange']['start']) +
          Q.fromJson(item['timelineRange']['duration']);
      if (itemEnd > covered) covered = itemEnd;
    }
  }
  for (final c in d['captions'] as List) {
    final r = c['timelineRange'];
    final cueEnd = Q.fromJson(r['start']) + Q.fromJson(r['duration']);
    if (cueEnd > covered) covered = cueEnd;
  }
  d['sequences'][0]['duration'] = covered.toJson();
  final after = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(after);
  return after;
}

ProjectDocument _setCaptions(
  ProjectDocument before,
  SetCaptions operation,
  VersionAllocator nextVersion,
  IdAllocator newId,
) {
  final d = before.toJson();
  // Work ONLY on the detached document that will be validated below.
  final s = d['sequences'][0],
      tracks = s['tracks'] as List,
      old = d['captions'] as List;
  final captions =
      operation.cues; // constructor already enforces deterministic nonoverlap.
  final existingTracks = tracks.where((t) => t['kind'] == 'caption');
  if (existingTracks.any((t) => t['locked'] == true)) {
    throw const StudioException('FIELD_LOCKED');
  }
  if (old.isEmpty && captions.isEmpty) return before;
  final track = existingTracks.isEmpty ? null : existingTracks.single;
  final trackId = track == null ? newId() : track['id'] as String;
  final byId = {for (final c in old) c['id']: c};
  var result = <Map<String, Object?>>[];
  if (operation.automatic) {
    final incoming = {for (final c in captions) c.id: c};
    for (final c in old) {
      final fields = Set<String>.from(c['manualFields'] as List),
          next = incoming[c['id']];
      if (next == null && fields.isNotEmpty) {
        throw const StudioException('MANUAL_FIELD_LOCKED');
      }
      if (next != null &&
          ((fields.contains('text') && next.text != c['text']) ||
              (fields.contains('timing') &&
                  contentHash(next.toProjectJson(trackId)['timelineRange']) !=
                      contentHash(c['timelineRange'])))) {
        throw const StudioException('MANUAL_FIELD_LOCKED');
      }
    }
  }
  for (final c in captions) {
    final prev = byId[c.id];
    final cue = prev == null ? defaultClipLocalIfCovered(d, c) : c;
    var next = cue.toProjectJson(trackId);
    if (operation.automatic && prev != null) {
      next = {
        ...next,
        'manualFields': ({
          ...c.manualFields,
          ...Set<String>.from(prev['manualFields'] as List),
        }.toList()..sort()),
      };
    }
    final left = prev == null ? null : Map<String, dynamic>.from(prev);
    left?.remove('version');
    final right = Map<String, Object?>.from(next)..remove('version');
    next['version'] = left != null && contentHash(left) == contentHash(right)
        ? prev['version']
        : nextVersion(c.id);
    result.add(next);
  }
  d['captions'] = result;
  syncClipLocalCaptionRanges(d);
  result = List<Map<String, Object?>>.from(d['captions'] as List);
  if (contentHash(old) == contentHash(result)) return before;
  if (track == null) {
    tracks.add({
      'id': trackId,
      'sequenceId': s['id'],
      'name': 'Captions',
      'kind': 'caption',
      'order': tracks.length,
      'locked': false,
      'muted': false,
      'solo': false,
      'syncLock': true,
      'targeted': true,
      'busId': null,
      'items': <Object>[],
    });
  }
  d['captions'] = result;
  var end = Q.of(0);
  for (final t in tracks) {
    for (final item in t['items']) {
      final r = item['timelineRange'];
      final e = Q.fromJson(r['start']) + Q.fromJson(r['duration']);
      if (e > end) end = e;
    }
  }
  for (final c in captions) {
    if (c.range.end > end) end = c.range.end;
  }
  for (final c in d['captions'] as List) {
    final r = c['timelineRange'];
    final captionEnd = Q.fromJson(r['start']) + Q.fromJson(r['duration']);
    if (captionEnd > end) end = captionEnd;
  }
  s['duration'] = end.toJson();
  s['version'] = nextVersion(s['id'] as String);
  final after = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(after);
  return after;
}

ProjectDocument _setMarkers(
  ProjectDocument before,
  SetMarkers operation,
  VersionAllocator nextVersion,
) {
  final d = before.toJson();
  final s = d['sequences'][0];
  final old = d['markers'] as List;
  if (old.isEmpty && operation.markers.isEmpty) {
    return before;
  }
  final sequenceId = s['id'] as String;
  final result = <Map<String, Object?>>[];
  for (final m in operation.markers) {
    if (m.sequenceId != sequenceId) {
      throw const StudioException('PARENT_MISMATCH');
    }
    result.add(m.toJson());
  }
  d['markers'] = result;
  syncSequenceMarkerIds(d);
  if (contentHash(old) == contentHash(result) &&
      contentHash(before.toJson()['sequences'][0]['markerIds']) ==
          contentHash(s['markerIds'])) {
    return before;
  }
  s['version'] = nextVersion(s['id'] as String);
  final after = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(after);
  return after;
}
