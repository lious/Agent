import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G41 document-layer tests (D1-D5): non-identity, invertible, static
/// mask.transform together with non-identity static same-clip crop /
/// transform2d / colorBasic on a leg inside dissolve and 8 non-dissolve
/// transition windows. G41 does not modify packages/studio_document product
/// code; these tests pin that the document layer already admits the
/// combination via the G38 query, that isolated transition leg projects keep
/// the leg's mask, transform, invert and evaluated static effects (opacity
/// forced to 1.0), and that every refusal / error code is kept.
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
      newId: () => 'g41-edit-${_serial++}',
      nextVersion: (id) => '90',
    );

const _left = 'g41-left';
const _right = 'g41-right';

const _allTransitions = <String>[
  'dissolve',
  'wipe',
  'push',
  'slide',
  'dipToColor',
  'irisWipe',
  'clockWipe',
  'lumaWipe',
  'zoom',
];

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
  final p = ProjectDocument.fromJson(d);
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

Map<String, dynamic> _attachMask(
  Map<String, dynamic> d,
  String clipId, {
  String blobHash = _maskHashA,
  String role = 'mask',
  bool addBlob = true,
  List<dynamic> transform = const [1, 0, 0, 1, 4, 0],
  bool invert = false,
  List<dynamic>? keyframes,
  String? effectId,
}) {
  final out = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
  if (addBlob) {
    final blobs = (out['blobs'] as List).cast<Map>();
    if (!blobs.any((b) => b['hash'] == blobHash)) {
      blobs.add({
        'hash': blobHash,
        'bytes': '128',
        'mime': 'image/png',
        'packagePath': 'assets/g41-mask.png',
        'role': role,
      });
    }
  }
  final eid = effectId ?? 'g41-mask-$clipId';
  (out['effects'] as List).add({
    'id': eid,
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
      'invert': invert,
    },
  });
  (_clipById(out, clipId)['effectIds'] as List).add(eid);
  return out;
}

Map _maskOf(Map<String, dynamic> d, String clipId) =>
    (d['effects'] as List)
        .cast<Map>()
        .firstWhere((e) => e['type'] == 'mask' && e['owner']['id'] == clipId);


List<Map> _effectsOf(Map<String, dynamic> d, String clipId, String type) =>
    (d['effects'] as List)
        .cast<Map>()
        .where((e) => e['type'] == type && e['owner']['id'] == clipId)
        .toList();

ProjectDocument _withAllEffects(ProjectDocument p, String c) {
  p = _edit(p, SetClipCrop(c, {...identityCrop, 'left': 0.25}));
  p = _edit(
      p,
      SetClipTransform(
          c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}));
  p = _edit(
      p,
      SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0}));
  return p;
}

void main() {
  group(
      'PEC G41 transition-window non-identity mask.transform + non-identity static effects (D1-D5)',
      () {
    test(
        'D1: dissolve and 8 non-dissolve transitions admit left/right leg mt + non-identity static crop / transform2d / colorBasic via the G38 query; older queries still refuse',
        () {
      const m = <num>[1, 0, 0, 1, 4, 0];
      for (final kind in _allTransitions) {
        for (final legId in [_left, _right]) {
          final p = _withAllEffects(_transitionFixture(kind), legId);
          final d = _attachMask(
            p.toJson(),
            legId,
            transform: m,
            invert: legId == _right,
          );
          final pt =
              TimelineVideoGraph(ProjectDocument.fromJson(d)).sampleFrame(Q.of(1));
          expect(pt.secondary, isNotNull, reason: '$kind at cut');

          final spec = clipMaskTransformWithSameClipEffectsSpec(d, legId);
          expect(spec, isNotNull, reason: '$kind $legId');
          expect(spec!.blobHash, _maskHashA, reason: '$kind $legId');
          expect(spec.invert, legId == _right, reason: '$kind $legId');
          expect(spec.transform, [1.0, 0.0, 0.0, 1.0, 4.0, 0.0],
              reason: '$kind $legId');
          expect(clipMaskSameClipEffectsActive(d, legId), isTrue,
              reason: '$kind $legId effects active');
          expect(
            isSkippableClipMask(d, _clipById(d, legId), _maskOf(d, legId)),
            isTrue,
            reason: '$kind $legId isSkippableClipMask',
          );
          expect(
            () => admittedClipEffects(d, _clipById(d, legId)),
            returnsNormally,
            reason: '$kind $legId admittedClipEffects',
          );
          for (final q in <String, void Function()>{
            'clipMaskSpec': () => clipMaskSpec(d, legId),
            'clipMaskTransformSpec': () => clipMaskTransformSpec(d, legId),
            'clipMaskWithSameClipEffectsSpec': () =>
                clipMaskWithSameClipEffectsSpec(d, legId),
          }.entries) {
            expect(q.value, _code('UNSUPPORTED_EDIT_TECHNIQUE'),
                reason: '$kind $legId \${q.key} must still refuse');
          }
        }
      }
    });

    test(
        'D2: projectJsonWithIsolatedTransitionLeg preserves mask, non-identity transform, invert and evaluated static non-identity crop / transform2d / colorBasic; opacity fixed to 1.0',
        () {
      final time = Q.of(1);
      const m = <num>[2, 0, 0, 1, 3, -1];
      for (final kind in ['dissolve', 'wipe', 'lumaWipe']) {
        for (final legId in [_left, _right]) {
          var p = _withAllEffects(_transitionFixture(kind), legId);
          p = _edit(p, SetClipOpacity(legId, 0.5));
          final d = _attachMask(
            p.toJson(),
            legId,
            transform: m,
            invert: legId == _right,
          );
          final before = jsonEncode(d);
          final pt =
              TimelineVideoGraph(ProjectDocument.fromJson(d)).sampleFrame(time);
          final leg = legId == _left ? pt : pt.secondary!;
          expect(leg.clipId, legId);

          final iso =
              projectJsonWithIsolatedTransitionLeg(d, leg: leg, time: time);
          expect(() => ProjectDocument.fromJson(iso), returnsNormally);

          final orig = clipMaskTransformWithSameClipEffectsSpec(d, legId)!;
          final isoMask = _maskOf(iso, legId);
          expect((isoMask['parameters'] as Map)['blobHash'], orig.blobHash,
              reason: '$kind $legId mask blob');
          expect((isoMask['parameters'] as Map)['invert'], orig.invert,
              reason: '$kind $legId invert');
          expect(
              ((isoMask['parameters'] as Map)['transform'] as List)
                  .map((v) => (v as num).toDouble())
                  .toList(),
              orig.transform,
              reason: '$kind $legId transform');
          expect(isoMask['keyframes'], isEmpty, reason: '$kind $legId mask kf');

          final isoSpec = clipMaskTransformWithSameClipEffectsSpec(iso, legId);
          expect(isoSpec, isNotNull, reason: '$kind $legId iso G38 spec');
          expect(clipMaskSameClipEffectsActive(iso, legId), isTrue,
              reason: '$kind $legId iso effects active');

          for (final type in ['crop', 'transform2d', 'colorBasic']) {
            final o = _effectsOf(d, legId, type).single;
            final i = _effectsOf(iso, legId, type);
            expect(i.length, 1, reason: '$kind $legId iso $type count');
            expect(i.single['parameters'], o['parameters'],
                reason: '$kind $legId iso $type params');
            expect(i.single['keyframes'], isEmpty,
                reason: '$kind $legId iso $type static');
          }
          expect(
              (_effectsOf(iso, legId, 'crop').single['parameters']
                  as Map)['left'],
              0.25);
          expect(
              (_effectsOf(iso, legId, 'transform2d').single['parameters']
                  as Map)['scaleX'],
              0.5);
          expect(
              (_effectsOf(iso, legId, 'colorBasic').single['parameters']
                  as Map)['exposureStops'],
              1.0);
          for (final o in _effectsOf(iso, legId, 'opacity')) {
            expect((o['parameters'] as Map)['opacity'], 1.0,
                reason: '$kind $legId iso opacity forced to 1.0');
          }
          expect(jsonEncode(d), before, reason: 'input unchanged');
        }
      }
    });

    test(
        'D3: degeneration - identity effects -> clipMaskTransformSpec returns the G39 spec; identity transform + non-identity effects -> clipMaskWithSameClipEffectsSpec returns the G37 spec',
        () {
      const m = <num>[1, 0, 0, 1, 4, 0];
      final idFx = _edit(_transitionFixture('dissolve'),
          SetClipCrop(_left, {...identityCrop}));
      final dIdFx = _attachMask(idFx.toJson(), _left, transform: m);
      final g39 = clipMaskTransformSpec(dIdFx, _left);
      expect(g39, isNotNull);
      expect(g39!.transform, [1.0, 0.0, 0.0, 1.0, 4.0, 0.0]);
      expect(clipMaskTransformWithSameClipEffectsSpec(dIdFx, _left), isNotNull);
      expect(clipMaskSameClipEffectsActive(dIdFx, _left), isFalse,
          reason: 'identity effects are not active -> G39, not G41');

      final dNoFx =
          _attachMask(_transitionFixture('wipe').toJson(), _right, transform: m);
      expect(clipMaskTransformSpec(dNoFx, _right), isNotNull);
      expect(clipMaskSameClipEffectsActive(dNoFx, _right), isFalse);

      final g37d = _attachMask(
        _edit(
          _transitionFixture('dissolve'),
          SetClipCrop(_left, {...identityCrop, 'left': 0.25}),
        ).toJson(),
        _left,
        transform: const [1, 0, 0, 1, 0, 0],
      );
      final g37 = clipMaskWithSameClipEffectsSpec(g37d, _left);
      expect(g37, isNotNull);
      expect(g37!.blobHash, _maskHashA);
      expect(clipMaskSameClipEffectsActive(g37d, _left), isTrue);
    });

    test(
        'D4: fail-closed refusals and error codes kept for the G38 query (effect keyframes, mask keyframes, dual mask, singular / non-6 / non-finite transform, missing blob, wrong role)',
        () {
      const m = <num>[1, 0, 0, 1, 4, 0];
      final base = _edit(_transitionFixture('dissolve'),
              SetClipCrop(_left, {...identityCrop, 'left': 0.25}))
          .toJson();

      Map<String, dynamic> refuseCase(List<dynamic> t) =>
          _attachMask(base, _left, transform: t);
      for (final t in <List<dynamic>>[
        const [1, 2, 2, 4, 0, 0],
        const [1, 0, 0, 1],
      ]) {
        expect(() => clipMaskTransformWithSameClipEffectsSpec(refuseCase(t), _left),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: 'transform $t');
      }
      final nonFinite = refuseCase(m);
      (_maskOf(nonFinite, _left)['parameters'] as Map)['transform'] = [
        double.infinity, 0, 0, 1, 4, 0,
      ];
      expect(() => clipMaskTransformWithSameClipEffectsSpec(nonFinite, _left),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'));

      expect(
        () => clipMaskTransformWithSameClipEffectsSpec(
          _attachMask(base, _left, transform: m, keyframes: [
            {
              'id': 'g41-mkf',
              'param': 'invert',
              'localTime': {'n': '0', 'd': 1},
              'value': 1,
              'interpolation': 'hold',
              'easing': null,
            },
          ]),
          _left,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
        reason: 'mask keyframes',
      );

      final dual = _attachMask(
        _attachMask(base, _left, transform: m),
        _left,
        blobHash: _maskHashB,
        transform: m,
        effectId: 'g41-mask-2',
      );
      expect(() => clipMaskTransformWithSameClipEffectsSpec(dual, _left),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: 'dual mask');

      final ekf = jsonDecode(jsonEncode(base)) as Map<String, dynamic>;
      (ekf['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['type'] == 'crop')['keyframes'] = [
        {
          'id': 'g41-ekf',
          'param': 'left',
          'localTime': {'n': '0', 'd': 1},
          'value': 0.1,
          'interpolation': 'linear',
          'easing': null,
        },
      ];
      // PEC G47 migration (discovered during G47 regression; same model as
      // G47 plan §4.2): the document-layer G38 query does not know about
      // transitions and now admits non-identity mask.transform + keyframed
      // crop. Transition-leg refusal stays enforced by the SDK (G41 SDK
      // suite keeps refusing).
      final ekfDoc = _attachMask(ekf, _left, transform: m);
      expect(clipMaskTransformWithSameClipEffectsSpec(ekfDoc, _left), isNotNull,
          reason: 'G47 migrated effect keyframes: document layer admits');
      expect(clipMaskHasAnimatedSameClipEffects(ekfDoc, _left), isTrue,
          reason: 'G47 migrated effect keyframes: animated flag set');

      expect(
        () => clipMaskTransformWithSameClipEffectsSpec(
            _attachMask(base, _left, addBlob: false, transform: m), _left),
        _code('REF_NOT_FOUND'),
      );
      expect(
        () => clipMaskTransformWithSameClipEffectsSpec(
            _attachMask(base, _left, role: 'original', transform: m), _left),
        _code('RESOURCE_ROLE_MISMATCH'),
      );
    });

    test(
        'D5: G39 D4 and G37 D4 nt / nt2 semantics unchanged',
        () {
      final withNonIdCrop = _edit(
        _transitionFixture('dissolve'),
        SetClipCrop(_left, {...identityCrop, 'left': 0.25}),
      ).toJson();
      expect(
        () => clipMaskTransformSpec(
          _attachMask(withNonIdCrop, _left, transform: const [1, 0, 0, 1, 4, 0]),
          _left,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      final nt = _attachMask(
        _edit(
          _transitionFixture('wipe'),
          SetClipColorBasic(_left, {...identityColorBasic, 'exposureStops': 1.0}),
        ).toJson(),
        _left,
        transform: const [2, 0, 0, 1, 0, 0],
      );
      expect(
        () => clipMaskWithSameClipEffectsSpec(nt, _left),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      final nt2 = _attachMask(
        _transitionFixture('dissolve').toJson(),
        _right,
        transform: const [2, 0, 0, 1, 0, 0],
      );
      expect(
        () => clipMaskWithSameClipEffectsSpec(nt2, _right),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });
  });
}
