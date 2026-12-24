import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G50 document-layer tests (D1-D5): clip mask own `transform` keyframes
/// (G49 subset) + active same-clip static or G13-animated crop / transform2d /
/// colorBasic effects (non-transition legs).
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const _maskHash =
    'sha256:2222222222222222222222222222222222222222222222222222222222222222';

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

Map<String, dynamic> _base() {
  final candidates = [
    '../../fixtures/project/local-video.json',
    'fixtures/project/local-video.json',
  ];
  final f = candidates.map(File.new).firstWhere((f) => f.existsSync());
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

String _clipId(Map<String, dynamic> d) =>
    d['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

Map _clip(Map<String, dynamic> d) =>
    d['sequences'][0]['tracks'][0]['items'][0] as Map;

Map<String, dynamic> _kf(
  String id,
  int n,
  int d,
  dynamic value, {
  String param = 'transform',
  String interpolation = 'linear',
  dynamic easing,
}) => {
  'id': id,
  'param': param,
  'localTime': {'n': '$n', 'd': d},
  'value': value,
  'interpolation': interpolation,
  'easing': easing,
};

Map<String, dynamic> _maskEffect(
  String clipId, {
  String id = 'g50-mask-1',
  String blobHash = _maskHash,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool invert = false,
  bool enabled = true,
  String pluginVersion = '1.0.0',
  Map<String, dynamic>? extensions,
  List<dynamic>? keyframes,
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': 'clip', 'id': clipId},
  'pluginVersion': pluginVersion,
  'enabled': enabled,
  'keyframes': keyframes ?? <dynamic>[],
  'extensions': extensions ?? <String, dynamic>{},
  'type': 'mask',
  'parameters': {
    'blobHash': blobHash,
    'transform': transform,
    'invert': invert,
  },
};

Map<String, dynamic> _withMask(
  Map<String, dynamic> d, {
  String role = 'mask',
  bool attach = true,
  bool addBlob = true,
  Map<String, dynamic>? effect,
}) {
  final clipId = _clipId(d);
  final e = effect ?? _maskEffect(clipId);
  if (addBlob) {
    (d['blobs'] as List).add({
      'hash': e['parameters']['blobHash'],
      'bytes': '100',
      'mime': 'image/png',
      'packagePath': role == 'original'
          ? 'originals/${(e['parameters']['blobHash'] as String).substring(7)}'
          : 'assets/g50-mask.png',
      'role': role,
    });
  }
  (d['effects'] as List).add(e);
  if (attach) (_clip(d)['effectIds'] as List).add(e['id']);
  return d;
}

void _addClipEffect(
  Map<String, dynamic> d, {
  required String id,
  required String type,
  required Map<String, dynamic> parameters,
  bool enabled = true,
  List<dynamic>? keyframes,
}) {
  final cid = _clipId(d);
  (d['effects'] as List).add({
    'id': id,
    'version': '1',
    'owner': {'kind': 'clip', 'id': cid},
    'pluginVersion': '1.0.0',
    'enabled': enabled,
    'keyframes': keyframes ?? <dynamic>[],
    'extensions': <String, dynamic>{},
    'type': type,
    'parameters': parameters,
  });
  (_clip(d)['effectIds'] as List).add(id);
}

void main() {
  group('PEC G50 document layer (D1-D5): clip mask transform keyframes + same-clip effects', () {
    test('D1: admits mask transform keyframes + non-identity static crop; G49 query still refuses', () {
      final d = _base();
      final cid = _clipId(d);
      _withMask(
        d,
        effect: _maskEffect(
          cid,
          keyframes: [
            _kf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
            _kf('k1', 1, 1, [1, 0, 0, 1, 12, 0]),
          ],
        ),
      );
      _addClipEffect(
        d,
        id: 'g50-crop-1',
        type: 'crop',
        parameters: {...identityCrop, 'left': 0.1},
      );

      final spec = clipMaskTransformKeyframesWithEffectsSpec(d, cid);
      expect(spec, isNotNull);
      expect(spec!.blobHash, _maskHash);
      expect(spec.invert, isFalse);
      expect(spec.keyframes.length, 2);
      expect(isSkippableClipMask(d, _clip(d), (d['effects'] as List).first as Map), isTrue);
      expect(() => admittedClipEffects(d, _clip(d)), returnsNormally);
      // G49 query remains unchanged and still refuses active same-clip effects.
      expect(
        () => clipMaskTransformKeyframesSpec(d, cid),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });

    test('D2: admits animated transform2d & colorBasic keyframes (hold/linear); returns null when same-clip effects are identity & static', () {
      // Animated transform2d (hold) + colorBasic (linear)
      final dAnim = _base();
      final cidAnim = _clipId(dAnim);
      _withMask(
        dAnim,
        effect: _maskEffect(
          cidAnim,
          invert: true,
          keyframes: [
            _kf('mk0', 0, 1, [1, 0, 0, 1, 0, 0], interpolation: 'hold'),
            _kf('mk1', 1, 1, [1, 0, 0, 1, 8, 4], interpolation: 'linear'),
          ],
        ),
      );
      _addClipEffect(
        dAnim,
        id: 'g50-tf-1',
        type: 'transform2d',
        parameters: Map<String, dynamic>.from(identityTransform2d),
        keyframes: [
          _kf('tk0', 0, 1, 0.0, param: 'translateX', interpolation: 'hold'),
          _kf('tk1', 1, 1, 10.0, param: 'translateX', interpolation: 'linear'),
        ],
      );
      _addClipEffect(
        dAnim,
        id: 'g50-col-1',
        type: 'colorBasic',
        parameters: Map<String, dynamic>.from(identityColorBasic),
        keyframes: [
          _kf('ck0', 0, 1, 0.0, param: 'exposureStops', interpolation: 'linear'),
          _kf('ck1', 1, 1, 0.2, param: 'exposureStops', interpolation: 'linear'),
        ],
      );

      final specAnim = clipMaskTransformKeyframesWithEffectsSpec(dAnim, cidAnim);
      expect(specAnim, isNotNull);
      expect(specAnim!.invert, isTrue);
      expect(isSkippableClipMask(dAnim, _clip(dAnim), (dAnim['effects'] as List).first as Map), isTrue);
      expect(() => admittedClipEffects(dAnim, _clip(dAnim)), returnsNormally);

      // Identity & static same-clip effects -> G50 query returns null (G49 handles it)
      final dStaticId = _base();
      final cidId = _clipId(dStaticId);
      _withMask(
        dStaticId,
        effect: _maskEffect(
          cidId,
          keyframes: [
            _kf('mk0', 0, 1, [1, 0, 0, 1, 0, 0]),
            _kf('mk1', 1, 1, [1, 0, 0, 1, 8, 0]),
          ],
        ),
      );
      _addClipEffect(
        dStaticId,
        id: 'g50-crop-id',
        type: 'crop',
        parameters: Map<String, dynamic>.from(identityCrop),
      );
      expect(clipMaskTransformKeyframesWithEffectsSpec(dStaticId, cidId), isNull);
      expect(clipMaskTransformKeyframesSpec(dStaticId, cidId), isNotNull);
    });

    test('D3: clipMaskTransformAt evaluation matches G49 (endpoint hold, linear midpoint, exact keyframe)', () {
      final d = _base();
      final cid = _clipId(d);
      _withMask(
        d,
        effect: _maskEffect(
          cid,
          keyframes: [
            _kf('k0', 1, 6, [1, 0, 0, 1, 0, 0], interpolation: 'linear'),
            _kf('k1', 1, 2, [1, 0, 0, 1, 12, 6], interpolation: 'hold'),
            _kf('k2', 5, 6, [1, 0, 0, 1, 24, 0], interpolation: 'linear'),
          ],
        ),
      );
      _addClipEffect(
        d,
        id: 'g50-crop-1',
        type: 'crop',
        parameters: {...identityCrop, 'right': 0.9},
      );

      final spec = clipMaskTransformKeyframesWithEffectsSpec(d, cid)!;
      // Before first keyframe -> hold first
      expect(clipMaskTransformAt(spec, Q.of(0)), [1.0, 0.0, 0.0, 1.0, 0.0, 0.0]);
      // Linear midpoint between 1/6 and 1/2 is 1/3 -> (6, 3)
      expect(
        clipMaskTransformAt(spec, Q(BigInt.from(1), BigInt.from(3))),
        [1.0, 0.0, 0.0, 1.0, 6.0, 3.0],
      );
      // Exact keyframe at 1/2
      expect(
        clipMaskTransformAt(spec, Q(BigInt.from(1), BigInt.from(2))),
        [1.0, 0.0, 0.0, 1.0, 12.0, 6.0],
      );
      // Hold segment [1/2, 5/6)
      expect(
        clipMaskTransformAt(spec, Q(BigInt.from(2), BigInt.from(3))),
        [1.0, 0.0, 0.0, 1.0, 12.0, 6.0],
      );
      // After last keyframe -> hold last
      expect(clipMaskTransformAt(spec, Q.of(1)), [1.0, 0.0, 0.0, 1.0, 24.0, 0.0]);
    });

    test('D4: refuses invert/blobHash kf, mixed param, non-6 value, singular kf/mid-frame, double mask', () {
      Map<String, dynamic> withCrop(Map<String, dynamic> d) {
        _addClipEffect(
          d,
          id: 'g50-crop',
          type: 'crop',
          parameters: {...identityCrop, 'left': 0.1},
        );
        return d;
      }

      // invert keyframe
      final dInv = withCrop(_base());
      _withMask(
        dInv,
        effect: _maskEffect(_clipId(dInv), keyframes: [_kf('k0', 0, 1, true, param: 'invert')]),
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dInv, _clipId(dInv)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // blobHash keyframe
      final dBlob = withCrop(_base());
      _withMask(
        dBlob,
        effect: _maskEffect(_clipId(dBlob), keyframes: [_kf('k0', 0, 1, _maskHash, param: 'blobHash')]),
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dBlob, _clipId(dBlob)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // mixed param
      final dMix = withCrop(_base());
      _withMask(
        dMix,
        effect: _maskEffect(
          _clipId(dMix),
          keyframes: [
            _kf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
            _kf('k1', 1, 2, true, param: 'invert'),
          ],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dMix, _clipId(dMix)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // non-6-element value
      final dLen = withCrop(_base());
      _withMask(
        dLen,
        effect: _maskEffect(_clipId(dLen), keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1])]),
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dLen, _clipId(dLen)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // singular keyframe
      final dSingKf = withCrop(_base());
      _withMask(
        dSingKf,
        effect: _maskEffect(_clipId(dSingKf), keyframes: [_kf('k0', 0, 1, [0, 0, 0, 0, 0, 0])]),
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dSingKf, _clipId(dSingKf)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // singular intermediate delivery frame: [1,0,0,1,0,0] -> [-1,0,0,-1,0,0] hits 0 at midpoint
      final dSingMid = withCrop(_base());
      _withMask(
        dSingMid,
        effect: _maskEffect(
          _clipId(dSingMid),
          keyframes: [
            _kf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
            _kf('k1', 1, 1, [-1, 0, 0, -1, 0, 0]),
          ],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dSingMid, _clipId(dSingMid)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // double mask
      final d2m = withCrop(_base());
      final cid2m = _clipId(d2m);
      _withMask(
        d2m,
        effect: _maskEffect(cid2m, id: 'm1', keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1, 2, 0])]),
      );
      _withMask(
        d2m,
        addBlob: false,
        effect: _maskEffect(cid2m, id: 'm2', keyframes: [_kf('k1', 0, 1, [1, 0, 0, 1, 4, 0])]),
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(d2m, cid2m),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });

    test('D5: invalid same-clip effect keyframes preserve G13 error codes; missing blob & role mismatch preserved', () {
      // Same-clip effect keyframe out of range -> KEYFRAME_OUT_OF_RANGE
      final dOor = _base();
      _withMask(
        dOor,
        effect: _maskEffect(
          _clipId(dOor),
          keyframes: [_kf('mk0', 0, 1, [1, 0, 0, 1, 4, 0])],
        ),
      );
      _addClipEffect(
        dOor,
        id: 'g50-crop-oor',
        type: 'crop',
        parameters: Map<String, dynamic>.from(identityCrop),
        keyframes: [_kf('ck0', 100, 1, 0.2, param: 'left')],
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dOor, _clipId(dOor)),
        _code('KEYFRAME_OUT_OF_RANGE'),
      );

      // Same-clip transform2d duplicate keyframe -> DUPLICATE_KEYFRAME
      final dDup = _base();
      _withMask(
        dDup,
        effect: _maskEffect(
          _clipId(dDup),
          keyframes: [_kf('mk0', 0, 1, [1, 0, 0, 1, 4, 0])],
        ),
      );
      _addClipEffect(
        dDup,
        id: 'g50-tf-dup',
        type: 'transform2d',
        parameters: Map<String, dynamic>.from(identityTransform2d),
        keyframes: [
          _kf('tk0', 0, 1, 5.0, param: 'translateX'),
          _kf('tk1', 0, 1, 10.0, param: 'translateX'),
        ],
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dDup, _clipId(dDup)),
        _code('DUPLICATE_KEYFRAME'),
      );

      // Same-clip effect non-null easing -> UNSUPPORTED_EDIT_TECHNIQUE
      final dEase = _base();
      _withMask(
        dEase,
        effect: _maskEffect(
          _clipId(dEase),
          keyframes: [_kf('mk0', 0, 1, [1, 0, 0, 1, 4, 0])],
        ),
      );
      _addClipEffect(
        dEase,
        id: 'g50-col-ease',
        type: 'colorBasic',
        parameters: Map<String, dynamic>.from(identityColorBasic),
        keyframes: [
          _kf('ck0', 0, 1, 0.1, param: 'exposureStops', easing: {'type': 'cubic'}),
        ],
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dEase, _clipId(dEase)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Missing blob -> REF_NOT_FOUND
      final dMiss = _base();
      _withMask(
        dMiss,
        addBlob: false,
        effect: _maskEffect(
          _clipId(dMiss),
          keyframes: [_kf('mk0', 0, 1, [1, 0, 0, 1, 4, 0])],
        ),
      );
      _addClipEffect(
        dMiss,
        id: 'g50-crop-miss',
        type: 'crop',
        parameters: {...identityCrop, 'left': 0.1},
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dMiss, _clipId(dMiss)),
        _code('REF_NOT_FOUND'),
      );

      // Role mismatch -> RESOURCE_ROLE_MISMATCH
      final dRole = _base();
      _withMask(
        dRole,
        role: 'original',
        effect: _maskEffect(
          _clipId(dRole),
          keyframes: [_kf('mk0', 0, 1, [1, 0, 0, 1, 4, 0])],
        ),
      );
      _addClipEffect(
        dRole,
        id: 'g50-crop-role',
        type: 'crop',
        parameters: {...identityCrop, 'left': 0.1},
      );
      expect(
        () => clipMaskTransformKeyframesWithEffectsSpec(dRole, _clipId(dRole)),
        _code('RESOURCE_ROLE_MISMATCH'),
      );
    });
  });
}
