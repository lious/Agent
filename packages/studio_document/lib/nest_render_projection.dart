import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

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

final class NestedOpacityGroup {
  const NestedOpacityGroup({
    required this.groupKey,
    required this.clipId,
    required this.opacityQ16,
  });

  final String groupKey;
  final String clipId;
  final int opacityQ16;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NestedOpacityGroup &&
          other.groupKey == groupKey &&
          other.clipId == clipId &&
          other.opacityQ16 == opacityQ16;

  @override
  int get hashCode => Object.hash(groupKey, clipId, opacityQ16);
}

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
    this.groupStack = const [],
    this.sourceDocumentJson,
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
  final List<NestedOpacityGroup> groupStack;
  final Map<String, dynamic>? sourceDocumentJson;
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
    this.sourceDocumentJson,
    this.automation,
    this.pathClipIds = const <String>[],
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
  final Map<String, dynamic>? sourceDocumentJson;

  /// Composed cross-layer gain envelope in segment-relative seconds
  /// (`{'points': [...]}`), or null for a purely static gain chain.
  final Map<String, dynamic>? automation;

  /// Clip IDs along the nesting path from outermost root clip to [leafClipId].
  final List<String> pathClipIds;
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
    this.sourceDocumentJson,
    this.hasAnimatedParentEffects = false,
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
  final Map<String, dynamic>? sourceDocumentJson;
  final bool hasAnimatedParentEffects;

  bool get hasEffects =>
      opacityQ16 != 65536 ||
      transform2d != null ||
      rasterEffects != null ||
      hasAnimatedParentEffects;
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
    if (contribution.automation != null) 'automation': contribution.automation,
    'timeMap': {'kind': 'linear', 'rate': contribution.effectiveRate.toJson()},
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

Map<String, Map<String, dynamic>> _assetsById(Map<String, dynamic> d) {
  final out = <String, Map<String, dynamic>>{};
  for (final raw in (d['assets'] as List?) ?? const []) {
    if (raw is Map && raw['id'] is String) {
      out[raw['id'] as String] = Map<String, dynamic>.from(raw);
    }
  }
  return out;
}

({Map<String, dynamic> doc, Map<String, dynamic> sequence, bool fromSnapshot})
_resolveChildSequence(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> seqById, {
  Map<String, List<int>>? snapshotBytes,
  Map<String, Map<String, dynamic>>? snapshotCache,
}) {
  final clipId = clip['id'] as String? ?? '';
  final source = clip['source'] as Map;
  final seqId = source['id'] as String;
  final pinnedVersion = source['version'] as String?;
  final child = seqById[seqId];
  if (child != null &&
      pinnedVersion != null &&
      child['version'] == pinnedVersion) {
    return (doc: d, sequence: child, fromSnapshot: false);
  }
  if (snapshotBytes == null) {
    if (child == null) {
      throw StudioException('REF_NOT_FOUND', seqId);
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

  final refs = [
    for (final r in (d['retainedSources'] as List?) ?? const [])
      if (r is Map &&
          r['kind'] == 'sequence' &&
          r['id'] == seqId &&
          r['version'] == pinnedVersion)
        r,
  ];
  if (refs.length != 1) {
    throw const StudioException('SOURCE_VERSION_MISSING');
  }
  final hash = refs.single['definitionBlobHash'] as String;
  var snapJson = snapshotCache?[hash];
  if (snapJson == null) {
    final data = snapshotBytes[hash];
    if (data == null) {
      throw const StudioException('RESOURCE_BYTES_MISSING');
    }
    if (data.length > 1024 * 1024) {
      throw const StudioException('RETAINED_CLOSURE_LIMIT');
    }
    if (rawBytesHash(data) != hash) {
      throw const StudioException('BLOB_HASH_MISMATCH');
    }
    final Object? value;
    try {
      value = readStrictJson(data, maxBytes: 1024 * 1024);
    } on StudioException {
      throw const StudioException('RETAINED_SNAPSHOT_INVALID');
    } on FormatException {
      throw const StudioException('RETAINED_SNAPSHOT_INVALID');
    }
    if (value is! Map<String, dynamic>) {
      throw const StudioException('RETAINED_SNAPSHOT_INVALID');
    }
    final ProjectDocument snapshot;
    try {
      snapshot = ProjectDocument.fromJson(value);
    } on StudioException {
      throw const StudioException('RETAINED_SNAPSHOT_INVALID');
    }
    final outerNs = d['namespace'];
    final outerProjectId = d['projectId'];
    final snapNs = snapshot.namespace;
    final nsMatches = outerNs is Map &&
        snapNs.appId == outerNs['appId'] &&
        snapNs.tenantId == outerNs['tenantId'] &&
        snapNs.workspaceId == outerNs['workspaceId'];
    if (!nsMatches || snapshot.projectId != outerProjectId) {
      throw const StudioException('RETAINED_ORIGIN_MISMATCH');
    }
    snapJson = snapshot.toJson();
    if (snapshotCache != null) {
      snapshotCache[hash] = snapJson;
    }
  }
  final historical = [
    for (final s in (snapJson['sequences'] as List?) ?? const [])
      if (s is Map && s['id'] == seqId && s['version'] == pinnedVersion)
        Map<String, dynamic>.from(s),
  ];
  if (historical.length != 1) {
    throw const StudioException('SOURCE_VERSION_MISSING');
  }
  return (doc: snapJson, sequence: historical.single, fromSnapshot: true);
}

void _requireNoNestTransitionsForResolved({
  required Map<String, dynamic> outerDoc,
  required Map<String, dynamic> childDoc,
  required bool fromSnapshot,
  required String nestClipId,
  required String childSequenceId,
  required Set<String> childClipIds,
}) {
  if (!fromSnapshot) {
    _requireNoNestTransitions(
      outerDoc,
      nestClipId: nestClipId,
      childSequenceId: childSequenceId,
      childClipIds: childClipIds,
    );
    return;
  }
  _requireNoNestTransitions(
    outerDoc,
    nestClipId: nestClipId,
    childSequenceId: '',
    childClipIds: const {},
  );
  _requireNoNestTransitions(
    childDoc,
    nestClipId: '',
    childSequenceId: childSequenceId,
    childClipIds: childClipIds,
  );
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
  final rate = d['sequences'][0]['frameRate'];
  final fps = FrameRate(rate['n'], rate['d']);
  var opacityCount = 0;
  var transformCount = 0;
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
    if (type == 'opacity') opacityCount++;
    if (type == 'transform2d') transformCount++;
    if (opacityCount > 1 || transformCount > 1) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_CLIP_EFFECT_UNSUPPORTED',
      );
    }
    List<Map> points = const [];
    if (type == 'opacity') {
      points = validatedOpacityPoints(e, clip);
    } else if (type == 'transform2d' && e['enabled'] != false) {
      points = validatedTransformPoints(e, clip);
    }
    for (final k in points) {
      final t = Q.fromJson(k['localTime']);
      if (fps.quantize(t, Rounding.tiesToEven) != t) {
        throw const StudioException('KEYFRAME_NOT_ON_FRAME');
      }
    }
  }
}

int _opacityQ16ForNestClipAt(
  Map clip,
  Map<String, Map<String, dynamic>> effectsById,
  Q localTime,
) {
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e != null && e['type'] == 'opacity') {
      if (e['enabled'] == false) return 65536;
      final points = validatedOpacityPoints(e, clip);
      final value = opacityValueAt(e, localTime, points: points);
      return (value * 65536.0).round().clamp(0, 65536);
    }
  }
  return 65536;
}

Map<String, double>? _transform2dForNestClipAt(
  Map clip,
  Map<String, Map<String, dynamic>> effectsById,
  Q localTime,
) {
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e != null && e['type'] == 'transform2d') {
      if (e['enabled'] == false) return null;
      final points = validatedTransformPoints(e, clip);
      final p = <String, double>{
        for (final k in identityTransform2d.keys)
          k: transformValueAt(e, k, localTime, points: points),
      };
      validateTransform2d(Map<String, dynamic>.from(p));
      if (identityTransform2d.keys.every(
        (k) => p[k] == identityTransform2d[k],
      )) {
        return null;
      }
      return p;
    }
  }
  return null;
}

bool _clipHasAnimatedVideoNestEffect(
  Map clip,
  Map<String, Map<String, dynamic>> effectsById,
) {
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e != null &&
        (e['type'] == 'opacity' || e['type'] == 'transform2d') &&
        e['enabled'] != false &&
        ((e['keyframes'] as List?) ?? const []).isNotEmpty) {
      return true;
    }
  }
  return false;
}

void _validateAudioNestEffects(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> effectsById, {
  required bool embeddedFromVideo,
  bool allowGainAutomation = false,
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
        if (!allowGainAutomation) {
          throw const StudioException(
            'UNSUPPORTED_EDIT_TECHNIQUE',
            'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
          );
        }
        validatedGainPoints(e, clip);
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
  Map<String, Map<String, dynamic>> effectsById, {
  bool allowGainAutomation = false,
}) {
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
      if (allowGainAutomation) continue;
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

final class _NestedGainLayer {
  _NestedGainLayer({
    required this.clipStart,
    required this.srcStart,
    required this.clipRate,
    required this.ancestorRate,
    required this.staticDb,
    required this.envelopes,
  });

  final Q clipStart;
  final Q srcStart;
  final Q clipRate;

  /// Product of the linear rates of all ancestor nest clips (not this layer).
  final Q ancestorRate;
  final double staticDb;
  final List<List<Map>> envelopes;
}

/// Reads one layer's gain effects. Mirrors [_readStaticGainDbDirect] (additive
/// static gains, disabled gains contribute 0 dB) but, when
/// [allowGainAutomation] is true, collects enabled keyframed gain envelopes
/// (sorted by [validatedGainPoints]; 'parameters.gainDb' is ignored for them).
_NestedGainLayer _readGainLayer(
  Map<String, dynamic> d,
  Map clip,
  Map<String, Map<String, dynamic>> effectsById, {
  required bool allowGainAutomation,
  required Q clipStart,
  required Q srcStart,
  required Q clipRate,
  required Q ancestorRate,
}) {
  final rawCurves = d['_clipAudioGainCurvesByClipId'];
  if (rawCurves is Map && rawCurves[clip['id']] != null) {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
    );
  }
  var staticDb = 0.0;
  final envelopes = <List<Map>>[];
  for (final rawId in (clip['effectIds'] as List?) ?? const []) {
    final e = effectsById[rawId];
    if (e == null || e['type'] != 'gain') continue;
    if (e['enabled'] == false) continue;
    final kfs = (e['keyframes'] as List?) ?? const [];
    if (kfs.isNotEmpty) {
      if (!allowGainAutomation) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
        );
      }
      envelopes.add(validatedGainPoints(e, clip));
      continue;
    }
    final rawVal = e['parameters'] is Map ? e['parameters']['gainDb'] : null;
    if (rawVal is! num || !rawVal.isFinite) {
      throw const StudioException('AUDIO_PARAMETER_RANGE');
    }
    staticDb += rawVal.toDouble();
  }
  return _NestedGainLayer(
    clipStart: clipStart,
    srcStart: srcStart,
    clipRate: clipRate,
    ancestorRate: ancestorRate,
    staticDb: staticDb,
    envelopes: envelopes,
  );
}

/// side: -1 = left limit, 0 = value at t, +1 = right limit.
double _envelopeAtSide(List<Map> keys, Q t, int side) {
  if (side < 0) {
    for (var i = 1; i < keys.length; i++) {
      if (Q.fromJson(keys[i]['localTime']) == t) {
        if (keys[i - 1]['interpolation'] == 'hold') {
          return (keys[i - 1]['value'] as num).toDouble();
        }
        return (keys[i]['value'] as num).toDouble();
      }
    }
  }
  return gainDbAt(const {}, t, points: keys);
}

/// Outgoing interpolation of an envelope on the half-open interval starting
/// at local time t (true when the value stays constant until the next key).
bool _envelopeHoldFrom(List<Map> keys, Q t) {
  if (keys.length < 2) return true;
  if (t < Q.fromJson(keys.first['localTime'])) return true;
  if (t >= Q.fromJson(keys.last['localTime'])) return true;
  for (var i = keys.length - 1; i >= 0; i--) {
    if (Q.fromJson(keys[i]['localTime']) <= t) {
      return keys[i]['interpolation'] == 'hold';
    }
  }
  return true;
}

final class _LayerEval {
  _LayerEval(this.layer, this.segStartInLayerSeq);
  final _NestedGainLayer layer;
  final Q segStartInLayerSeq;

  Q localAt(Q tSeg) =>
      segStartInLayerSeq + tSeg * layer.ancestorRate - layer.clipStart;

  double at(Q tSeg, int side) {
    var v = layer.staticDb;
    final local = localAt(tSeg);
    for (final env in layer.envelopes) {
      v += _envelopeAtSide(env, local, side);
    }
    return v;
  }

  bool holdFrom(Q tSeg) {
    final local = localAt(tSeg);
    for (final env in layer.envelopes) {
      if (!_envelopeHoldFrom(env, local)) return false;
    }
    return true;
  }
}

double _clampGainDb(double v) => v.clamp(-96.0, 12.0).toDouble();

/// Exact IEEE-754 binary rationalization of a finite double.
({BigInt n, BigInt d}) _exactDoubleRational(double x) {
  if (x == 0) return (n: BigInt.zero, d: BigInt.one);
  final data = ByteData(8)..setFloat64(0, x);
  final bits = data.getUint64(0);
  final negative = (bits >> 63) != 0;
  final exp = (bits >> 52) & 0x7ff;
  var mant = bits & 0xfffffffffffff;
  int e;
  if (exp == 0) {
    e = -1074;
  } else {
    mant |= 1 << 52;
    e = exp - 1075;
  }
  var n = BigInt.from(mant);
  var d = BigInt.one;
  if (e >= 0) {
    n <<= e;
  } else {
    d <<= -e;
  }
  final g = n.gcd(d);
  n ~/= g;
  d ~/= g;
  return (n: negative ? -n : n, d: d);
}

/// Returns a Q strictly inside (lo, hi) equal to [exactN]/[exactD] when
/// representable, otherwise the closest representable rational (denominator
/// <= 1e9) that is still strictly inside.
Q _rationalTimeInside(BigInt exactN, BigInt exactD, Q lo, Q hi) {
  if (exactD.isNegative) {
    exactN = -exactN;
    exactD = -exactD;
  }
  final maxDen = BigInt.from(1000000000);
  final minN = -(BigInt.one << 63);
  final maxN = (BigInt.one << 63) - BigInt.one;
  bool inside(BigInt n, BigInt d) => n * lo.d > lo.n * d && n * hi.d < hi.n * d;
  if (exactD <= maxDen &&
      exactN >= minN &&
      exactN <= maxN &&
      inside(exactN, exactD)) {
    return Q(exactN, exactD);
  }
  // Continued-fraction convergents, then semi-convergents.
  final cands = <(BigInt, BigInt)>[];
  var a0n = exactN, a0d = exactD;
  var pm2n = BigInt.zero, pm2d = BigInt.one;
  var pm1n = BigInt.one, pm1d = BigInt.zero;
  while (a0d != BigInt.zero) {
    final a = a0n ~/ a0d;
    final rn = a0n - a * a0d;
    final cn = a * pm1n + pm2n;
    final cd = a * pm1d + pm2d;
    for (var k = 1; k <= a.toInt().clamp(1, 1 << 20); k++) {
      final sn = BigInt.from(k) * pm1n + pm2n;
      final sd = BigInt.from(k) * pm1d + pm2d;
      if (sd > maxDen) break;
      cands.add((sn, sd));
    }
    if (cd <= maxDen) cands.add((cn, cd));
    pm2n = pm1n;
    pm2d = pm1d;
    pm1n = cn;
    pm1d = cd;
    a0n = a0d;
    a0d = rn;
    if (cd > maxDen) break;
  }
  (BigInt, BigInt)? best;
  double bestErr = double.infinity;
  final target = exactN.toDouble() / exactD.toDouble();
  for (final (n, d) in cands) {
    if (d <= BigInt.zero || d > maxDen || n < minN || n > maxN) continue;
    if (!inside(n, d)) continue;
    final err = (n.toDouble() / d.toDouble() - target).abs();
    if (err < bestErr) {
      bestErr = err;
      best = (n, d);
    }
  }
  if (best != null) return Q(best.$1, best.$2);
  // Last resort: midpoint of (lo, hi).
  final mid = Q(lo.n * hi.d + hi.n * lo.d, BigInt.two * lo.d * hi.d);
  return mid;
}

({double gainDb, Map<String, dynamic>? automation})
_composeNestedGainAutomation(
  List<_NestedGainLayer> layers,
  Q leafRootStart,
  Q rootDur,
) {
  var totalStatic = 0.0;
  var automated = false;
  for (final l in layers) {
    totalStatic += l.staticDb;
    if (l.envelopes.isNotEmpty) automated = true;
  }
  if (!automated) {
    return (gainDb: _clampGainDb(totalStatic), automation: null);
  }

  // Per-layer segment origin, forward from the root.
  final evals = <_LayerEval>[];
  var segStart = leafRootStart;
  for (final l in layers) {
    evals.add(_LayerEval(l, segStart));
    segStart = l.srcStart + (segStart - l.clipStart) * l.clipRate;
  }

  double s(Q t, int side) {
    var v = 0.0;
    for (final e in evals) {
      v += e.at(t, side);
    }
    return v;
  }

  bool allHold(Q t) => evals.every((e) => e.holdFrom(t));

  final zero = Q.of(0);
  final breaks = <Q>{zero, rootDur};
  for (final e in evals) {
    for (final env in e.layer.envelopes) {
      for (final k in env) {
        final local = Q.fromJson(k['localTime']);
        final tSeg =
            (e.layer.clipStart + local - e.segStartInLayerSeq) /
            e.layer.ancestorRate;
        if (tSeg > zero && tSeg < rootDur) breaks.add(tSeg);
      }
    }
  }
  final ts = breaks.toList()..sort();

  final out = <(Q, double, String)>[];
  final rate48 = BigInt.from(48000);

  for (var i = 0; i + 1 < ts.length; i++) {
    final ti = ts[i], tj = ts[i + 1];
    final y0 = s(ti, 1);
    final y1 = s(tj, -1);
    final hold = allHold(ti);

    final cuts = <Q>[ti];
    if (!hold && y0 != y1) {
      final crosses = <Q>[];
      for (final limit in const [-96.0, 12.0]) {
        final between =
            (limit > y0 && limit < y1) || (limit < y0 && limit > y1);
        if (!between) continue;
        final a = _exactDoubleRational(limit - y0);
        final b = _exactDoubleRational(y1 - y0);
        // rQ = a/b
        final rn = a.n * b.d;
        final rd = a.d * b.n;
        // tCross = ti + (tj - ti) * rQ
        final span = tj - ti;
        final cn = ti.n * span.d * rd + ti.d * span.n * rn;
        final cd = ti.d * span.d * rd;
        crosses.add(_rationalTimeInside(cn, cd, ti, tj));
      }
      crosses.sort();
      for (final c in crosses) {
        if (c > cuts.last && c < tj) cuts.add(c);
      }
    }
    cuts.add(tj);

    for (var j = 0; j + 1 < cuts.length; j++) {
      final a = cuts[j], b = cuts[j + 1];
      final va = _clampGainDb(s(a, 1));
      final vb = _clampGainDb(s(b, -1));
      final vRight = _clampGainDb(s(b, 0));
      if (va == vb || hold) {
        out.add((a, va, 'hold'));
      } else if (vb == vRight) {
        out.add((a, va, 'linear'));
      } else {
        final absB = leafRootStart + b;
        final ceilSample = sampleIndex(absB, 48000, Rounding.ceil);
        final tLast = Q(ceilSample - BigInt.one, rate48) - leafRootStart;
        if (a < tLast && tLast < b) {
          out.add((a, va, 'linear'));
          out.add((tLast, _clampGainDb(s(tLast, 0)), 'hold'));
        } else {
          out.add((a, va, 'hold'));
        }
      }
    }
  }
  out.add((rootDur, _clampGainDb(s(rootDur, 0)), 'hold'));

  for (var i = 0; i < out.length; i++) {
    if (i > 0 && out[i].$1 <= out[i - 1].$1) {
      throw const StudioException('GAIN_TIME_ORDER');
    }
    final db = out[i].$2;
    if (!db.isFinite || db < -96.0 || db > 12.0) {
      throw const StudioException('AUDIO_PARAMETER_RANGE');
    }
  }
  return (
    gainDb: 0.0,
    automation: {
      'points': [
        for (final p in out)
          {'time': p.$1.toJson(), 'db': p.$2, 'interpolation': p.$3},
      ],
    },
  );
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
  Map<String, List<int>>? snapshotBytes,
}) {
  final rootSeqById = _sequencesById(d);
  final rootEffectsById = _effectsById(d);
  final rootId =
      (d['rootSequenceId'] as String?) ??
      ((d['sequences'] as List).first as Map)['id'] as String;
  final snapshotCache = <String, Map<String, dynamic>>{};

  void walkNestClip(
    Map<String, dynamic> curDoc,
    Map<String, Map<String, dynamic>> curSeqById,
    Map<String, Map<String, dynamic>> curEffectsById,
    Map<String, Map> curAssetsById,
    Map nestClip,
    int depth,
    Set<String> visiting,
  ) {
    if (depth > NestResolver.maxDepth) {
      throw StudioException(nestDepth, nestClip['source']['id'] as String);
    }
    final resolved = _resolveChildSequence(
      curDoc,
      nestClip,
      curSeqById,
      snapshotBytes: snapshotBytes,
      snapshotCache: snapshotCache,
    );
    final childDoc = resolved.doc;
    final childSeq = resolved.sequence;
    final fromSnapshot = resolved.fromSnapshot;
    final childSeqId = childSeq['id'] as String;
    if (visiting.contains(childSeqId)) {
      throw StudioException(nestCycle, childSeqId);
    }
    final childClipIds = _allClipIdsInSequence(childSeq);
    _requireNoNestTransitionsForResolved(
      outerDoc: curDoc,
      childDoc: childDoc,
      fromSnapshot: fromSnapshot,
      nestClipId: nestClip['id'] as String,
      childSequenceId: childSeqId,
      childClipIds: childClipIds,
    );
    _validateVideoNestEffects(curDoc, nestClip, curEffectsById);
    if (speedCurveMapForClip(curDoc, nestClip) == null) {
      RetimeMap.fromClipTimeMap(nestClip);
    }

    final nextSeqById = fromSnapshot ? _sequencesById(childDoc) : curSeqById;
    final nextEffectsById =
        fromSnapshot ? _effectsById(childDoc) : curEffectsById;
    final nextAssetsById = fromSnapshot
        ? <String, Map>{
            for (final entry in _assetsById(childDoc).entries)
              entry.key: entry.value,
          }
        : curAssetsById;
    final nextVisiting = <String>{...visiting, childSeqId};
    for (final rawTrack in (childSeq['tracks'] as List?) ?? const []) {
      if (rawTrack is! Map || rawTrack['kind'] != 'video') continue;
      for (final rawItem in (rawTrack['items'] as List?) ?? const []) {
        if (rawItem is! Map) continue;
        if (rawItem['enabled'] == false || rawItem['source'] == null) continue;
        final src = rawItem['source'] as Map;
        if (src['kind'] == 'sequence') {
          walkNestClip(
            childDoc,
            nextSeqById,
            nextEffectsById,
            nextAssetsById,
            rawItem,
            depth + 1,
            nextVisiting,
          );
        } else {
          final asset = nextAssetsById[src['id']];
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
          if (speedCurveMapForClip(childDoc, rawItem) == null) {
            RetimeMap.fromClipTimeMap(rawItem);
          }
        }
      }
    }
  }

  walkNestClip(d, rootSeqById, rootEffectsById, assetsById, clip, 2, {rootId});
}

List<Map<String, dynamic>> _visibleVideoTracksSorted(Map<String, dynamic> seq) {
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
  Map<String, List<int>>? snapshotBytes,
  bool allowOffscreenGroupOpacity = false,
}) {
  final rootSeqById = _sequencesById(d);
  final rootEffectsById = _effectsById(d);
  final rootAssetsById = _assetsById(d);
  final rawSeqs = d['sequences'] as List;
  final rootSeq = Map<String, dynamic>.from(rawSeqs.first as Map);
  final rootId = (d['rootSequenceId'] as String?) ?? (rootSeq['id'] as String);
  final canvas = rootSeq['canvas'] as Map;
  final canvasW = (canvas['width'] as num).toDouble();
  final canvasH = (canvas['height'] as num).toDouble();
  final snapshotCache = <String, Map<String, dynamic>>{};

  List<ResolvedNestedVideoLayer> resolveClip(
    Map<String, dynamic> curDoc,
    Map<String, Map<String, dynamic>> curSeqById,
    Map<String, Map<String, dynamic>> curEffectsById,
    Map<String, Map<String, dynamic>> curAssetsById,
    Map<String, dynamic>? activeSnapshotDoc,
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
      final asset = curAssetsById[assetId];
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
              clipSourceOffsetAt(clip, localTime, project: curDoc),
          leafClipId: clipId,
          leafLocalTime: localTime,
          pathClipIds: pathIds,
          opacityQ16: clipOpacityQ16(curDoc, clip, localTime),
          transform2d: clipTransform2d(curDoc, clip, localTime),
          rasterEffects: clipRasterEffects(curDoc, clip, localTime),
          isStillImage: asset != null && asset['kind'] == 'image',
          sourceDocumentJson: activeSnapshotDoc,
        ),
      ];
    }

    if (depth > NestResolver.maxDepth) {
      throw StudioException(nestDepth, source['id'] as String);
    }
    final resolved = _resolveChildSequence(
      curDoc,
      clip,
      curSeqById,
      snapshotBytes: snapshotBytes,
      snapshotCache: snapshotCache,
    );
    final childDoc = resolved.doc;
    final childSeq = resolved.sequence;
    final fromSnapshot = resolved.fromSnapshot;
    final childSeqId = childSeq['id'] as String;
    if (visiting.contains(childSeqId)) {
      throw StudioException(nestCycle, childSeqId);
    }
    final childClipIds = _allClipIdsInSequence(childSeq);
    _requireNoNestTransitionsForResolved(
      outerDoc: curDoc,
      childDoc: childDoc,
      fromSnapshot: fromSnapshot,
      nestClipId: clipId,
      childSequenceId: childSeqId,
      childClipIds: childClipIds,
    );
    _validateVideoNestEffects(curDoc, clip, curEffectsById);

    final parentOpacityQ16 = _opacityQ16ForNestClipAt(
      clip,
      curEffectsById,
      localTime,
    );
    final parentTransform2d = _transform2dForNestClipAt(
      clip,
      curEffectsById,
      localTime,
    );

    final childSnapshotDoc = fromSnapshot ? childDoc : activeSnapshotDoc;
    final nextSeqById = fromSnapshot ? _sequencesById(childDoc) : curSeqById;
    final nextEffectsById = fromSnapshot
        ? _effectsById(childDoc)
        : curEffectsById;
    final nextAssetsById = fromSnapshot ? _assetsById(childDoc) : curAssetsById;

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
            sourceDocumentJson: childSnapshotDoc,
          ),
        );
      }
    }

    final childTime =
        Q.fromJson(
          Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
        ) +
        clipSourceOffsetAt(clip, localTime, project: curDoc);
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
              childDoc,
              nextSeqById,
              nextEffectsById,
              nextAssetsById,
              childSnapshotDoc,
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

    final useOffscreenGroup =
        parentOpacityQ16 < 65536 && subLayers.length > 1;
    if (useOffscreenGroup && !allowOffscreenGroupOpacity) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED',
      );
    }
    final effectiveParentOpacityQ16 =
        useOffscreenGroup ? 65536 : parentOpacityQ16;
    final addedGroup = useOffscreenGroup
        ? NestedOpacityGroup(
            groupKey: pathIds.join('/'),
            clipId: clipId,
            opacityQ16: parentOpacityQ16,
          )
        : null;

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
          opacityQ16:
              ((effectiveParentOpacityQ16 * layer.opacityQ16) + 32768) >> 16,
          transform2d: composeTransform2d(
            parentTransform2d,
            layer.transform2d,
            canvasWidth: canvasW,
            canvasHeight: canvasH,
          ),
          rasterEffects: layer.rasterEffects,
          isStillImage: layer.isStillImage,
          groupStack: addedGroup != null
              ? [addedGroup, ...layer.groupStack]
              : layer.groupStack,
          sourceDocumentJson: layer.sourceDocumentJson,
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
          d,
          rootSeqById,
          rootEffectsById,
          rootAssetsById,
          null,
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
  Map<String, List<int>>? snapshotBytes,
  bool allowGainAutomation = false,
}) {
  final sequences = d['sequences'] as List?;
  if (sequences == null || sequences.isEmpty) {
    return const [];
  }
  final rootSeq = Map<String, dynamic>.from(sequences.first as Map);
  final rootId = (d['rootSequenceId'] as String?) ?? (rootSeq['id'] as String);
  final masterBusId = rootSeq['masterBusId'] as String? ?? 'master';
  final rootSeqById = _sequencesById(d);
  final rootEffectsById = _effectsById(d);
  final snapshotCache = <String, Map<String, dynamic>>{};

  final rootContributions = collectProgramAudioContributions(
    sequence: rootSeq,
    includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
  );
  final out = <ResolvedNestedAudioContribution>[];

  void walkChild({
    required Map<String, dynamic> curDoc,
    required Map<String, Map<String, dynamic>> curSeqById,
    required Map<String, Map<String, dynamic>> curEffectsById,
    required Map<String, dynamic>? activeSnapshotDoc,
    required Map<String, dynamic> childSeq,
    required String rootTrackId,
    required String busId,
    required bool embeddedFromVideo,
    required Q parentRootStart,
    required Q windowStartInSeq,
    required Q windowEndInSeq,
    required Q parentRate,
    required double parentGainSum,
    required List<_NestedGainLayer> parentLayers,
    required List<String> parentPathClipIds,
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

      final cRate = _requireLinearAudioRate(curDoc, clip);
      final cGain = _readStaticGainDbDirect(
        curDoc,
        clip,
        curEffectsById,
        allowGainAutomation: allowGainAutomation,
      );
      final newRootStart =
          parentRootStart + (ovStart - windowStartInSeq) / parentRate;
      final newRootDuration = (ovEnd - ovStart) / parentRate;
      final cSrcStart = Q.fromJson(
        Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
      );
      final cSrcDur = Q.fromJson(
        Map<String, dynamic>.from(clip['sourceRange']['duration'] as Map),
      );
      final cLayer = _readGainLayer(
        curDoc,
        clip,
        curEffectsById,
        allowGainAutomation: allowGainAutomation,
        clipStart: cStart,
        srcStart: cSrcStart,
        clipRate: cRate,
        ancestorRate: parentRate,
      );
      final layers = [...parentLayers, cLayer];

      if (source['kind'] == 'sequence') {
        if (depth + 1 > NestResolver.maxDepth) {
          throw StudioException(nestDepth, source['id'] as String);
        }
        final resolved = _resolveChildSequence(
          curDoc,
          clip,
          curSeqById,
          snapshotBytes: snapshotBytes,
          snapshotCache: snapshotCache,
        );
        final nextDoc = resolved.doc;
        final nextSeq = resolved.sequence;
        final fromSnapshot = resolved.fromSnapshot;
        final nextSeqId = nextSeq['id'] as String;
        if (visiting.contains(nextSeqId)) {
          throw StudioException(nestCycle, nextSeqId);
        }
        _requireNoNestTransitionsForResolved(
          outerDoc: curDoc,
          childDoc: nextDoc,
          fromSnapshot: fromSnapshot,
          nestClipId: clip['id'] as String,
          childSequenceId: nextSeqId,
          childClipIds: _allClipIdsInSequence(nextSeq),
        );
        _validateAudioNestEffects(
          curDoc,
          clip,
          curEffectsById,
          embeddedFromVideo: embeddedFromVideo,
          allowGainAutomation: allowGainAutomation,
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
          curDoc: nextDoc,
          curSeqById: fromSnapshot ? _sequencesById(nextDoc) : curSeqById,
          curEffectsById: fromSnapshot ? _effectsById(nextDoc) : curEffectsById,
          activeSnapshotDoc: fromSnapshot ? nextDoc : activeSnapshotDoc,
          childSeq: nextSeq,
          rootTrackId: rootTrackId,
          busId: busId,
          embeddedFromVideo: embeddedFromVideo,
          parentRootStart: newRootStart,
          windowStartInSeq: nextWinStart,
          windowEndInSeq: nextWinEnd,
          parentRate: parentRate * cRate,
          parentGainSum: parentGainSum + cGain,
          parentLayers: layers,
          parentPathClipIds: [...parentPathClipIds, clip['id'] as String],
          depth: depth + 1,
          visiting: {...visiting, nextSeqId},
        );
      } else {
        final leafSrcStart = cSrcStart + (ovStart - cStart) * cRate;
        final leafSrcDur = (ovEnd - ovStart) * cRate;
        final composed = _composeNestedGainAutomation(
          layers,
          newRootStart,
          newRootDuration,
        );
        final totalGain = composed.automation == null
            ? (parentGainSum + cGain).clamp(-96.0, 12.0).toDouble()
            : composed.gainDb;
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
            sourceDocumentJson: activeSnapshotDoc,
            automation: composed.automation,
            pathClipIds: [...parentPathClipIds, clip['id'] as String],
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
          sourceDocumentJson: null,
          pathClipIds: [clip['id'] as String],
        ),
      );
      continue;
    }

    final resolved = _resolveChildSequence(
      d,
      clip,
      rootSeqById,
      snapshotBytes: snapshotBytes,
      snapshotCache: snapshotCache,
    );
    final childDoc = resolved.doc;
    final childSeq = resolved.sequence;
    final fromSnapshot = resolved.fromSnapshot;
    final childSeqId = childSeq['id'] as String;
    if (childSeqId == rootId) {
      throw StudioException(nestCycle, childSeqId);
    }
    _requireNoNestTransitionsForResolved(
      outerDoc: d,
      childDoc: childDoc,
      fromSnapshot: fromSnapshot,
      nestClipId: clip['id'] as String,
      childSequenceId: childSeqId,
      childClipIds: _allClipIdsInSequence(childSeq),
    );
    _validateAudioNestEffects(
      d,
      clip,
      rootEffectsById,
      embeddedFromVideo: c.embeddedFromVideo,
      allowGainAutomation: allowGainAutomation,
    );
    final parentRate = _requireLinearAudioRate(d, clip);
    final parentGain = _readStaticGainDbDirect(
      d,
      clip,
      rootEffectsById,
      allowGainAutomation: allowGainAutomation,
    );
    final rootLayer = _readGainLayer(
      d,
      clip,
      rootEffectsById,
      allowGainAutomation: allowGainAutomation,
      clipStart: clipStart,
      srcStart: srcStart,
      clipRate: parentRate,
      ancestorRate: Q.of(1),
    );
    final childSeqDur = Q.fromJson(
      Map<String, dynamic>.from(childSeq['duration'] as Map),
    );
    var winEnd = srcStart + clipDur * parentRate;
    if (winEnd > srcStart + srcDur) winEnd = srcStart + srcDur;
    if (winEnd > childSeqDur) winEnd = childSeqDur;
    if (winEnd <= srcStart) continue;

    walkChild(
      curDoc: childDoc,
      curSeqById: fromSnapshot ? _sequencesById(childDoc) : rootSeqById,
      curEffectsById: fromSnapshot ? _effectsById(childDoc) : rootEffectsById,
      activeSnapshotDoc: fromSnapshot ? childDoc : null,
      childSeq: childSeq,
      rootTrackId: rootTrackId,
      busId: busId,
      embeddedFromVideo: c.embeddedFromVideo,
      parentRootStart: clipStart,
      windowStartInSeq: srcStart,
      windowEndInSeq: winEnd,
      parentRate: parentRate,
      parentGainSum: parentGain,
      parentLayers: [rootLayer],
      parentPathClipIds: [clip['id'] as String],
      depth: 2,
      visiting: {rootId, childSeqId},
    );
  }

  return out;
}

List<ResolvedNestedExportLeaf> resolveNestedExportAssetRefs(
  Map<String, dynamic> d, {
  String? onlyNestClipId,
  Map<String, List<int>>? snapshotBytes,
  bool allowGainAutomation = false,
}) {
  final sequences = d['sequences'] as List?;
  if (sequences == null || sequences.isEmpty) return const [];
  final rootSeq = Map<String, dynamic>.from(sequences.first as Map);
  final rootId = (d['rootSequenceId'] as String?) ?? (rootSeq['id'] as String);
  final canvas = rootSeq['canvas'] as Map;
  final canvasW = (canvas['width'] as num).toDouble();
  final canvasH = (canvas['height'] as num).toDouble();
  final rootSeqById = _sequencesById(d);
  final rootEffectsById = _effectsById(d);
  final rootAssetsById = _assetsById(d);
  final snapshotCache = <String, Map<String, dynamic>>{};

  final out = <ResolvedNestedExportLeaf>[];
  final seen = <String>{};

  void walkNestClip({
    required Map<String, dynamic> curDoc,
    required Map<String, Map<String, dynamic>> curSeqById,
    required Map<String, Map<String, dynamic>> curEffectsById,
    required Map<String, Map<String, dynamic>> curAssetsById,
    required Map<String, dynamic>? activeSnapshotDoc,
    required Map<String, dynamic> clip,
    required bool isVideoTrack,
    required int parentOpacityQ16,
    required Map<String, double>? parentTransform2d,
    required bool parentHasAnimatedEffects,
    required int depth,
    required Set<String> visiting,
  }) {
    if (depth > NestResolver.maxDepth) {
      throw StudioException(nestDepth, clip['source']['id'] as String);
    }
    final resolved = _resolveChildSequence(
      curDoc,
      clip,
      curSeqById,
      snapshotBytes: snapshotBytes,
      snapshotCache: snapshotCache,
    );
    final childDoc = resolved.doc;
    final childSeq = resolved.sequence;
    final fromSnapshot = resolved.fromSnapshot;
    final childSeqId = childSeq['id'] as String;
    if (visiting.contains(childSeqId)) {
      throw StudioException(nestCycle, childSeqId);
    }
    _requireNoNestTransitionsForResolved(
      outerDoc: curDoc,
      childDoc: childDoc,
      fromSnapshot: fromSnapshot,
      nestClipId: clip['id'] as String,
      childSequenceId: childSeqId,
      childClipIds: _allClipIdsInSequence(childSeq),
    );

    var composedOpacity = parentOpacityQ16;
    Map<String, double>? composedTransform = parentTransform2d;
    if (isVideoTrack) {
      _validateVideoNestEffects(curDoc, clip, curEffectsById);
      final clipOpacity = _opacityQ16ForNestClipAt(
        clip,
        curEffectsById,
        Q.of(0),
      );
      final clipTransform = _transform2dForNestClipAt(
        clip,
        curEffectsById,
        Q.of(0),
      );
      composedOpacity = ((parentOpacityQ16 * clipOpacity) + 32768) >> 16;
      composedTransform = composeTransform2d(
        parentTransform2d,
        clipTransform,
        canvasWidth: canvasW,
        canvasHeight: canvasH,
      );
    } else {
      _validateAudioNestEffects(
        curDoc,
        clip,
        curEffectsById,
        embeddedFromVideo: false,
        allowGainAutomation: allowGainAutomation,
      );
    }

    final nextHasAnimated =
        parentHasAnimatedEffects ||
        (isVideoTrack && _clipHasAnimatedVideoNestEffect(clip, curEffectsById));

    final childSnapshotDoc = fromSnapshot ? childDoc : activeSnapshotDoc;
    final nextSeqById = fromSnapshot ? _sequencesById(childDoc) : curSeqById;
    final nextEffectsById = fromSnapshot
        ? _effectsById(childDoc)
        : curEffectsById;
    final nextAssetsById = fromSnapshot ? _assetsById(childDoc) : curAssetsById;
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
            curDoc: childDoc,
            curSeqById: nextSeqById,
            curEffectsById: nextEffectsById,
            curAssetsById: nextAssetsById,
            activeSnapshotDoc: childSnapshotDoc,
            clip: item,
            isVideoTrack: isVideoTrack,
            parentOpacityQ16: composedOpacity,
            parentTransform2d: composedTransform,
            parentHasAnimatedEffects: nextHasAnimated,
            depth: depth + 1,
            visiting: nextVisiting,
          );
        } else {
          final assetId = src['id'] as String;
          final asset = nextAssetsById[assetId];
          final leafOpacity = isVideoTrack
              ? clipOpacityQ16(childDoc, item)
              : 65536;
          final leafTransform = isVideoTrack
              ? clipTransform2d(childDoc, item)
              : null;
          final leafRaster = isVideoTrack
              ? clipRasterEffects(childDoc, item)
              : null;
          final finalOpacity = ((composedOpacity * leafOpacity) + 32768) >> 16;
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
            nextHasAnimated,
            childSnapshotDoc == null ? '' : identityHashCode(childSnapshotDoc),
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
                sourceDocumentJson: childSnapshotDoc,
                hasAnimatedParentEffects: nextHasAnimated,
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
        curDoc: d,
        curSeqById: rootSeqById,
        curEffectsById: rootEffectsById,
        curAssetsById: rootAssetsById,
        activeSnapshotDoc: null,
        clip: Map<String, dynamic>.from(rawItem),
        isVideoTrack: kind == 'video',
        parentOpacityQ16: 65536,
        parentTransform2d: null,
        parentHasAnimatedEffects: false,
        depth: 2,
        visiting: {rootId},
      );
    }
  }

  return out;
}
