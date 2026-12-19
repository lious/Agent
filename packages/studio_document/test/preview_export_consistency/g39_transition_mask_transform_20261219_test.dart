import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G39 document-layer tests (D1-D5): non-identity, invertible, static
/// mask.transform (with same-clip effects identity / absent) on a leg inside
/// dissolve and 8 non-dissolve transition windows. G39 does not modify
/// packages/studio_document product code; these tests pin that the document
/// layer already admits the combination, preserves the non-identity transform
/// in isolated transition leg projects, and keeps every refusal / error code.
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
      newId: () => 'g39-edit-${_serial++}',
      nextVersion: (id) => '90',
    );

const _left = 'g39-left';
const _right = 'g39-right';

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
        'packagePath': 'assets/g39-mask.png',
        'role': role,
      });
    }
  }
  final eid = effectId ?? 'g39-mask-$clipId';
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

void main() {
  group('PEC G39 transition-window non-identity mask.transform (D1-D5)', () {
    test(
        'D1: dissolve and 8 non-dissolve transitions admit left/right leg non-identity mask.transform; clipMaskSpec still refuses',
        () {
      const m = <num>[1, 0, 0, 1, 4, 0];
      for (final kind in _allTransitions) {
        for (final legId in [_left, _right]) {
          var p = _transitionFixture(kind);
          if (legId == _right) {
            // Identity same-clip crop must still be admitted by G36/G39.
            p = _edit(p, SetClipCrop(legId, {...identityCrop}));
          }
          final d = _attachMask(
            p.toJson(),
            legId,
            transform: m,
            invert: legId == _right,
          );
          final pt =
              TimelineVideoGraph(ProjectDocument.fromJson(d)).sampleFrame(Q.of(1));
          expect(pt.secondary, isNotNull, reason: '$kind at cut');

          final spec = clipMaskTransformSpec(d, legId);
          expect(spec, isNotNull, reason: '$kind $legId');
          expect(spec!.blobHash, _maskHashA, reason: '$kind $legId');
          expect(spec.invert, legId == _right, reason: '$kind $legId');
          expect(spec.transform, [1.0, 0.0, 0.0, 1.0, 4.0, 0.0],
              reason: '$kind $legId');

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
          expect(
            () => clipMaskSpec(d, legId),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: '$kind $legId clipMaskSpec must still refuse',
          );
        }
      }
    });

    test(
        'D2: projectJsonWithIsolatedTransitionLeg preserves mask, blobHash, invert and non-identity transform',
        () {
      final time = Q.of(1);
      const m = <num>[2, 0, 0, 1, 3, -1];
      for (final kind in ['dissolve', 'wipe', 'lumaWipe']) {
        for (final legId in [_left, _right]) {
          final d = _attachMask(
            _transitionFixture(kind).toJson(),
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

          final orig = clipMaskTransformSpec(d, legId)!;
          final isoSpec = clipMaskTransformSpec(iso, legId);
          expect(isoSpec, isNotNull, reason: '$kind $legId');
          expect(isoSpec!.blobHash, orig.blobHash, reason: '$kind $legId');
          expect(isoSpec.invert, orig.invert, reason: '$kind $legId');
          expect(isoSpec.transform, orig.transform, reason: '$kind $legId');
          expect(jsonEncode(d), before, reason: 'input unchanged');
        }
      }
    });

    test(
        'D3: degeneration - identity transform returns null for clipMaskTransformSpec and G26 spec for clipMaskSpec; no mask returns null for both',
        () {
      final base = _transitionFixture('dissolve').toJson();
      expect(clipMaskTransformSpec(base, _left), isNull);
      expect(clipMaskSpec(base, _left), isNull);

      final idMask = _attachMask(
        base,
        _left,
        transform: const [1, 0, 0, 1, 0, 0],
      );
      expect(clipMaskTransformSpec(idMask, _left), isNull);
      final g26 = clipMaskSpec(idMask, _left);
      expect(g26, isNotNull);
      expect(g26!.blobHash, _maskHashA);
      expect(g26.invert, isFalse);
    });

    test(
        'D4: fail-closed refusals and error codes kept (singular, non-6, non-finite, keyframes, dual mask, non-identity effect, missing blob, wrong role)',
        () {
      final base = _transitionFixture('dissolve').toJson();

      // Singular matrix
      expect(
        () => clipMaskTransformSpec(
          _attachMask(base, _left, transform: const [1, 2, 2, 4, 0, 0]),
          _left,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Non-6-element transform
      expect(
        () => clipMaskTransformSpec(
          _attachMask(base, _left, transform: const [1, 0, 0, 1]),
          _left,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Non-finite value (injected directly in-memory after JSON clone)
      final nonFinite = _attachMask(base, _left, transform: const [1, 0, 0, 1, 4, 0]);
      (_maskOf(nonFinite, _left)['parameters'] as Map)['transform'] = [
        double.nan,
        0,
        0,
        1,
        4,
        0,
      ];
      expect(
        () => clipMaskTransformSpec(nonFinite, _left),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Mask keyframes
      expect(
        () => clipMaskTransformSpec(
          _attachMask(
            base,
            _left,
            transform: const [1, 0, 0, 1, 4, 0],
            keyframes: [
              {
                'id': 'g39-mkf',
                'param': 'invert',
                'localTime': {'n': '0', 'd': 1},
                'value': 1,
                'interpolation': 'hold',
                'easing': null,
              },
            ],
          ),
          _left,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Dual mask
      final dual = _attachMask(
        _attachMask(base, _left, transform: const [1, 0, 0, 1, 4, 0]),
        _left,
        blobHash: _maskHashB,
        transform: const [1, 0, 0, 1, 4, 0],
        effectId: 'g39-mask-2',
      );
      expect(
        () => clipMaskTransformSpec(dual, _left),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Effect keyframes
      final withCrop = _edit(
        _transitionFixture('wipe'),
        SetClipCrop(_left, {...identityCrop, 'left': 0.0}),
      ).toJson();
      (withCrop['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['type'] == 'crop')['keyframes'] = [
        {
          'id': 'g39-ekf',
          'param': 'left',
          'localTime': {'n': '0', 'd': 1},
          'value': 0.1,
          'interpolation': 'linear',
          'easing': null,
        },
      ];
      expect(
        () => clipMaskTransformSpec(
          _attachMask(withCrop, _left, transform: const [1, 0, 0, 1, 4, 0]),
          _left,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );

      // Non-identity same-clip static effect -> clipMaskTransformSpec refuses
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

      // Missing blob -> REF_NOT_FOUND
      expect(
        () => clipMaskTransformSpec(
          _attachMask(base, _left, addBlob: false, transform: const [1, 0, 0, 1, 4, 0]),
          _left,
        ),
        _code('REF_NOT_FOUND'),
      );

      // Wrong role -> RESOURCE_ROLE_MISMATCH
      expect(
        () => clipMaskTransformSpec(
          _attachMask(base, _left, role: 'original', transform: const [1, 0, 0, 1, 4, 0]),
          _left,
        ),
        _code('RESOURCE_ROLE_MISMATCH'),
      );
    });

    test(
        'D5: G37 D4 nt / nt2 semantics unchanged - clipMaskWithSameClipEffectsSpec still refuses non-identity transform',
        () {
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
