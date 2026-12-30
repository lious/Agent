import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import 'audio_mix_recipe.dart';
import 'effect_registry.dart';
import 'nest.dart';
import 'program_audio_contributions.dart';
import 'retime.dart';
import 'speed_curve.dart';
import 'time.dart';
import 'visual_track_visibility.dart';

const nestHistoricalPinRenderUnsupported =
    'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED';

const _effectTransitionTypes = <String>{
  'studio.fx/lumaWipe',
  'studio.fx/pushTransition',
  'studio.fx/slideTransition',
  'studio.fx/wipeTransition',
  'studio.fx/dipToColorTransition',
  'studio.fx/irisWipeTransition',
  'studio.fx/clockWipeTransition',
  'studio.fx/zoomTransition',
};

const _allowedVideoNestEffects = <String>{
  'opacity',
  'transform2d',
  'studio.fx/speedCurve',
};

final class ResolvedNestedVideoLayer {
  const ResolvedNestedVideoLayer({
    required this.isBackground,
    this.backgroundRGBA,
    this.assetId,
    this.sourceVersion,
    this.streamId,
    required this.sourceTime,
    required this.leafClipId,
    required this.leafLocalTime,
    required this.pathClipIds,
    this.opacityQ16 = 65536,
    this.transform2d,
    this.rasterEffects,
    this.isStillImage = false,
  });

  final bool isBackground;
  final List<double>? backgroundRGBA;
  final String? assetId;
  final String? sourceVersion;
  final String? streamId;
  final Q sourceTime;
  final String leafClipId;
  final Q leafLocalTime;
  final List<String> pathClipIds;
  final int opacityQ16;
  final Map<String, double>? transform2d;
  final Map<String, Map<String, double>>? rasterEffects;
  final bool isStillImage;
}

final class ResolvedNestedAudioContribution {
  const ResolvedNestedAudioContribution({
    required this.rootTrackId,
    required this.busId,
    required this.leafAssetId,
    this.leafStreamId,
    required this.leafClipId,
    required this.embeddedFromVideo,
    required this.rootStart,
    required this.rootDuration,
    required this.leafSourceStart,
    required this.leafSourceDuration,
    required this.effectiveRate,
    required this.composedGainDb,
    required this.isNested,
    required this.rawLeafClip,
  });

  final String rootTrackId;
  final String busId;
  final String leafAssetId;
  final String? leafStreamId;
  final String leafClipId;
  final bool embeddedFromVideo;
  final Q rootStart;
  final Q rootDuration;
  final Q leafSourceStart;
  final Q leafSourceDuration;
  final Q effectiveRate;
  final double composedGainDb;
  final bool isNested;
  final Map<String, dynamic> rawLeafClip;
}

final class ResolvedNestedExportLeaf {
  const ResolvedNestedExportLeaf({
    required this.assetId,
    this.sourceVersion,
    this.streamId,
    required this.leafClipId,
    required this.sourceStart,
    required this.sourceDuration,
    required this.isVideo,
    required this.isStillImage,
    this.opacityQ16 = 65536,
    this.transform2d,
    this.rasterEffects,
  });

  final String assetId;
  final String? sourceVersion;
  final String? streamId;
  final String leafClipId;
  final Q sourceStart;
  final Q sourceDuration;
  final bool isVideo;
  final bool isStillImage;
  final int opacityQ16;
  final Map<String, double>? transform2d;
  final Map<String, Map<String, double>>? rasterEffects;

  bool get hasEffects =>
      opacityQ16 != 65536 || transform2d != null || rasterEffects != null;
}

Map<String, dynamic> nestedAudioSegmentFields(
  Map<String, dynamic> d,
  ResolvedNestedAudioContribution contribution,
) {
  if (!contribution.isNested) {
    return officialClipGainForAudioSegment(
      d,
      Map<String, dynamic>.from(contribution.rawLeafClip),
    );
  }
  return {
    'gainDb': contribution.composedGainDb,
    'timeMap': {
      'kind': 'linear',
      'rate': contribution.effectiveRate.toJson(),
    },
    'clipStart': contribution.rootStart.toJson(),
    'sourceStart': contribution.leafSourceStart.toJson(),
    'rate': contribution.effectiveRate.toJson(),
    'sourceAnchored': false,
  };
}

Map<String, Map<String, dynamic>> _sequencesById(Map<String, dynamic> d) {
  final out = <String, Map<String, dynamic>>{};
  for (final raw in (d['sequences'] as List?) ?? const []) {
    if (raw is Map && raw['id'] is String) {
      out[raw['id'] as String] = Map<String, dynamic>.from(raw);
    }
  }
  return out;
}

Map<String, Map<String, dynamic>> _effectsById(Map<String, dynamic> d) {
  final out = <String, Map<String, dynamic>>{};
  for (final raw in (d['effects'] as List?) ?? const []) {
    if (raw is Map && raw['id'] is String) {
      out[raw['id'] as String] = Map<String, dynamic>.from(raw);
    }
  }
  return out;
}

Map<String, dynamic> _resolveOnlineChildSequence(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> seqById,
) {
  final clipId = clip['id'] as String? ?? '';
  final source = clip['source'] as Map;
  final seqId = source['id'] as String;
  final pinnedVersion = source['version'] as String?;
  final child = seqById[seqId];
  if (child == null) {
    throw StudioException('REF_NOT_FOUND', seqId);
  }
  if (pinnedVersion != null && child['version'] == pinnedVersion) {
    return child;
  }
  final retained = (d['retainedSources'] as List?) ?? const [];
  final isHistorical = retained.any(
    (r) =>
        r is Map &&
        r['kind'] == 'sequence' &&
        r['id'] == seqId &&
        r['version'] == pinnedVersion,
  );
  if (isHistorical) {
    throw StudioException(nestHistoricalPinRenderUnsupported, clipId);
  }
  throw StudioException('SOURCE_VERSION_MISSING', clipId);
}

Set<String> _allClipIdsInSequence(Map<String, dynamic> seq) {
  final out = <String>{};
  for (final rawTrack in (seq['tracks'] as List?) ?? const []) {
    if (rawTrack is! Map) continue;
    for (final rawItem in (rawTrack['items'] as List?) ?? const []) {
      if (rawItem is Map && rawItem['id'] is String) {
        out.add(rawItem['id'] as String);
      }
    }
  }
  return out;
}

void _requireNoNestTransitions(
  Map<String, dynamic> d, {
  required String nestClipId,
  required String childSequenceId,
  required Set<String> childClipIds,
}) {
  bool touches(Object? id) =>
      id is String && (id == nestClipId || childClipIds.contains(id));

  for (final raw in (d['transitions'] as List?) ?? const []) {
    if (raw is! Map || raw['enabled'] != true) continue;
    if (touches(raw['leftClipId']) || touches(raw['rightClipId'])) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_TRANSITION_UNSUPPORTED',
      );
    }
  }
  for (final raw in (d['effects'] as List?) ?? const []) {
    if (raw is! Map || raw['enabled'] != true) continue;
    if (!_effectTransitionTypes.contains(raw['type'])) continue;
    final owner = raw['owner'];
    if (owner is Map &&
        owner['kind'] == 'sequence' &&
        owner['id'] == childSequenceId) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_TRANSITION_UNSUPPORTED',
      );
    }
    final params = raw['parameters'];
    if (params is Map &&
        (touches(params['leftClipId']) || touches(params['rightClipId']))) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_TRANSITION_UNSUPPORTED',
      );
    }
  }
}

void _validateVideoNestEffects(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> effectsById,
) {
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e == null) {
      throw const StudioException('REF_NOT_FOUND');
    }
    final type = e['type'] as String?;
    if (type == null || !_allowedVideoNestEffects.contains(type)) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_CLIP_EFFECT_UNSUPPORTED',
      );
    }
    if (type == 'opacity' || type == 'transform2d') {
      final kfs = (e['keyframes'] as List?) ?? const [];
      if (kfs.isNotEmpty) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_CLIP_EFFECT_UNSUPPORTED',
        );
      }
      if (type == 'transform2d' && e['enabled'] != false) {
        validateTransform2d(Map<String, dynamic>.from(e['parameters'] as Map));
      }
    }
  }
}

int _staticOpacityQ16ForNestClip(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> effectsById,
) {
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e != null && e['type'] == 'opacity') {
      if (e['enabled'] == false) return 65536;
      final value = (e['parameters']['value'] as num).toDouble();
      if (!value.isFinite || value < 0.0 || value > 1.0) {
        throw const StudioException('OPACITY_RANGE');
      }
      return (value * 65536.0).round().clamp(0, 65536);
    }
  }
  return 65536;
}

Map<String, double>? _staticTransform2dForNestClip(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> effectsById,
) {
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e != null && e['type'] == 'transform2d') {
      if (e['enabled'] == false) return null;
      final rawParams = Map<String, dynamic>.from(e['parameters'] as Map);
      validateTransform2d(rawParams);
      final p = <String, double>{
        for (final k in identityTransform2d.keys)
          k: (rawParams[k] as num).toDouble(),
      };
      if (identityTransform2d.keys.every((k) => p[k] == identityTransform2d[k])) {
        return null;
      }
      return p;
    }
  }
  return null;
}

void _validateAudioNestEffects(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> effectsById, {
  required bool embeddedFromVideo,
}) {
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e == null) {
      throw const StudioException('REF_NOT_FOUND');
    }
    final type = e['type'] as String?;
    if (type == 'studio.fx/speedCurve') {
      if (e['enabled'] != false) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
        );
      }
      continue;
    }
    if (type == 'gain') {
      final kfs = (e['keyframes'] as List?) ?? const [];
      if (e['enabled'] != false && kfs.isNotEmpty) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
        );
      }
      continue;
    }
    if (embeddedFromVideo &&
        type != null &&
        _allowedVideoNestEffects.contains(type)) {
      continue;
    }
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_CLIP_EFFECT_UNSUPPORTED',
    );
  }
}

double _readStaticGainDbDirect(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> effectsById,
) {
  final rawCurves = d['_clipAudioGainCurvesByClipId'];
  if (rawCurves is Map && rawCurves[clip['id']] != null) {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
    );
  }
  var gainDb = 0.0;
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e == null || e['type'] != 'gain') continue;
    if (e['enabled'] == false) continue;
    final kfs = (e['keyframes'] as List?) ?? const [];
    if (kfs.isNotEmpty) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
      );
    }
    final rawVal = e['parameters'] is Map ? e['parameters']['gainDb'] : null;
    if (rawVal is! num || !rawVal.isFinite) {
      throw const StudioException('AUDIO_PARAMETER_RANGE');
    }
    gainDb += rawVal.toDouble();
  }
  return gainDb;
}

Q _requireLinearAudioRate(Map<String, dynamic> d, Map clip) {
  if (speedCurveMapForClip(d, clip) != null) {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
    );
  }
  final tm = clip['timeMap'];
  if (tm is Map && tm['kind'] != 'linear') {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
    );
  }
  final retime = RetimeMap.fromClipTimeMap(clip);
  if (retime.kind != 'linear' || retime.rate <= Q.of(0)) {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
    );
  }
  return retime.rate;
}

/// Compose two 7-key 2D transforms in canvas pixel space (matching
/// native/studio_media/src/studio_media.cpp:527,535,547-549 and
/// s5_still_alpha_effects.dart:186-219).
///
/// Rejects shear with UNSUPPORTED_EDIT_TECHNIQUE (NEST_TRANSFORM_SHEAR).
Map<String, double>? composeTransform2d(
  Map<String, dynamic>? parent,
  Map<String, dynamic>? child, {
  required double canvasWidth,
  required double canvasHeight,
}) {
  if (parent == null && child == null) return null;
  Map<String, double> normalize(Map<String, dynamic> raw) {
    validateTransform2d(raw);
    return {
      for (final k in identityTransform2d.keys) k: (raw[k] as num).toDouble(),
    };
  }

  if (parent == null) return normalize(child!);
  if (child == null) return normalize(parent);

  final p = normalize(parent);
  final c = normalize(child);

  ({double a, double b, double c, double d, double e, double f}) toMatrix(
    Map<String, double> t,
  ) {
    final axPx = t['anchorX']! * canvasWidth;
    final ayPx = t['anchorY']! * canvasHeight;
    final tx = t['translateX']!;
    final ty = t['translateY']!;
    final sx = t['scaleX']!;
    final sy = t['scaleY']!;
    final rad = t['rotationDeg']!.remainder(360.0) * math.pi / 180.0;
    final cosA = math.cos(rad);
    final sinA = math.sin(rad);
    final a = cosA * sx;
    final b = -sinA * sy;
    final cc = sinA * sx;
    final d = cosA * sy;
    final e = (axPx + tx) - (a * axPx + b * ayPx);
    final f = (ayPx + ty) - (cc * axPx + d * ayPx);
    return (a: a, b: b, c: cc, d: d, e: e, f: f);
  }

  final mp = toMatrix(p);
  final mc = toMatrix(c);

  final a = mp.a * mc.a + mp.b * mc.c;
  final b = mp.a * mc.b + mp.b * mc.d;
  final cc = mp.c * mc.a + mp.d * mc.c;
  final d = mp.c * mc.b + mp.d * mc.d;
  final e = mp.a * mc.e + mp.b * mc.f + mp.e;
  final f = mp.c * mc.e + mp.d * mc.f + mp.f;

  final col1 = math.sqrt(a * a + cc * cc);
  final col2 = math.sqrt(b * b + d * d);
  final dot = a * b + cc * d;
  final tol = 1e-6 * math.max(1.0, col1 * col2);
  if (!dot.isFinite || dot.abs() > tol) {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_TRANSFORM_SHEAR',
    );
  }
  final det = a * d - b * cc;
  if (!det.isFinite || det <= 0.0) {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_TRANSFORM_SHEAR',
    );
  }

  var deg = math.atan2(cc, a) * 180.0 / math.pi;
  if (deg == 0.0) deg = 0.0;
  final tx = e == 0.0 ? 0.0 : e;
  final ty = f == 0.0 ? 0.0 : f;

  final out = <String, double>{
    'translateX': tx,
    'translateY': ty,
    'scaleX': col1,
    'scaleY': col2,
    'rotationDeg': deg,
    'anchorX': 0.0,
    'anchorY': 0.0,
  };
  validateTransform2d(Map<String, dynamic>.from(out));
  return out;
}

void validateNestedClipForRender(
  Map<String, dynamic> d,
  Map clip, {
  required bool allowSourceCanvasMismatch,
  required Map<String, Map> assetsById,
  required Map canvas,
}) {
  final seqById = _sequencesById(d);
  final effectsById = _effectsById(d);
  final rootId =
      (d['rootSequenceId'] as String?) ??
      ((d['sequences'] as List).first as Map)['id'] as String;

  void walkNestClip(
    Map nestClip,
    int depth,
    Set<String> visiting,
  ) {
    if (depth > NestResolver.maxDepth) {
      throw StudioException(nestDepth, nestClip['source']['id'] as String);
    }
    final childSeq = _resolveOnlineChildSequence(d, nestClip, seqById);
    final childSeqId = childSeq['id'] as String;
    if (visiting.contains(childSeqId)) {
      throw StudioException(nestCycle, childSeqId);
    }
    final childClipIds = _allClipIdsInSequence(childSeq);
    _requireNoNestTransitions(
      d,
      nestClipId: nestClip['id'] as String,
      childSequenceId: childSeqId,
      childClipIds: childClipIds,
    );
    _validateVideoNestEffects(d, nestClip, effectsById);
    if (speedCurveMapForClip(d, nestClip) == null) {
      RetimeMap.fromClipTimeMap(nestClip);
    }

    final nextVisiting = <String>{...visiting, childSeqId};
    for (final rawTrack in (childSeq['tracks'] as List?) ?? const []) {
      if (rawTrack is! Map || rawTrack['kind'] != 'video') continue;
      for (final rawItem in (rawTrack['items'] as List?) ?? const []) {
        if (rawItem is! Map) continue;
        if (rawItem['enabled'] == false || rawItem['source'] == null) continue;
        final src = rawItem['source'] as Map;
        if (src['kind'] == 'sequence') {
          walkNestClip(rawItem, depth + 1, nextVisiting);
        } else {
          final asset = assetsById[src['id']];
          if (asset != null && asset['kind'] == 'image') {
            if (src['streamId'] != null) {
              throw const StudioException('SOURCE_STREAM_MISMATCH');
            }
          } else {
            if (asset == null) {
              throw const StudioException('REF_NOT_FOUND');
            }
            final stream = (asset['streams'] as List).singleWhere(
              (s) => s['id'] == src['streamId'],
            );
            if (!allowSourceCanvasMismatch &&
                (stream['width'] != canvas['width'] ||
                    stream['height'] != canvas['height'])) {
              throw const StudioException('TIMELINE_SCALING_UNSUPPORTED');
            }
          }
          if (speedCurveMapForClip(d, rawItem) == null) {
            RetimeMap.fromClipTimeMap(rawItem);
          }
        }
      }
    }
  }

  walkNestClip(clip, 2, {rootId});
}

List<Map<String, dynamic>> _visibleVideoTracksSorted(
  Map<String, dynamic> seq,
) {
  final visibleIds = visibleVideoTrackIds(seq);
  final tracks = <Map<String, dynamic>>[
    for (final raw in (seq['tracks'] as List?) ?? const [])
      if (raw is Map &&
          raw['kind'] == 'video' &&
          visibleIds.contains(raw['id']))
        Map<String, dynamic>.from(raw),
  ];
  tracks.sort(
    (a, b) => ((a['order'] as num?) ?? 0).compareTo((b['order'] as num?) ?? 0),
  );
  return tracks;
}

List<ResolvedNestedVideoLayer> resolveNestedVideoLayersAt(
  Map<String, dynamic> d,
  Q rootTime, {
  String? onlyRootVideoTrackId,
}) {
  final seqById = _sequencesById(d);
  final effectsById = _effectsById(d);
  final assetsById = <String, Map<String, dynamic>>{
    for (final a in (d['assets'] as List?) ?? const [])
      if (a is Map && a['id'] is String)
        a['id'] as String: Map<String, dynamic>.from(a),
  };
  final rawSeqs = d['sequences'] as List;
  final rootSeq = Map<String, dynamic>.from(rawSeqs.first as Map);
  final rootId = (d['rootSequenceId'] as String?) ?? (rootSeq['id'] as String);
  final canvas = rootSeq['canvas'] as Map;
  final canvasW = (canvas['width'] as num).toDouble();
  final canvasH = (canvas['height'] as num).toDouble();

  List<ResolvedNestedVideoLayer> resolveClip(
    Map<String, dynamic> clip,
    Q seqTime,
    int depth,
    Set<String> visiting,
    List<String> ancestorClipIds,
  ) {
    final clipId = clip['id'] as String;
    final clipStart = Q.fromJson(
      Map<String, dynamic>.from(clip['timelineRange']['start'] as Map),
    );
    final localTime = seqTime - clipStart;
    final source = clip['source'] as Map;
    final pathIds = <String>[...ancestorClipIds, clipId];

    if (source['kind'] != 'sequence') {
      final assetId = source['id'] as String;
      final asset = assetsById[assetId];
      return [
        ResolvedNestedVideoLayer(
          isBackground: false,
          assetId: assetId,
          sourceVersion: source['version'] as String?,
          streamId: source['streamId'] as String?,
          sourceTime:
              Q.fromJson(
                Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
              ) +
              clipSourceOffsetAt(clip, localTime, project: d),
          leafClipId: clipId,
          leafLocalTime: localTime,
          pathClipIds: pathIds,
          opacityQ16: clipOpacityQ16(d, clip, localTime),
          transform2d: clipTransform2d(d, clip, localTime),
          rasterEffects: clipRasterEffects(d, clip, localTime),
          isStillImage: asset != null && asset['kind'] == 'image',
        ),
      ];
    }

    if (depth > NestResolver.maxDepth) {
      throw StudioException(nestDepth, source['id'] as String);
    }
    final childSeq = _resolveOnlineChildSequence(d, clip, seqById);
    final childSeqId = childSeq['id'] as String;
    if (visiting.contains(childSeqId)) {
      throw StudioException(nestCycle, childSeqId);
    }
    final childClipIds = _allClipIdsInSequence(childSeq);
    _requireNoNestTransitions(
      d,
      nestClipId: clipId,
      childSequenceId: childSeqId,
      childClipIds: childClipIds,
    );
    _validateVideoNestEffects(d, clip, effectsById);

    final parentOpacityQ16 = _staticOpacityQ16ForNestClip(d, clip, effectsById);
    final parentTransform2d = _staticTransform2dForNestClip(
      d,
      clip,
      effectsById,
    );

    final subLayers = <ResolvedNestedVideoLayer>[];
    final rawBg = childSeq['backgroundRGBA'];
    if (rawBg is List && rawBg.length == 4 && rawBg[3] is num) {
      final alpha = (rawBg[3] as num).toDouble();
      if (alpha > 0.0) {
        final bgList = List<double>.unmodifiable([
          for (var i = 0; i < 4; i++) (rawBg[i] as num).toDouble(),
        ]);
        subLayers.add(
          ResolvedNestedVideoLayer(
            isBackground: true,
            backgroundRGBA: bgList,
            sourceTime: Q.of(0),
            leafClipId: clipId,
            leafLocalTime: Q.of(0),
            pathClipIds: pathIds,
            opacityQ16: 65536,
            transform2d: null,
          ),
        );
      }
    }

    final childTime =
        Q.fromJson(
          Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
        ) +
        clipSourceOffsetAt(clip, localTime, project: d);
    final childDuration = Q.fromJson(
      Map<String, dynamic>.from(childSeq['duration'] as Map),
    );
    if (childTime >= Q.of(0) && childTime < childDuration) {
      final nextVisiting = <String>{...visiting, childSeqId};
      for (final track in _visibleVideoTracksSorted(childSeq)) {
        for (final rawItem in (track['items'] as List?) ?? const []) {
          if (rawItem is! Map) continue;
          if (rawItem['enabled'] == false || rawItem['source'] == null) {
            continue;
          }
          final range = rawItem['timelineRange'] as Map;
          final start = Q.fromJson(
            Map<String, dynamic>.from(range['start'] as Map),
          );
          final dur = Q.fromJson(
            Map<String, dynamic>.from(range['duration'] as Map),
          );
          if (childTime < start || childTime >= start + dur) continue;
          subLayers.addAll(
            resolveClip(
              Map<String, dynamic>.from(rawItem),
              childTime,
              depth + 1,
              nextVisiting,
              pathIds,
            ),
          );
        }
      }
    }

    if (parentOpacityQ16 < 65536 && subLayers.length > 1) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED',
      );
    }

    return [
      for (final layer in subLayers)
        ResolvedNestedVideoLayer(
          isBackground: layer.isBackground,
          backgroundRGBA: layer.backgroundRGBA,
          assetId: layer.assetId,
          sourceVersion: layer.sourceVersion,
          streamId: layer.streamId,
          sourceTime: layer.sourceTime,
          leafClipId: layer.leafClipId,
          leafLocalTime: layer.leafLocalTime,
          pathClipIds: layer.pathClipIds,
          opacityQ16: ((parentOpacityQ16 * layer.opacityQ16) + 32768) >> 16,
          transform2d: composeTransform2d(
            parentTransform2d,
            layer.transform2d,
            canvasWidth: canvasW,
            canvasHeight: canvasH,
          ),
          rasterEffects: layer.rasterEffects,
          isStillImage: layer.isStillImage,
        ),
    ];
  }

  final out = <ResolvedNestedVideoLayer>[];
  final rootTracks = _visibleVideoTracksSorted(rootSeq);
  for (final track in rootTracks) {
    if (onlyRootVideoTrackId != null && track['id'] != onlyRootVideoTrackId) {
      continue;
    }
    for (final rawItem in (track['items'] as List?) ?? const []) {
      if (rawItem is! Map) continue;
      if (rawItem['enabled'] == false || rawItem['source'] == null) continue;
      final range = rawItem['timelineRange'] as Map;
      final start = Q.fromJson(
        Map<String, dynamic>.from(range['start'] as Map),
      );
      final dur = Q.fromJson(
        Map<String, dynamic>.from(range['duration'] as Map),
      );
      if (rootTime < start || rootTime >= start + dur) continue;
      out.addAll(
        resolveClip(
          Map<String, dynamic>.from(rawItem),
          rootTime,
          2,
          {rootId},
          const [],
        ),
      );
    }
  }
  return out;
}

List<ResolvedNestedAudioContribution> resolveNestedProgramAudioContributions(
  Map<String, dynamic> d, {
  required bool includeEmbeddedAudioInProgramAudio,
}) {
  final sequences = d['sequences'] as List?;
  if (sequences == null || sequences.isEmpty) {
    return const [];
  }
  final rootSeq = Map<String, dynamic>.from(sequences.first as Map);
  final rootId = (d['rootSequenceId'] as String?) ?? (rootSeq['id'] as String);
  final masterBusId = rootSeq['masterBusId'] as String? ?? 'master';
  final seqById = _sequencesById(d);
  final effectsById = _effectsById(d);

  final rootContributions = collectProgramAudioContributions(
    sequence: rootSeq,
    includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
  );
  final out = <ResolvedNestedAudioContribution>[];

  void walkChild({
    required Map<String, dynamic> childSeq,
    required String rootTrackId,
    required String busId,
    required bool embeddedFromVideo,
    required Q parentRootStart,
    required Q windowStartInSeq,
    required Q windowEndInSeq,
    required Q parentRate,
    required double parentGainSum,
    required int depth,
    required Set<String> visiting,
  }) {
    final childContributions = collectProgramAudioContributions(
      sequence: childSeq,
      includeEmbeddedAudioInProgramAudio: embeddedFromVideo,
    );
    for (final c in childContributions) {
      final clip = Map<String, dynamic>.from(c.clip);
      final source = clip['source'] as Map;
      final cStart = Q.fromJson(
        Map<String, dynamic>.from(clip['timelineRange']['start'] as Map),
      );
      final cDur = Q.fromJson(
        Map<String, dynamic>.from(clip['timelineRange']['duration'] as Map),
      );
      final ovStart = windowStartInSeq > cStart ? windowStartInSeq : cStart;
      final ovEnd = windowEndInSeq < cStart + cDur
          ? windowEndInSeq
          : cStart + cDur;
      if (ovEnd <= ovStart) continue;

      final cRate = _requireLinearAudioRate(d, clip);
      final cGain = _readStaticGainDbDirect(d, clip, effectsById);
      final newRootStart =
          parentRootStart + (ovStart - windowStartInSeq) / parentRate;
      final newRootDuration = (ovEnd - ovStart) / parentRate;
      final cSrcStart = Q.fromJson(
        Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
      );
      final cSrcDur = Q.fromJson(
        Map<String, dynamic>.from(clip['sourceRange']['duration'] as Map),
      );

      if (source['kind'] == 'sequence') {
        if (depth + 1 > NestResolver.maxDepth) {
          throw StudioException(nestDepth, source['id'] as String);
        }
        final nextSeq = _resolveOnlineChildSequence(d, clip, seqById);
        final nextSeqId = nextSeq['id'] as String;
        if (visiting.contains(nextSeqId)) {
          throw StudioException(nestCycle, nextSeqId);
        }
        _requireNoNestTransitions(
          d,
          nestClipId: clip['id'] as String,
          childSequenceId: nextSeqId,
          childClipIds: _allClipIdsInSequence(nextSeq),
        );
        _validateAudioNestEffects(
          d,
          clip,
          effectsById,
          embeddedFromVideo: embeddedFromVideo,
        );
        final nextSeqDur = Q.fromJson(
          Map<String, dynamic>.from(nextSeq['duration'] as Map),
        );
        final nextWinStart = cSrcStart + (ovStart - cStart) * cRate;
        var nextWinEnd = cSrcStart + (ovEnd - cStart) * cRate;
        if (nextWinEnd > cSrcStart + cSrcDur) nextWinEnd = cSrcStart + cSrcDur;
        if (nextWinEnd > nextSeqDur) nextWinEnd = nextSeqDur;
        if (nextWinEnd <= nextWinStart) continue;

        walkChild(
          childSeq: nextSeq,
          rootTrackId: rootTrackId,
          busId: busId,
          embeddedFromVideo: embeddedFromVideo,
          parentRootStart: newRootStart,
          windowStartInSeq: nextWinStart,
          windowEndInSeq: nextWinEnd,
          parentRate: parentRate * cRate,
          parentGainSum: parentGainSum + cGain,
          depth: depth + 1,
          visiting: {...visiting, nextSeqId},
        );
      } else {
        final leafSrcStart = cSrcStart + (ovStart - cStart) * cRate;
        final leafSrcDur = (ovEnd - ovStart) * cRate;
        final totalGain = (parentGainSum + cGain).clamp(-96.0, 12.0).toDouble();
        out.add(
          ResolvedNestedAudioContribution(
            rootTrackId: rootTrackId,
            busId: busId,
            leafAssetId: source['id'] as String,
            leafStreamId: source['streamId'] as String?,
            leafClipId: clip['id'] as String,
            embeddedFromVideo: embeddedFromVideo,
            rootStart: newRootStart,
            rootDuration: newRootDuration,
            leafSourceStart: leafSrcStart,
            leafSourceDuration: leafSrcDur,
            effectiveRate: parentRate * cRate,
            composedGainDb: totalGain,
            isNested: true,
            rawLeafClip: clip,
          ),
        );
      }
    }
  }

  for (final c in rootContributions) {
    final track = c.track;
    final clip = Map<String, dynamic>.from(c.clip);
    final source = clip['source'] as Map;
    final rootTrackId = track['id'] as String;
    final busId = (track['busId'] as String?) ?? masterBusId;
    final clipStart = Q.fromJson(
      Map<String, dynamic>.from(clip['timelineRange']['start'] as Map),
    );
    final clipDur = Q.fromJson(
      Map<String, dynamic>.from(clip['timelineRange']['duration'] as Map),
    );
    final srcStart = Q.fromJson(
      Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
    );
    final srcDur = Q.fromJson(
      Map<String, dynamic>.from(clip['sourceRange']['duration'] as Map),
    );

    if (source['kind'] != 'sequence') {
      final curve = speedCurveMapForClip(d, clip);
      final rate =
          curve?.averageRate ?? RetimeMap.fromClipTimeMap(clip).rate;
      out.add(
        ResolvedNestedAudioContribution(
          rootTrackId: rootTrackId,
          busId: busId,
          leafAssetId: source['id'] as String,
          leafStreamId: source['streamId'] as String?,
          leafClipId: clip['id'] as String,
          embeddedFromVideo: c.embeddedFromVideo,
          rootStart: clipStart,
          rootDuration: clipDur,
          leafSourceStart: srcStart,
          leafSourceDuration: srcDur,
          effectiveRate: rate,
          composedGainDb: 0.0,
          isNested: false,
          rawLeafClip: clip,
        ),
      );
      continue;
    }

    final childSeq = _resolveOnlineChildSequence(d, clip, seqById);
    final childSeqId = childSeq['id'] as String;
    if (childSeqId == rootId) {
      throw StudioException(nestCycle, childSeqId);
    }
    _requireNoNestTransitions(
      d,
      nestClipId: clip['id'] as String,
      childSequenceId: childSeqId,
      childClipIds: _allClipIdsInSequence(childSeq),
    );
    _validateAudioNestEffects(
      d,
      clip,
      effectsById,
      embeddedFromVideo: c.embeddedFromVideo,
    );
    final parentRate = _requireLinearAudioRate(d, clip);
    final parentGain = _readStaticGainDbDirect(d, clip, effectsById);
    final childSeqDur = Q.fromJson(
      Map<String, dynamic>.from(childSeq['duration'] as Map),
    );
    var winEnd = srcStart + clipDur * parentRate;
    if (winEnd > srcStart + srcDur) winEnd = srcStart + srcDur;
    if (winEnd > childSeqDur) winEnd = childSeqDur;
    if (winEnd <= srcStart) continue;

    walkChild(
      childSeq: childSeq,
      rootTrackId: rootTrackId,
      busId: busId,
      embeddedFromVideo: c.embeddedFromVideo,
      parentRootStart: clipStart,
      windowStartInSeq: srcStart,
      windowEndInSeq: winEnd,
      parentRate: parentRate,
      parentGainSum: parentGain,
      depth: 2,
      visiting: {rootId, childSeqId},
    );
  }

  return out;
}

List<ResolvedNestedExportLeaf> resolveNestedExportAssetRefs(
  Map<String, dynamic> d, {
  String? onlyNestClipId,
}) {
  final sequences = d['sequences'] as List?;
  if (sequences == null || sequences.isEmpty) return const [];
  final rootSeq = Map<String, dynamic>.from(sequences.first as Map);
  final rootId = (d['rootSequenceId'] as String?) ?? (rootSeq['id'] as String);
  final canvas = rootSeq['canvas'] as Map;
  final canvasW = (canvas['width'] as num).toDouble();
  final canvasH = (canvas['height'] as num).toDouble();
  final seqById = _sequencesById(d);
  final effectsById = _effectsById(d);
  final assetsById = <String, Map<String, dynamic>>{
    for (final a in (d['assets'] as List?) ?? const [])
      if (a is Map && a['id'] is String)
        a['id'] as String: Map<String, dynamic>.from(a),
  };

  final out = <ResolvedNestedExportLeaf>[];
  final seen = <String>{};

  void walkNestClip({
    required Map<String, dynamic> clip,
    required bool isVideoTrack,
    required int parentOpacityQ16,
    required Map<String, double>? parentTransform2d,
    required int depth,
    required Set<String> visiting,
  }) {
    if (depth > NestResolver.maxDepth) {
      throw StudioException(nestDepth, clip['source']['id'] as String);
    }
    final childSeq = _resolveOnlineChildSequence(d, clip, seqById);
    final childSeqId = childSeq['id'] as String;
    if (visiting.contains(childSeqId)) {
      throw StudioException(nestCycle, childSeqId);
    }
    _requireNoNestTransitions(
      d,
      nestClipId: clip['id'] as String,
      childSequenceId: childSeqId,
      childClipIds: _allClipIdsInSequence(childSeq),
    );

    var composedOpacity = parentOpacityQ16;
    Map<String, double>? composedTransform = parentTransform2d;
    if (isVideoTrack) {
      _validateVideoNestEffects(d, clip, effectsById);
      final clipOpacity = _staticOpacityQ16ForNestClip(d, clip, effectsById);
      final clipTransform = _staticTransform2dForNestClip(d, clip, effectsById);
      composedOpacity = ((parentOpacityQ16 * clipOpacity) + 32768) >> 16;
      composedTransform = composeTransform2d(
        parentTransform2d,
        clipTransform,
        canvasWidth: canvasW,
        canvasHeight: canvasH,
      );
    } else {
      _validateAudioNestEffects(
        d,
        clip,
        effectsById,
        embeddedFromVideo: false,
      );
    }

    final nextVisiting = <String>{...visiting, childSeqId};
    for (final rawTrack in (childSeq['tracks'] as List?) ?? const []) {
      if (rawTrack is! Map) continue;
      final trackKind = rawTrack['kind'];
      if (isVideoTrack && trackKind != 'video') continue;
      if (!isVideoTrack && trackKind != 'audio') continue;
      for (final rawItem in (rawTrack['items'] as List?) ?? const []) {
        if (rawItem is! Map) continue;
        if (rawItem['enabled'] == false || rawItem['source'] == null) continue;
        final item = Map<String, dynamic>.from(rawItem);
        final src = item['source'] as Map;
        if (src['kind'] == 'sequence') {
          walkNestClip(
            clip: item,
            isVideoTrack: isVideoTrack,
            parentOpacityQ16: composedOpacity,
            parentTransform2d: composedTransform,
            depth: depth + 1,
            visiting: nextVisiting,
          );
        } else {
          final assetId = src['id'] as String;
          final asset = assetsById[assetId];
          final leafOpacity = isVideoTrack ? clipOpacityQ16(d, item) : 65536;
          final leafTransform = isVideoTrack ? clipTransform2d(d, item) : null;
          final leafRaster = isVideoTrack ? clipRasterEffects(d, item) : null;
          final finalOpacity =
              ((composedOpacity * leafOpacity) + 32768) >> 16;
          final finalTransform = isVideoTrack
              ? composeTransform2d(
                  composedTransform,
                  leafTransform,
                  canvasWidth: canvasW,
                  canvasHeight: canvasH,
                )
              : null;
          final srcStart = Q.fromJson(
            Map<String, dynamic>.from(item['sourceRange']['start'] as Map),
          );
          final srcDur = Q.fromJson(
            Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
          );
          final key = [
            assetId,
            src['streamId'] ?? '',
            isVideoTrack,
            item['id'],
            finalOpacity,
            finalTransform,
            leafRaster,
          ].join('|');
          if (seen.add(key)) {
            out.add(
              ResolvedNestedExportLeaf(
                assetId: assetId,
                sourceVersion: src['version'] as String?,
                streamId: src['streamId'] as String?,
                leafClipId: item['id'] as String,
                sourceStart: srcStart,
                sourceDuration: srcDur,
                isVideo: isVideoTrack,
                isStillImage: asset != null && asset['kind'] == 'image',
                opacityQ16: finalOpacity,
                transform2d: finalTransform,
                rasterEffects: leafRaster,
              ),
            );
          }
        }
      }
    }
  }

  for (final rawTrack in (rootSeq['tracks'] as List?) ?? const []) {
    if (rawTrack is! Map) continue;
    final kind = rawTrack['kind'];
    if (kind != 'video' && kind != 'audio') continue;
    for (final rawItem in (rawTrack['items'] as List?) ?? const []) {
      if (rawItem is! Map) continue;
      if (rawItem['enabled'] == false || rawItem['source'] == null) continue;
      final src = rawItem['source'] as Map;
      if (src['kind'] != 'sequence') continue;
      if (onlyNestClipId != null && rawItem['id'] != onlyNestClipId) continue;
      walkNestClip(
        clip: Map<String, dynamic>.from(rawItem),
        isVideoTrack: kind == 'video',
        parentOpacityQ16: 65536,
        parentTransform2d: null,
        depth: 2,
        visiting: {rootId},
      );
    }
  }

  return out;
}
