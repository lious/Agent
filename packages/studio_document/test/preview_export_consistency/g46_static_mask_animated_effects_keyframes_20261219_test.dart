import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G46 document-layer tests (D1-D5): static identity-transform clip mask +
/// same-clip animated crop / transform2d / colorBasic keyframes admission.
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

int _serial = 0;
ProjectDocument _edit(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  newId: () => 'g46-edit-${_serial++}',
  nextVersion: (id) => '90',
);

Map<String, dynamic> _maskEffect(
  String clipId, {
  String id = 'g46-mask-1',
  String blobHash = _maskHash,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool enabled = true,
  bool invert = false,
  List<dynamic>? keyframes,
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': 'clip', 'id': clipId},
  'pluginVersion': '1.0.0',
  'enabled': enabled,
  'keyframes': keyframes ?? <dynamic>[],
  'extensions': <String, dynamic>{},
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
      'packagePath': 'assets/g46-mask.png',
      'role': role,
    });
  }
  (d['effects'] as List).add(e);
  (_clip(d)['effectIds'] as List).add(e['id']);
  return d;
}

Map<String, dynamic> _maskedWith(
  List<EditOperation> Function(String cid) ops, {
  Map<String, dynamic>? maskEffect,
  bool attachMask = true,
}) {
  final cid = _clipId(_base());
  var p = ProjectDocument.fromJson(_base());
  for (final op in ops(cid)) {
    p = _edit(p, op);
  }
  final d = p.toJson();
  return attachMask ? _withMask(d, effect: maskEffect) : d;
}

Map<String, dynamic> _kf(
  String id,
  String param,
  int n,
  int d,
  num value, {
  String interpolation = 'linear',
  Object? easing,
}) => {
  'id': id,
  'param': param,
  'localTime': {'n': '$n', 'd': d},
  'value': value,
  'interpolation': interpolation,
  'easing': easing,
};

Map _maskOf(Map<String, dynamic> d) =>
    (d['effects'] as List).cast<Map>().firstWhere((e) => e['type'] == 'mask');

Map _effectOf(Map<String, dynamic> d, String type) =>
    (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == type);

void main() {
  group('PEC G46 document layer (D1-D5)', () {
    test('D1: mask + animated crop (linear / hold) admitted by G34 spec and skippable', () {
      for (final interp in ['linear', 'hold']) {
        final d = _maskedWith(
          (c) => [SetClipCrop(c, identityCrop)],
        );
        final cid = _clipId(d);
        _effectOf(d, 'crop')['keyframes'] = [
          _kf('c1', 'left', 0, 1, 0.0, interpolation: interp),
          _kf('c2', 'left', 1, 2, 0.3, interpolation: interp),
        ];

        final spec = clipMaskWithSameClipEffectsSpec(d, cid);
        expect(spec, isNotNull, reason: 'crop $interp spec admitted');
        expect(spec!.blobHash, _maskHash);
        expect(spec.invert, isFalse);
        expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isTrue);
        final admitted = admittedClipEffects(d, _clip(d));
        expect(admitted.any((e) => e['type'] == 'mask'), isFalse);
        expect(admitted.any((e) => e['type'] == 'crop'), isTrue);
      }
    });

    test('D2: mask + animated colorBasic / transform2d / mixed; active true even with identity static params', () {
      // colorBasic only (identity static params + keyframes)
      final dc = _maskedWith(
        (c) => [SetClipColorBasic(c, identityColorBasic)],
      );
      _effectOf(dc, 'colorBasic')['keyframes'] = [
        _kf('cb1', 'exposureStops', 0, 1, 0.0),
        _kf('cb2', 'exposureStops', 1, 2, 1.0),
      ];
      expect(clipMaskWithSameClipEffectsSpec(dc, _clipId(dc)), isNotNull);
      expect(isSkippableClipMask(dc, _clip(dc), _maskOf(dc)), isTrue);
      expect(clipMaskSameClipEffectsActive(dc, _clipId(dc)), isTrue);

      // transform2d only (identity static params + keyframes)
      final dt = _maskedWith(
        (c) => [SetClipTransform(c, identityTransform2d)],
      );
      _effectOf(dt, 'transform2d')['keyframes'] = [
        _kf('tf1', 'scaleX', 0, 1, 1.0),
        _kf('tf2', 'scaleX', 1, 2, 0.5),
      ];
      expect(clipMaskWithSameClipEffectsSpec(dt, _clipId(dt)), isNotNull);
      expect(isSkippableClipMask(dt, _clip(dt), _maskOf(dt)), isTrue);
      expect(clipMaskSameClipEffectsActive(dt, _clipId(dt)), isTrue);

      // All three mixed (crop + colorBasic + transform2d)
      final dm = _maskedWith((c) => [
            SetClipCrop(c, identityCrop),
            SetClipColorBasic(c, identityColorBasic),
            SetClipTransform(c, identityTransform2d),
          ]);
      _effectOf(dm, 'crop')['keyframes'] = [
        _kf('m1', 'left', 0, 1, 0.0),
        _kf('m2', 'left', 1, 2, 0.2),
      ];
      _effectOf(dm, 'colorBasic')['keyframes'] = [
        _kf('m3', 'exposureStops', 0, 1, 0.0),
        _kf('m4', 'exposureStops', 1, 2, 0.8),
      ];
      _effectOf(dm, 'transform2d')['keyframes'] = [
        _kf('m5', 'translateX', 0, 1, 0.0),
        _kf('m6', 'translateX', 1, 2, 0.1),
      ];
      expect(clipMaskWithSameClipEffectsSpec(dm, _clipId(dm)), isNotNull);
      expect(isSkippableClipMask(dm, _clip(dm), _maskOf(dm)), isTrue);
      expect(clipMaskSameClipEffectsActive(dm, _clipId(dm)), isTrue);
      expect(() => admittedClipEffects(dm, _clip(dm)), returnsNormally);
    });

    test('D3: clipMaskSpec still refuses animated effects; clipRasterEffects/clipTransform2d sample per localTime', () {
      final d = _maskedWith((c) => [
            SetClipCrop(c, identityCrop),
            SetClipTransform(c, identityTransform2d),
          ]);
      final cid = _clipId(d);
      _effectOf(d, 'crop')['keyframes'] = [
        _kf('k1', 'left', 0, 1, 0.0),
        _kf('k2', 'left', 1, 2, 0.4),
      ];
      _effectOf(d, 'transform2d')['keyframes'] = [
        _kf('k3', 'scaleX', 0, 1, 1.0),
        _kf('k4', 'scaleX', 1, 2, 0.5),
      ];

      expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'));

      final r0 = clipRasterEffects(d, _clip(d), Q.of(0));
      final rMid = clipRasterEffects(d, _clip(d), Q(BigInt.one, BigInt.from(4)))!;
      final rEnd = clipRasterEffects(d, _clip(d), Q(BigInt.one, BigInt.from(2)))!;
      expect(r0, isNull, reason: 't=0 evaluates to identity crop');
      expect(rMid['crop']!['left'], closeTo(0.2, 1e-9));
      expect(rEnd['crop']!['left'], closeTo(0.4, 1e-9));

      final t0 = clipTransform2d(d, _clip(d), Q.of(0));
      final tMid = clipTransform2d(d, _clip(d), Q(BigInt.one, BigInt.from(4)))!;
      final tEnd = clipTransform2d(d, _clip(d), Q(BigInt.one, BigInt.from(2)))!;
      expect(t0, isNull, reason: 't=0 evaluates to identity transform2d');
      expect(tMid['scaleX'], closeTo(0.75, 1e-9));
      expect(tEnd['scaleX'], closeTo(0.5, 1e-9));
    });

    test('D4: mask own keyframes, non-identity mask.transform + animated effects, two masks, and invalid keyframes stay refused', () {
      // Mask own keyframes
      final maskKf = _maskedWith(
        (c) => [SetClipCrop(c, identityCrop)],
        maskEffect: _maskEffect(_clipId(_base()), keyframes: [
          _kf('mk1', 'invert', 0, 1, 0),
        ]),
      );
      _effectOf(maskKf, 'crop')['keyframes'] = [_kf('c1', 'left', 0, 1, 0.1)];
      expect(
        () => clipMaskWithSameClipEffectsSpec(maskKf, _clipId(maskKf)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Non-identity mask.transform + animated crop
      final nonIdTf = _maskedWith(
        (c) => [SetClipCrop(c, identityCrop)],
        maskEffect: _maskEffect(
          _clipId(_base()),
          transform: const [1, 0, 0, 1, 10, 0],
        ),
      );
      _effectOf(nonIdTf, 'crop')['keyframes'] = [_kf('c1', 'left', 0, 1, 0.1)];
      expect(
        () => clipMaskWithSameClipEffectsSpec(nonIdTf, _clipId(nonIdTf)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      // PEC G47 migration (G47 plan §4.1 #2): non-identity mask.transform +
      // animated crop is admitted by the G38/G47 query (G46 query still
      // returns its own refusal above).
      final g47Spec =
          clipMaskTransformWithSameClipEffectsSpec(nonIdTf, _clipId(nonIdTf));
      expect(g47Spec, isNotNull, reason: 'G47 migrated non-identity + animated');
      expect(g47Spec!.transform, [1.0, 0.0, 0.0, 1.0, 10.0, 0.0]);
      expect(isSkippableClipMask(nonIdTf, _clip(nonIdTf), _maskOf(nonIdTf)),
          isTrue);

      // Two masks
      final two = _maskedWith(
        (c) => [SetClipCrop(c, identityCrop)],
      );
      _effectOf(two, 'crop')['keyframes'] = [_kf('c1', 'left', 0, 1, 0.1)];
      (two['effects'] as List).add(_maskEffect(_clipId(two), id: 'g46-mask-2'));
      (_clip(two)['effectIds'] as List).add('g46-mask-2');
      expect(
        () => clipMaskWithSameClipEffectsSpec(two, _clipId(two)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Invalid keyframe interpolation -> UNSUPPORTED_EDIT_TECHNIQUE
      final badInterp = _maskedWith(
        (c) => [SetClipCrop(c, identityCrop)],
      );
      _effectOf(badInterp, 'crop')['keyframes'] = [
        _kf('b1', 'left', 0, 1, 0.1, interpolation: 'bezier'),
      ];
      expect(
        () => clipMaskWithSameClipEffectsSpec(badInterp, _clipId(badInterp)),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Out-of-range keyframe -> KEYFRAME_OUT_OF_RANGE
      final oor = _maskedWith(
        (c) => [SetClipCrop(c, identityCrop)],
      );
      _effectOf(oor, 'crop')['keyframes'] = [_kf('b2', 'left', -1, 1, 0.1)];
      expect(
        () => clipMaskWithSameClipEffectsSpec(oor, _clipId(oor)),
        _code('KEYFRAME_OUT_OF_RANGE'),
      );

      // Duplicate keyframe -> DUPLICATE_KEYFRAME
      final dup = _maskedWith(
        (c) => [SetClipTransform(c, identityTransform2d)],
      );
      _effectOf(dup, 'transform2d')['keyframes'] = [
        _kf('d1', 'scaleX', 0, 1, 0.5),
        _kf('d2', 'scaleX', 0, 1, 0.8),
      ];
      expect(
        () => clipMaskWithSameClipEffectsSpec(dup, _clipId(dup)),
        _code('DUPLICATE_KEYFRAME'),
      );
    });

    test('D5: static G34 and no-mask G13 animated effects preserve admission unchanged', () {
      // Static G34
      final g34 = _maskedWith(
        (c) => [SetClipCrop(c, {...identityCrop, 'left': 0.25})],
      );
      expect(clipMaskWithSameClipEffectsSpec(g34, _clipId(g34)), isNotNull);
      expect(clipMaskSameClipEffectsActive(g34, _clipId(g34)), isTrue);
      expect(isSkippableClipMask(g34, _clip(g34), _maskOf(g34)), isTrue);

      // No-mask G13 animated crop
      final g13 = _maskedWith(
        (c) => [SetClipCrop(c, identityCrop)],
        attachMask: false,
      );
      _effectOf(g13, 'crop')['keyframes'] = [
        _kf('g1', 'left', 0, 1, 0.0),
        _kf('g2', 'left', 1, 2, 0.25),
      ];
      expect(clipMaskWithSameClipEffectsSpec(g13, _clipId(g13)), isNull);
      expect(admittedClipEffects(g13, _clip(g13)).length, 1);
    });
  });
}
