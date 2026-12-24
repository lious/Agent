import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G49 document-layer tests (D1-D5): clip mask own `transform` keyframes
/// (6-element numeric array, hold / linear interpolation, delivery-frame
/// whole-range singularity check, same-clip effects identity/absent).
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const _maskHash =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';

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
  String id = 'g49-mask-1',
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
          : 'assets/g49-mask.png',
      'role': role,
    });
  }
  (d['effects'] as List).add(e);
  if (attach) (_clip(d)['effectIds'] as List).add(e['id']);
  return d;
}

void main() {
  group('PEC G49 document layer (D1-D5): clip mask transform keyframes', () {
    test('D1: admits non-empty transform keyframes; existing 4 static queries still refuse', () {
      final d = _base();
      final cid = _clipId(d);
      final e = _maskEffect(
        cid,
        keyframes: [
          _kf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
          _kf('k1', 1, 1, [1, 0, 0, 1, 8, 0]),
        ],
      );
      _withMask(d, effect: e);

      final spec = clipMaskTransformKeyframesSpec(d, cid);
      expect(spec, isNotNull);
      expect(spec!.blobHash, _maskHash);
      expect(spec.invert, isFalse);
      expect(spec.keyframes.length, 2);

      expect(isSkippableClipMask(d, _clip(d), e), isTrue);
      expect(() => admittedClipEffects(d, _clip(d)), returnsNormally);

      // Existing 4 static mask queries remain untouched and still refuse.
      expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'));
      expect(
        () => clipMaskTransformSpec(d, cid),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => clipMaskWithSameClipEffectsSpec(d, cid),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => clipMaskTransformWithSameClipEffectsSpec(d, cid),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });

    test('D2: clipMaskTransformAt hold endpoints, linear midpoint, hold segment, exact keyframe', () {
      final d = _base();
      final cid = _clipId(d);
      final e = _maskEffect(
        cid,
        transform: const [1, 0, 0, 1, 2, 3],
        keyframes: [
          _kf('k0', 1, 5, [1, 0, 0, 1, 2, 3], interpolation: 'linear'),
          _kf('k1', 3, 5, [2, 0, 0, 2, 10, 3], interpolation: 'hold'),
          _kf('k2', 4, 5, [1, 0, 0, 1, 20, 3], interpolation: 'linear'),
        ],
      );
      _withMask(d, effect: e);

      final spec = clipMaskTransformKeyframesSpec(d, cid)!;

      // Before first keyframe -> hold first keyframe value.
      expect(
        clipMaskTransformAt(spec, Q.of(0)),
        equals([1.0, 0.0, 0.0, 1.0, 2.0, 3.0]),
      );
      // Exact first keyframe.
      expect(
        clipMaskTransformAt(spec, Q(BigInt.from(1), BigInt.from(5))),
        equals([1.0, 0.0, 0.0, 1.0, 2.0, 3.0]),
      );
      // Midpoint of linear segment [1/5, 3/5) -> t = 2/5.
      final mid = clipMaskTransformAt(spec, Q(BigInt.from(2), BigInt.from(5)));
      expect(mid[0], closeTo(1.5, 1e-12));
      expect(mid[1], closeTo(0.0, 1e-12));
      expect(mid[2], closeTo(0.0, 1e-12));
      expect(mid[3], closeTo(1.5, 1e-12));
      expect(mid[4], closeTo(6.0, 1e-12));
      expect(mid[5], closeTo(3.0, 1e-12)); // unanimated component holds static 3.0
      // Hold segment [3/5, 4/5) -> t = 7/10 holds k1.
      expect(
        clipMaskTransformAt(spec, Q(BigInt.from(7), BigInt.from(10))),
        equals([2.0, 0.0, 0.0, 2.0, 10.0, 3.0]),
      );
      // Exact k2 at 4/5 selects k2.
      expect(
        clipMaskTransformAt(spec, Q(BigInt.from(4), BigInt.from(5))),
        equals([1.0, 0.0, 0.0, 1.0, 20.0, 3.0]),
      );
      // After last keyframe -> hold last keyframe value.
      expect(
        clipMaskTransformAt(spec, Q.of(1)),
        equals([1.0, 0.0, 0.0, 1.0, 20.0, 3.0]),
      );
    });

    test('D3: admits both identity and non-identity static transform; returns null when keyframes empty or disabled', () {
      // Non-identity static transform + keyframes -> admitted.
      final d1 = _base();
      final cid1 = _clipId(d1);
      _withMask(
        d1,
        effect: _maskEffect(
          cid1,
          transform: const [1.5, 0, 0, 1.5, 4, -2],
          invert: true,
          keyframes: [
            _kf('k0', 0, 1, [1.5, 0, 0, 1.5, 4, -2]),
            _kf('k1', 1, 1, [1, 0, 0, 1, 0, 0]),
          ],
        ),
      );
      final spec1 = clipMaskTransformKeyframesSpec(d1, cid1);
      expect(spec1, isNotNull);
      expect(spec1!.invert, isTrue);
      expect(spec1.baseTransform, equals([1.5, 0.0, 0.0, 1.5, 4.0, -2.0]));
      expect(isIdentityMaskTransform(clipMaskTransformAt(spec1, Q.of(1))), isTrue);
      expect(isIdentityMaskTransform(clipMaskTransformAt(spec1, Q.of(0))), isFalse);

      // Empty keyframes -> returns null (delegated to static G26/G36).
      final d2 = _base();
      _withMask(d2, effect: _maskEffect(_clipId(d2)));
      expect(clipMaskTransformKeyframesSpec(d2, _clipId(d2)), isNull);

      // Disabled mask -> returns null.
      final d3 = _base();
      _withMask(
        d3,
        effect: _maskEffect(
          _clipId(d3),
          enabled: false,
          keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1, 4, 0])],
        ),
      );
      expect(clipMaskTransformKeyframesSpec(d3, _clipId(d3)), isNull);
    });

    test('D4: refuses invert/blobHash/mixed/bad-value/singular/easing/duplicate/out-of-range keyframes', () {
      // invert keyframe
      final dInv = _base();
      _withMask(
        dInv,
        effect: _maskEffect(
          _clipId(dInv),
          keyframes: [_kf('k0', 0, 1, true, param: 'invert')],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dInv, _clipId(dInv)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // blobHash keyframe
      final dBlob = _base();
      _withMask(
        dBlob,
        effect: _maskEffect(
          _clipId(dBlob),
          keyframes: [_kf('k0', 0, 1, _maskHash, param: 'blobHash')],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dBlob, _clipId(dBlob)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // mixed transform + invert
      final dMix = _base();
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
        () => clipMaskTransformKeyframesSpec(dMix, _clipId(dMix)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // non-6-element value
      final dLen = _base();
      _withMask(
        dLen,
        effect: _maskEffect(
          _clipId(dLen),
          keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1])],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dLen, _clipId(dLen)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // singular keyframe matrix
      final dSingKf = _base();
      _withMask(
        dSingKf,
        effect: _maskEffect(
          _clipId(dSingKf),
          keyframes: [_kf('k0', 0, 1, [0, 0, 0, 0, 0, 0])],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dSingKf, _clipId(dSingKf)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // singular interpolated intermediate delivery frame
      final dSingMid = _base();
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
        () => clipMaskTransformKeyframesSpec(dSingMid, _clipId(dSingMid)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // non-null easing
      final dEase = _base();
      _withMask(
        dEase,
        effect: _maskEffect(
          _clipId(dEase),
          keyframes: [
            _kf('k0', 0, 1, [1, 0, 0, 1, 0, 0], easing: {'x1': 0.2, 'y1': 0.2, 'x2': 0.8, 'y2': 0.8}),
          ],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dEase, _clipId(dEase)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // duplicate time
      final dDup = _base();
      _withMask(
        dDup,
        effect: _maskEffect(
          _clipId(dDup),
          keyframes: [
            _kf('k0', 1, 2, [1, 0, 0, 1, 0, 0]),
            _kf('k1', 1, 2, [1, 0, 0, 1, 4, 0]),
          ],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dDup, _clipId(dDup)),
        _code('DUPLICATE_KEYFRAME'),
      );

      // out-of-range time
      final dOor = _base();
      _withMask(
        dOor,
        effect: _maskEffect(
          _clipId(dOor),
          keyframes: [_kf('k0', 999, 1, [1, 0, 0, 1, 0, 0])],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dOor, _clipId(dOor)),
        _code('KEYFRAME_OUT_OF_RANGE'),
      );
    });

    test('D5: refuses double mask, non-identity/animated same-clip effects, missing blob, role mismatch', () {
      // double mask
      final d2m = _base();
      final cid2m = _clipId(d2m);
      _withMask(
        d2m,
        effect: _maskEffect(
          cid2m,
          id: 'm1',
          keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1, 2, 0])],
        ),
      );
      _withMask(
        d2m,
        addBlob: false,
        effect: _maskEffect(
          cid2m,
          id: 'm2',
          keyframes: [_kf('k1', 0, 1, [1, 0, 0, 1, 4, 0])],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(d2m, cid2m),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // non-identity same-clip crop
      final dCrop = _base();
      final cidCrop = _clipId(dCrop);
      _withMask(
        dCrop,
        effect: _maskEffect(
          cidCrop,
          keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1, 2, 0])],
        ),
      );
      (dCrop['effects'] as List).add({
        'id': 'g49-crop-1',
        'version': '1',
        'owner': {'kind': 'clip', 'id': cidCrop},
        'pluginVersion': '1.0.0',
        'enabled': true,
        'keyframes': <dynamic>[],
        'extensions': <String, dynamic>{},
        'type': 'crop',
        'parameters': {'left': 0.1, 'top': 0.0, 'right': 1.0, 'bottom': 1.0},
      });
      (_clip(dCrop)['effectIds'] as List).add('g49-crop-1');
      expect(
        () => clipMaskTransformKeyframesSpec(dCrop, cidCrop),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // missing blob -> REF_NOT_FOUND
      final dMiss = _base();
      _withMask(
        dMiss,
        addBlob: false,
        effect: _maskEffect(
          _clipId(dMiss),
          keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1, 2, 0])],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dMiss, _clipId(dMiss)),
        _code('REF_NOT_FOUND'),
      );

      // role mismatch -> RESOURCE_ROLE_MISMATCH
      final dRole = _base();
      _withMask(
        dRole,
        role: 'original',
        effect: _maskEffect(
          _clipId(dRole),
          keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1, 2, 0])],
        ),
      );
      expect(
        () => clipMaskTransformKeyframesSpec(dRole, _clipId(dRole)),
        _code('RESOURCE_ROLE_MISMATCH'),
      );
    });
  });
}
