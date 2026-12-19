import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G37 document-layer tests (D1-D6): clip mask + non-identity static
/// same-clip crop / colorBasic / transform2d on a leg inside a dissolve or
/// non-dissolve transition window. G37 does not change packages/studio_document;
/// these tests pin that the document layer already admits the combination and
/// keeps every refusal / error code.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const _maskHashA =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';
const _maskHashB =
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

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

int _serial = 0;
ProjectDocument _edit(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  newId: () => 'g37-edit-${_serial++}',
  nextVersion: (id) => '90',
);

const _left = 'g37-left';
const _right = 'g37-right';

/// Two sequential clips g37-left [0,1) and g37-right [1,2) with handles, plus
/// the requested transition (same layout as the G30 / G32 fixtures).
ProjectDocument _transitionFixture(String kind) {
  final d = _base();
  final s = d['sequences'][0], t = s['tracks'][0], left = t['items'][0];
  left['id'] = _left;
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(1, 2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  final right = jsonDecode(jsonEncode(left)) as Map<String, dynamic>;
  right['id'] = _right;
  right['timelineRange']['start'] = Q.of(1).toJson();
  right['sourceRange']['start'] = Q.of(1).toJson();
  t['items'] = [left, right];
  s['duration'] = Q.of(2).toJson();
  var p = ProjectDocument.fromJson(d);
  final b = _q(1, 6);
  final op = switch (kind) {
    'dissolve' => SetDissolve(_left, _right, b, b),
    'wipe' => SetWipeTransition(_left, _right, b, b),
    'push' => SetPushTransition(_left, _right, b, b),
    'slide' => SetSlideTransition(_left, _right, b, b),
    'dipToColor' => SetDipToColorTransition(_left, _right, b, b),
    'irisWipe' => SetIrisWipeTransition(_left, _right, b, b),
    'clockWipe' => SetClockWipeTransition(_left, _right, b, b),
    'lumaWipe' => SetLumaWipe(_left, _right, b, b, softness: 0.1),
    'zoom' => SetZoomTransition(_left, _right, b, b),
    _ => throw ArgumentError(kind),
  };
  return _edit(p, op);
}

Map _clipById(Map<String, dynamic> d, String id) {
  for (final i in d['sequences'][0]['tracks'][0]['items'] as List) {
    if ((i as Map)['id'] == id) return i;
  }
  throw StateError(id);
}

Map<String, dynamic> _maskEffect(
  String clipId,
  String id,
  String blobHash, {
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  List<dynamic>? keyframes,
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': 'clip', 'id': clipId},
  'pluginVersion': '1.0.0',
  'enabled': true,
  'keyframes': keyframes ?? <dynamic>[],
  'extensions': <String, dynamic>{},
  'type': 'mask',
  'parameters': {
    'blobHash': blobHash,
    'transform': transform,
    'invert': false,
  },
};

/// Attaches a mask to [clipId]. [addBlob] false = missing blob.
Map<String, dynamic> _attachMask(
  Map<String, dynamic> d,
  String clipId, {
  String blobHash = _maskHashA,
  String role = 'mask',
  bool addBlob = true,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  List<dynamic>? keyframes,
  String? effectId,
}) {
  final blobs = d['blobs'] as List;
  if (addBlob && !blobs.cast<Map>().any((b) => b['hash'] == blobHash)) {
    blobs.add({
      'hash': blobHash,
      'bytes': '100',
      'mime': 'image/png',
      'packagePath': 'assets/g37-mask-${blobHash.substring(7, 11)}.png',
      'role': role,
    });
  }
  final eid = effectId ?? 'g37-mask-$clipId';
  (d['effects'] as List).add(_maskEffect(clipId, eid, blobHash,
      transform: transform, keyframes: keyframes));
  (_clipById(d, clipId)['effectIds'] as List).add(eid);
  return d;
}

/// Transition fixture with [ops] applied to [clipId], then (optionally) a mask.
Map<String, dynamic> _leg(
  String kind,
  String clipId,
  List<EditOperation> Function(String cid) ops, {
  bool mask = true,
}) {
  var p = _transitionFixture(kind);
  for (final op in ops(clipId)) {
    p = _edit(p, op);
  }
  final d = p.toJson();
  return mask ? _attachMask(d, clipId) : d;
}

Map _maskOf(Map<String, dynamic> d, String clipId) => (d['effects'] as List)
    .cast<Map>()
    .firstWhere(
        (e) => e['type'] == 'mask' && (e['owner'] as Map)['id'] == clipId);

List<EditOperation> _crop(String c) =>
    [SetClipCrop(c, {...identityCrop, 'left': 0.25})];
List<EditOperation> _scale(String c) => [
      SetClipTransform(
          c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5})
    ];
List<EditOperation> _exposure(String c) =>
    [SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0})];
List<EditOperation> _none(String c) => [];

void _admittedG34Leg(Map<String, dynamic> d, String clipId, String name) {
  expect(() => admittedClipEffects(d, _clipById(d, clipId)), returnsNormally,
      reason: name);
  expect(
      isSkippableClipMask(d, _clipById(d, clipId), _maskOf(d, clipId)), isTrue,
      reason: name);
  expect(() => clipMaskSpec(d, clipId), _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      reason: name);
  final spec = clipMaskWithSameClipEffectsSpec(d, clipId);
  expect(spec, isNotNull, reason: name);
  expect(spec!.blobHash, _maskHashA, reason: name);
  expect(spec.invert, isFalse, reason: name);
  expect(clipMaskSameClipEffectsActive(d, clipId), isTrue, reason: name);
  expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
      returnsNormally,
      reason: name);
}

void main() {
  group('PEC G37 transition-window clip mask + same-clip effects (D1-D6)', () {
    test(
        'D1: dissolve, left leg mask + crop left 0.25 admitted; clipMaskSpec still refuses',
        () {
      final d = _leg('dissolve', _left, _crop);
      final pt =
          TimelineVideoGraph(ProjectDocument.fromJson(d)).sampleFrame(Q.of(1));
      expect(pt.secondary, isNotNull, reason: 'frame at cut is inside window');
      _admittedG34Leg(d, _left, 'dissolve left crop');
    });

    test(
        'D2: wipe, right leg mask + transform2d scale 0.5 / colorBasic exposure +1 admitted',
        () {
      for (final e in {'scale': _scale, 'exposure': _exposure}.entries) {
        final d = _leg('wipe', _right, e.value);
        _admittedG34Leg(d, _right, 'wipe right ${e.key}');
      }
      for (final kind in [
        'push',
        'slide',
        'dipToColor',
        'irisWipe',
        'clockWipe',
        'lumaWipe',
        'zoom',
      ]) {
        _admittedG34Leg(_leg(kind, _left, _crop), _left, '$kind left crop');
      }
    });

    test(
        'D3: projectJsonWithIsolatedTransitionLeg keeps the leg mask and non-identity effect',
        () {
      final time = Q.of(1);
      for (final kind in ['dissolve', 'wipe']) {
        for (final legId in [_left, _right]) {
          final d = _leg(kind, legId, _crop);
          final before = jsonEncode(d);
          final pt = TimelineVideoGraph(ProjectDocument.fromJson(d))
              .sampleFrame(time);
          final leg = legId == _left ? pt : pt.secondary!;
          expect(leg.clipId, legId);
          final iso =
              projectJsonWithIsolatedTransitionLeg(d, leg: leg, time: time);
          expect(() => ProjectDocument.fromJson(iso), returnsNormally);
          final spec = clipMaskWithSameClipEffectsSpec(iso, legId);
          final orig = clipMaskWithSameClipEffectsSpec(d, legId);
          expect(spec, isNotNull, reason: '$kind $legId');
          expect(spec!.blobHash, orig!.blobHash, reason: '$kind $legId');
          expect(spec.invert, orig.invert, reason: '$kind $legId');
          expect(clipMaskSameClipEffectsActive(iso, legId), isTrue,
              reason: '$kind $legId isolated leg keeps non-identity effect');
          final cropEff = (iso['effects'] as List)
              .cast<Map>()
              .where((e) => e['type'] == 'crop')
              .toList();
          expect(cropEff, isNotEmpty, reason: '$kind $legId');
          expect((cropEff.first['parameters'] as Map)['left'], 0.25,
              reason: '$kind $legId');
          expect(jsonEncode(d), before, reason: 'input unchanged');
        }
      }
    });

    test(
        'D4: effect keyframes, mask keyframes, two masks, non-identity mask transform stay refused',
        () {
      void refused(Map<String, dynamic> d, String clipId, String name, {bool admissionRefused = true}) {
        expect(() => clipMaskWithSameClipEffectsSpec(d, clipId),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: name);
        if (!admissionRefused) return;
        expect(isSkippableClipMask(d, _clipById(d, clipId), _maskOf(d, clipId)),
            isFalse,
            reason: name);
        expect(() => admittedClipEffects(d, _clipById(d, clipId)),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: name);
      }

      final kc = _leg('dissolve', _left, _crop);
      (kc['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['type'] == 'crop')['keyframes'] = [
        {
          'id': 'kc1',
          'param': 'left',
          'localTime': {'n': '0', 'd': 1},
          'value': 0.1,
          'interpolation': 'linear',
          'easing': null,
        },
      ];
      // PEC G47 migration (G47 plan §4.2, G46 leftover): the document layer
      // admits an identity mask + G13 keyframed same-clip crop (G46 model);
      // transition-leg refusal is enforced by the SDK outer-document guards
      // (see the G37 SDK suite, which keeps refusing transition legs).
      expect(clipMaskWithSameClipEffectsSpec(kc, _left), isNotNull,
          reason: 'G47 migrated crop keyframes: document layer admits');
      expect(clipMaskHasAnimatedSameClipEffects(kc, _left), isTrue,
          reason: 'G47 migrated crop keyframes: animated flag set');
      expect(isSkippableClipMask(kc, _clipById(kc, _left), _maskOf(kc, _left)),
          isTrue,
          reason: 'G47 migrated crop keyframes skippable at document layer');
      expect(() => admittedClipEffects(kc, _clipById(kc, _left)),
          returnsNormally);

      final km = _attachMask(_leg('wipe', _right, _scale, mask: false), _right,
          keyframes: [
            {
              'id': 'k1',
              'param': 'invert',
              'localTime': {'n': '0', 'd': 1},
              'value': 1,
              'interpolation': 'hold',
              'easing': null,
            },
          ]);
      refused(km, _right, 'mask keyframes');

      final two = _attachMask(_leg('dissolve', _left, _crop), _left,
          blobHash: _maskHashB, effectId: 'g37-mask-2');
      refused(two, _left, 'two masks');

      final nt = _attachMask(_leg('wipe', _left, _exposure, mask: false), _left,
          transform: [2, 0, 0, 1, 0, 0]);
      refused(nt, _left, 'non-identity mask transform + effect', admissionRefused: false);
      final nt2 = _attachMask(_leg('dissolve', _right, _none, mask: false),
          _right,
          transform: [2, 0, 0, 1, 0, 0]);
      refused(nt2, _right, 'non-identity mask transform', admissionRefused: false);
    });

    test(
        'D5: error codes kept: missing blob REF_NOT_FOUND; wrong role RESOURCE_ROLE_MISMATCH',
        () {
      final nb = _attachMask(_leg('dissolve', _left, _crop, mask: false), _left,
          addBlob: false);
      expect(() => clipMaskWithSameClipEffectsSpec(nb, _left),
          _code('REF_NOT_FOUND'));
      expect(() => clipMaskSpec(nb, _left), _code('REF_NOT_FOUND'));
      final wr = _attachMask(_leg('wipe', _right, _scale, mask: false), _right,
          role: 'original');
      expect(() => clipMaskWithSameClipEffectsSpec(wr, _right),
          _code('RESOURCE_ROLE_MISMATCH'));
      expect(() => clipMaskSpec(wr, _right), _code('RESOURCE_ROLE_MISMATCH'));
    });

    test(
        'D6: regression: G26 / G30 / G32 / G34 queries unchanged; visualEffectOrder stays 4',
        () {
      for (final kind in ['dissolve', 'wipe', 'zoom']) {
        final d = _leg(kind, _left, _none);
        expect(clipMaskSpec(d, _left)!.blobHash, _maskHashA, reason: kind);
        expect(clipMaskWithSameClipEffectsSpec(d, _left)!.blobHash, _maskHashA,
            reason: kind);
        expect(clipMaskSameClipEffectsActive(d, _left), isFalse, reason: kind);
        expect(clipMaskSpec(d, _right), isNull, reason: kind);
      }
      var p = ProjectDocument.fromJson(_base());
      final cid = p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
          as String;
      p = _edit(p, SetClipCrop(cid, {...identityCrop, 'left': 0.25}));
      final g34 = _attachMask(p.toJson(), cid);
      expect(clipMaskWithSameClipEffectsSpec(g34, cid), isNotNull);
      expect(clipMaskSameClipEffectsActive(g34, cid), isTrue);
      expect(() => clipMaskSpec(g34, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'));
      expect(
          visualEffectOrder, ['crop', 'transform2d', 'colorBasic', 'opacity']);
    });
  });
}
