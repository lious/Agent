part of 'edit_algebra.dart';

/// Extension key storing reversible per-caption style metadata without
/// relaxing `local_admission.dart`'s `styleEffectId` / burn-in refusal.
const String kCaptionStyleExtensionKey = 'studio.caption_style.v1';

/// U3 M-4: Set or update per-caption style parameters stored in
/// `extensions['studio.caption_style.v1']` (mirrors `SetCaptionMotion` so
/// local admission's `styleEffectId` / MP4 burn-in redlines stay intact).
/// Validates caption existence (`REF_NOT_FOUND`), caption track lock
/// (`FIELD_LOCKED`), and `fontRef` existence (`REF_NOT_FOUND`).
final class SetCaptionStyle extends EditOperation {
  SetCaptionStyle({
    required this.captionId,
    required Map<String, Object?> parameters,
    this.enabled = true,
  }) : _encoded = jsonEncode(parameters);

  final String captionId;
  final String _encoded;
  final bool enabled;

  Map<String, Object?> get parameters =>
      Map<String, Object?>.from(jsonDecode(_encoded) as Map);

  @override
  Map<String, Object?> toJson() => {
    'kind': 'setCaptionStyle',
    'captionId': captionId,
    'parameters': parameters,
    'enabled': enabled,
  };
}

/// U3 M-4: Remove per-caption style entry from
/// `extensions['studio.caption_style.v1']` (no-op if absent).
final class RemoveCaptionStyle extends EditOperation {
  const RemoveCaptionStyle({required this.captionId});

  final String captionId;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeCaptionStyle',
    'captionId': captionId,
  };
}

/// Read the style entry for [captionId] from `extensions['studio.caption_style.v1']`,
/// or null if absent.
Map<String, dynamic>? readProjectCaptionStyle(
  Map<String, dynamic> projectJson,
  String captionId,
) {
  final ext = projectJson['extensions'];
  if (ext is! Map) return null;
  final raw = ext[kCaptionStyleExtensionKey];
  if (raw is! Map) return null;
  final byId = raw['byCaptionId'];
  if (byId is! Map) return null;
  final entry = byId[captionId];
  if (entry is! Map) return null;
  return Map<String, dynamic>.from(entry);
}

Map _requireEditableCaptionForStyle(
  Map<String, dynamic> d,
  String captionId,
) {
  Map? target;
  for (final c in d['captions'] as List) {
    if (c is Map && c['id'] == captionId) {
      target = c;
      break;
    }
  }
  if (target == null) {
    throw const StudioException('REF_NOT_FOUND', '/captions');
  }
  final trackId = target['trackId'] as String?;
  final locked = (d['sequences'][0]['tracks'] as List).any(
    (t) => t['id'] == trackId && t['kind'] == 'caption' && t['locked'] == true,
  );
  if (locked) {
    throw const StudioException('FIELD_LOCKED');
  }
  return target;
}

ProjectDocument _setCaptionStyle(
  ProjectDocument before,
  SetCaptionStyle op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson();
  _requireEditableCaptionForStyle(d, op.captionId);
  final params = op.parameters;
  final fontRef = params['fontRef'];
  if (fontRef != null) {
    final hasFont = (d['fontRefs'] as List).any(
      (f) => f is Map && f['id'] == fontRef,
    );
    if (!hasFont) {
      throw const StudioException('REF_NOT_FOUND', '/effects/parameters/fontRef');
    }
  }

  final ext = Map<String, dynamic>.from(d['extensions'] as Map);
  final existingStore = ext[kCaptionStyleExtensionKey];
  final byId = existingStore is Map && existingStore['byCaptionId'] is Map
      ? Map<String, dynamic>.from(existingStore['byCaptionId'] as Map)
      : <String, dynamic>{};

  final nextEntry = <String, dynamic>{
    'enabled': op.enabled,
    'parameters': params,
  };
  final prevEntry = byId[op.captionId];
  if (prevEntry is Map && contentHash(prevEntry) == contentHash(nextEntry)) {
    return before;
  }

  byId[op.captionId] = nextEntry;
  ext[kCaptionStyleExtensionKey] = <String, dynamic>{
    'schema': kCaptionStyleExtensionKey,
    'byCaptionId': byId,
  };
  d['extensions'] = ext;
  for (final seq in d['sequences'] as List) {
    (seq as Map)['version'] = version(seq['id'] as String);
  }
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _removeCaptionStyle(
  ProjectDocument before,
  RemoveCaptionStyle op,
  VersionAllocator version,
) {
  final d = before.toJson();
  _requireEditableCaptionForStyle(d, op.captionId);
  final ext = Map<String, dynamic>.from(d['extensions'] as Map);
  final existingStore = ext[kCaptionStyleExtensionKey];
  if (existingStore is! Map || existingStore['byCaptionId'] is! Map) {
    return before;
  }
  final byId = Map<String, dynamic>.from(existingStore['byCaptionId'] as Map);
  if (!byId.containsKey(op.captionId)) return before;
  byId.remove(op.captionId);
  if (byId.isEmpty) {
    ext.remove(kCaptionStyleExtensionKey);
  } else {
    ext[kCaptionStyleExtensionKey] = <String, dynamic>{
      'schema': kCaptionStyleExtensionKey,
      'byCaptionId': byId,
    };
  }
  d['extensions'] = ext;
  for (final seq in d['sequences'] as List) {
    (seq as Map)['version'] = version(seq['id'] as String);
  }
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}
