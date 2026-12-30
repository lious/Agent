/// Group B (2026-12-29): read-only collector of registered-field keyframe rows
/// for the professional timeline. Web-safe; reads only
/// [DesktopWorkbenchSession.professionalPanelPreview] (never the deep-copying
/// professionalData) and never mutates user data.
library;

import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

import 'professional_workbench_controller.dart';
import 'workbench_motion_language.dart';
import 'workbench_session.dart';

enum RegisteredKeyframeSource { document, motionCurve }

final class RegisteredKeyframePoint {
  const RegisteredKeyframePoint({
    required this.clipId,
    required this.timelineUs,
    required this.localTimeSec,
    required this.valueSummary,
    required this.interpolation,
    required this.effectEnabled,
  });

  final String clipId;
  final int timelineUs;
  final double localTimeSec;
  final String valueSummary;
  final String interpolation;
  final bool effectEnabled;
}

final class RegisteredKeyframeRow {
  const RegisteredKeyframeRow({
    required this.trackId,
    required this.fieldId,
    required this.source,
    required this.motionPropertyId,
    required this.label,
    required this.channel,
    required this.effectEnabled,
    required this.points,
  });

  final String trackId;
  final String fieldId;
  final RegisteredKeyframeSource source;

  /// Non-null only for curve rows.
  final String? motionPropertyId;
  final String label;
  final AdmittedKeyframeChannel channel;

  /// False only when every point of the row belongs to a disabled effect.
  final bool effectEnabled;
  final List<RegisteredKeyframePoint> points;

  /// First clip (in point order) that carries a keyframe of this row.
  String? get firstClipId => points.isEmpty ? null : points.first.clipId;
}

final class TrackKeyframeRowsResult {
  const TrackKeyframeRowsResult({
    required this.rows,
    required this.skippedUnregisteredCount,
    required this.skippedInvalidCount,
  });

  final List<RegisteredKeyframeRow> rows;
  final int skippedUnregisteredCount;
  final int skippedInvalidCount;

  static const empty = TrackKeyframeRowsResult(
    rows: <RegisteredKeyframeRow>[],
    skippedUnregisteredCount: 0,
    skippedInvalidCount: 0,
  );
}

const _docFieldOrder = <String>[
  'doc:opacity.value',
  'doc:transform2d.translateX',
  'doc:transform2d.translateY',
  'doc:transform2d.scaleX',
  'doc:transform2d.scaleY',
  'doc:transform2d.rotationDeg',
  'doc:transform2d.anchorX',
  'doc:transform2d.anchorY',
  'doc:crop.left',
  'doc:crop.top',
  'doc:crop.right',
  'doc:crop.bottom',
  'doc:colorBasic.exposureStops',
  'doc:colorBasic.contrast',
  'doc:colorBasic.saturation',
  'doc:mask.transform',
  'doc:gain.gainDb',
];

const _registeredDocTypes = <String>{
  'opacity',
  'transform2d',
  'crop',
  'colorBasic',
  'mask',
  'gain',
};

const _fieldNames = <String, String>{
  'opacity.value': '不透明度 (opacity.value)',
  'transform2d.translateX': '位移 X (transform2d.translateX)',
  'transform2d.translateY': '位移 Y (transform2d.translateY)',
  'transform2d.scaleX': '缩放 X (transform2d.scaleX)',
  'transform2d.scaleY': '缩放 Y (transform2d.scaleY)',
  'transform2d.rotationDeg': '旋转 (transform2d.rotationDeg)',
  'transform2d.anchorX': '锚点 X (transform2d.anchorX)',
  'transform2d.anchorY': '锚点 Y (transform2d.anchorY)',
  'crop.left': '裁剪左 (crop.left)',
  'crop.top': '裁剪上 (crop.top)',
  'crop.right': '裁剪右 (crop.right)',
  'crop.bottom': '裁剪下 (crop.bottom)',
  'colorBasic.exposureStops': '曝光 (colorBasic.exposureStops)',
  'colorBasic.contrast': '对比度 (colorBasic.contrast)',
  'colorBasic.saturation': '饱和度 (colorBasic.saturation)',
  'mask.transform': '蒙版变换 (mask.transform)',
  'gain.gainDb': '增益 (gain.gainDb)',
};

const _curveNames = <String, String>{
  'opacity': '不透明度 (opacity)',
  'crop.left': '裁剪左 (crop.left)',
  'crop.right': '裁剪右 (crop.right)',
  'crop.top': '裁剪上 (crop.top)',
  'crop.bottom': '裁剪下 (crop.bottom)',
  'position.x': '位置 X (position.x)',
  'position.y': '位置 Y (position.y)',
  'anchor.x': '锚点 X (anchor.x)',
  'anchor.y': '锚点 Y (anchor.y)',
  'scale.x': '缩放 X (scale.x)',
  'scale.y': '缩放 Y (scale.y)',
  'rotation': '旋转 (rotation)',
  'audio.gainDb': '音频增益 (audio.gainDb)',
};

/// Stable Chinese + English label with an explicit 文档 / 曲线 source tag so
/// `doc:opacity.value` and `curve:opacity` stay distinguishable.
String registeredKeyframeRowLabel(RegisteredKeyframeRow row) {
  final base = row.source == RegisteredKeyframeSource.document
      ? '文档 · ${_fieldNames[row.fieldId.substring(4)] ?? row.fieldId}'
      : '曲线 · ${_curveNames[row.motionPropertyId] ?? row.fieldId}';
  final disabled = row.effectEnabled ? '' : ' · 已停用';
  return '$base · ${row.points.length}$disabled';
}

AdmittedKeyframeChannel _docChannel(String type) => switch (type) {
  'opacity' || 'colorBasic' => AdmittedKeyframeChannel.opacity,
  'gain' => AdmittedKeyframeChannel.gain,
  _ => AdmittedKeyframeChannel.transform2d,
};

AdmittedKeyframeChannel _curveChannel(String prop) => switch (prop) {
  'opacity' => AdmittedKeyframeChannel.opacity,
  'audio.gainDb' => AdmittedKeyframeChannel.gain,
  _ => AdmittedKeyframeChannel.transform2d,
};

String? _docFieldId(Object? type, Object? param) {
  if (type is! String || !_registeredDocTypes.contains(type)) return null;
  if (param is! String) return null;
  final ok = switch (type) {
    'opacity' => param == 'value',
    'transform2d' => doc.identityTransform2d.containsKey(param),
    'crop' => doc.identityCrop.containsKey(param),
    'colorBasic' => doc.identityColorBasic.containsKey(param),
    'mask' => param == 'transform',
    'gain' => param == 'gainDb',
    _ => false,
  };
  return ok ? 'doc:$type.$param' : null;
}

class _Counter {
  int unregistered = 0;
  int invalid = 0;
}

class _Bucket {
  final points = <RegisteredKeyframePoint>[];
}

/// Only a move preview follows the temporary start. Left/right trim previews,
/// a null drag target and idle all keep the committed clip start.
int registeredKeyframeEffectiveClipStartUs(
  WorkbenchClip clip, {
  String? activeClipId,
  String dragSide = 'move',
  int? dragTarget,
}) {
  if (activeClipId == clip.id && dragSide == 'move' && dragTarget != null) {
    return dragTarget;
  }
  return clip.startUs;
}

double? _qSeconds(Object? raw) {
  if (raw is! Map) return null;
  try {
    final q = doc.Q.fromJson(Map<String, dynamic>.from(raw));
    final v = q.n.toDouble() / q.d.toDouble();
    return v.isFinite ? v : null;
  } catch (_) {
    return null;
  }
}

String _summary(Object? v) {
  if (v is num) {
    final d = v.toDouble();
    if (d == d.roundToDouble()) return d.toStringAsFixed(0);
    return d.toStringAsFixed(3);
  }
  if (v is List) return '[${v.map(_summary).join(', ')}]';
  return '$v';
}

/// Collects the registered-field keyframe rows of [track]. Read-only.
TrackKeyframeRowsResult collectRegisteredKeyframeRows(
  DesktopWorkbenchSession session,
  WorkbenchTrack track, {
  String? activeClipId,
  String dragSide = 'move',
  int? dragTarget,
}) {
  if (!track.visible) return TrackKeyframeRowsResult.empty;
  final counter = _Counter();
  final docBuckets = <String, _Bucket>{};
  final curveBuckets = <String, _Bucket>{};
  final preview = session.professionalPanelPreview;
  final clips = [
    for (final c in session.clips)
      if (c.trackId == track.id) c,
  ];

  try {
    _collectDocument(
      preview,
      clips,
      counter,
      docBuckets,
      activeClipId: activeClipId,
      dragSide: dragSide,
      dragTarget: dragTarget,
    );
  } catch (_) {
    counter.invalid++;
  }
  try {
    _collectCurves(
      preview,
      clips,
      counter,
      curveBuckets,
      activeClipId: activeClipId,
      dragSide: dragSide,
      dragTarget: dragTarget,
    );
  } catch (_) {
    counter.invalid++;
  }

  final rows = <RegisteredKeyframeRow>[];
  void emit(
    String fieldId,
    _Bucket b,
    RegisteredKeyframeSource source,
    String? motionId,
    AdmittedKeyframeChannel channel,
  ) {
    if (b.points.isEmpty) return;
    final pts = List<RegisteredKeyframePoint>.of(b.points)
      ..sort((a, c) {
        final t = a.timelineUs.compareTo(c.timelineUs);
        return t != 0 ? t : a.clipId.compareTo(c.clipId);
      });
    final draft = RegisteredKeyframeRow(
      trackId: track.id,
      fieldId: fieldId,
      source: source,
      motionPropertyId: motionId,
      label: '',
      channel: channel,
      effectEnabled: pts.any((p) => p.effectEnabled),
      points: List.unmodifiable(pts),
    );
    rows.add(
      RegisteredKeyframeRow(
        trackId: draft.trackId,
        fieldId: draft.fieldId,
        source: draft.source,
        motionPropertyId: draft.motionPropertyId,
        label: registeredKeyframeRowLabel(draft),
        channel: draft.channel,
        effectEnabled: draft.effectEnabled,
        points: draft.points,
      ),
    );
  }

  for (final id in _docFieldOrder) {
    final b = docBuckets[id];
    if (b == null) continue;
    final type = id.substring(4, id.lastIndexOf('.'));
    emit(id, b, RegisteredKeyframeSource.document, null, _docChannel(type));
  }
  for (final prop in ProfessionalWorkbenchController.motionPropertyIds) {
    final b = curveBuckets[prop];
    if (b == null) continue;
    emit(
      'curve:$prop',
      b,
      RegisteredKeyframeSource.motionCurve,
      prop,
      _curveChannel(prop),
    );
  }
  return TrackKeyframeRowsResult(
    rows: List.unmodifiable(rows),
    skippedUnregisteredCount: counter.unregistered,
    skippedInvalidCount: counter.invalid,
  );
}

void _collectDocument(
  Map<String, dynamic> preview,
  List<WorkbenchClip> clips,
  _Counter counter,
  Map<String, _Bucket> buckets, {
  String? activeClipId,
  required String dragSide,
  int? dragTarget,
}) {
  if (!preview.containsKey('nleDocument')) return;
  final rawDoc = preview['nleDocument'];
  if (rawDoc == null) return;
  if (rawDoc is! Map) {
    counter.invalid++;
    return;
  }
  final effectsRaw = rawDoc['effects'];
  if (effectsRaw == null) return;
  if (effectsRaw is! List) {
    counter.invalid++;
    return;
  }

  final byId = <String, Map>{};
  final effects = <Map>[];
  for (final e in effectsRaw) {
    if (e is! Map) {
      counter.invalid++;
      continue;
    }
    effects.add(e);
    final id = e['id'];
    if (id is String) byId[id] = e;
  }

  // clipId -> effectIds; a null list means "fall back to effect owner".
  Map<String, List<String>?>? clipEffectIds;
  final seqRaw = rawDoc['sequences'];
  if (seqRaw != null) {
    if (seqRaw is! List) {
      counter.invalid++;
    } else {
      clipEffectIds = <String, List<String>?>{};
      for (final seq in seqRaw) {
        if (seq is! Map) {
          counter.invalid++;
          continue;
        }
        final tracks = seq['tracks'];
        if (tracks == null) continue;
        if (tracks is! List) {
          counter.invalid++;
          continue;
        }
        for (final t in tracks) {
          if (t is! Map) {
            counter.invalid++;
            continue;
          }
          final items = t['items'];
          if (items == null) continue;
          if (items is! List) {
            counter.invalid++;
            continue;
          }
          for (final item in items) {
            if (item is! Map) {
              counter.invalid++;
              continue;
            }
            final id = item['id'];
            if (id is! String) {
              counter.invalid++;
              continue;
            }
            final ids = item['effectIds'];
            if (ids == null) {
              clipEffectIds[id] = null;
            } else if (ids is List && ids.every((x) => x is String)) {
              clipEffectIds[id] = ids.cast<String>();
            } else {
              counter.invalid++;
              clipEffectIds[id] = null;
            }
          }
        }
      }
    }
  }

  for (final clip in clips) {
    final startUs = registeredKeyframeEffectiveClipStartUs(
      clip,
      activeClipId: activeClipId,
      dragSide: dragSide,
      dragTarget: dragTarget,
    );
    final durationSec = clip.durationUs / 1e6;
    final linked = <Map>[];
    final listed = clipEffectIds == null ? null : clipEffectIds[clip.id];
    if (listed != null) {
      for (final id in listed) {
        final e = byId[id];
        if (e != null) linked.add(e);
      }
    } else {
      for (final e in effects) {
        final owner = e['owner'];
        if (owner == null) continue;
        if (owner is! Map) {
          counter.invalid++;
          continue;
        }
        if (owner['kind'] == 'clip' && owner['id'] == clip.id) linked.add(e);
      }
    }
    final seen = <Map>{};
    for (final e in linked) {
      if (!seen.add(e)) continue;
      final type = e['type'];
      if (type is! String) {
        counter.invalid++;
        continue;
      }
      final kfs = e['keyframes'];
      if (kfs == null) continue;
      if (kfs is! List) {
        counter.invalid++;
        continue;
      }
      if (!_registeredDocTypes.contains(type)) {
        if (kfs.isNotEmpty) counter.unregistered += kfs.length;
        continue;
      }
      final enabled = e['enabled'] != false;
      for (final k in kfs) {
        if (k is! Map) {
          counter.invalid++;
          continue;
        }
        final fieldId = _docFieldId(type, k['param']);
        if (fieldId == null) {
          counter.unregistered++;
          continue;
        }
        final t = _qSeconds(k['localTime']);
        if (t == null || t < 0 || t > durationSec + 1e-6) {
          counter.invalid++;
          continue;
        }
        (buckets[fieldId] ??= _Bucket()).points.add(
          RegisteredKeyframePoint(
            clipId: clip.id,
            timelineUs: startUs + (t * 1e6).round(),
            localTimeSec: t,
            valueSummary: _summary(k['value']),
            interpolation: '${k['interpolation'] ?? 'linear'}',
            effectEnabled: enabled,
          ),
        );
      }
    }
  }
}

void _collectCurves(
  Map<String, dynamic> preview,
  List<WorkbenchClip> clips,
  _Counter counter,
  Map<String, _Bucket> buckets, {
  String? activeClipId,
  required String dragSide,
  int? dragTarget,
}) {
  if (!preview.containsKey('clips')) return;
  final all = preview['clips'];
  if (all == null) return;
  if (all is! Map) {
    counter.invalid++;
    return;
  }
  for (final clip in clips) {
    if (!all.containsKey(clip.id)) continue;
    final cfg = all[clip.id];
    if (cfg == null) continue;
    if (cfg is! Map) {
      counter.invalid++;
      continue;
    }
    if (!cfg.containsKey('curve')) continue;
    final raw = cfg['curve'];
    if (raw == null) continue;
    if (raw is! Map) {
      counter.invalid++;
      continue;
    }
    final startUs = registeredKeyframeEffectiveClipStartUs(
      clip,
      activeClipId: activeClipId,
      dragSide: dragSide,
      dragTarget: dragTarget,
    );
    final durationSec = clip.durationUs / 1e6;
    final isLegacy = raw['keys'] is List;
    final Map<String, Object?> curveMap;
    if (isLegacy) {
      final prop = '${raw['property'] ?? 'opacity'}';
      curveMap = {prop: raw};
    } else {
      curveMap = {for (final en in raw.entries) '${en.key}': en.value};
    }
    for (final p in curveMap.keys) {
      if (!ProfessionalWorkbenchController.motionPropertyIds.contains(p)) {
        counter.unregistered++;
      }
    }
    for (final prop in ProfessionalWorkbenchController.motionPropertyIds) {
      if (!curveMap.containsKey(prop)) continue;
      motion.KeyframeTrack parsed;
      try {
        parsed = motion.parseClipMotionCurveBucket(
          curveMap[prop],
          expectedProperty: prop,
          requirePropertyMatch: !isLegacy,
        );
      } catch (_) {
        // ClipMotionMaskException / ArgumentError and any other parse failure.
        counter.invalid++;
        continue;
      }
      if (parsed.keys.isEmpty) continue;
      for (final kf in parsed.keys) {
        final t = kf.time;
        if (!t.isFinite || t < 0 || t > durationSec + 1e-6) {
          counter.invalid++;
          continue;
        }
        (buckets[prop] ??= _Bucket()).points.add(
          RegisteredKeyframePoint(
            clipId: clip.id,
            timelineUs: startUs + (t * 1e6).round(),
            localTimeSec: t,
            valueSummary: _summary(kf.value),
            interpolation: kf.interpolation.name,
            effectEnabled: true,
          ),
        );
      }
    }
  }
}
