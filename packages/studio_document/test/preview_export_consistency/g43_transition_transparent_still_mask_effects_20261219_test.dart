import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G43 document-layer tests (D1-D5): single-track dissolve leg that is a
/// transparent still + identity-transform static mask + non-identity static
/// same-clip crop / transform2d / colorBasic. G43 does not change
/// packages/studio_document; these tests pin that the document layer already
/// admits the combination and keeps every refusal.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const _maskHashA =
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

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

int _serial = 0;
ProjectDocument _edit(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  newId: () => 'g43-edit-${_serial++}',
  nextVersion: (id) => '90',
);

const _left = 'g43-left';
const _right = 'g43-right';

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

void _makeStill(Map<String, dynamic> d, String clipId) {
  final assetId = (_clipById(d, clipId)['source'] as Map)['id'];
  final asset =
      (d['assets'] as List).cast<Map>().singleWhere((a) => a['id'] == assetId);
  asset['kind'] = 'image';
  // Both transition legs share the fixture's single video asset, so every
  // clip sourcing the now-image asset must drop its streamId.
  if (asset.containsKey('streams')) asset['streams'] = <dynamic>[];
  for (final t in d['sequences'][0]['tracks'] as List) {
    for (final i in (t as Map)['items'] as List) {
      final src = (i as Map)['source'];
      if (src is Map && src['id'] == assetId) src['streamId'] = null;
    }
  }
}

Map<String, dynamic> _attachMask(
  Map<String, dynamic> d,
  String clipId, {
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  List<dynamic>? keyframes,
}) {
  final blobs = d['blobs'] as List;
  if (!blobs.cast<Map>().any((b) => b['hash'] == _maskHashA)) {
    blobs.add({
      'hash': _maskHashA,
      'bytes': '100',
      'mime': 'image/png',
      'packagePath': 'assets/g43-mask.png',
      'role': 'mask',
    });
  }
  final eid = 'g43-mask-$clipId';
  (d['effects'] as List).add({
    'id': eid,
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'pluginVersion': '1.0.0',
    'enabled': true,
    'keyframes': keyframes ?? <dynamic>[],
    'extensions': <String, dynamic>{},
    'type': 'mask',
    'parameters': {
      'blobHash': _maskHashA,
      'transform': transform,
      'invert': false,
    },
  });
  (_clipById(d, clipId)['effectIds'] as List).add(eid);
  return d;
}

Map<String, dynamic> _leg(
  String kind,
  String clipId,
  List<EditOperation> Function(String cid) ops, {
  bool mask = true,
  bool still = true,
}) {
  var p = _transitionFixture(kind);
  for (final op in ops(clipId)) {
    p = _edit(p, op);
  }
  final d = p.toJson();
  if (still) _makeStill(d, clipId);
  return mask ? _attachMask(d, clipId) : d;
}

Map _maskOf(Map<String, dynamic> d, String clipId) => (d['effects'] as List)
    .cast<Map>()
    .firstWhere(
        (e) => e['type'] == 'mask' && (e['owner'] as Map)['id'] == clipId);

List<EditOperation> _crop(String c) =>
    [SetClipCrop(c, {...identityCrop, 'left': 0.25})];
List<EditOperation> _exposure(String c) =>
    [SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0})];
List<EditOperation> _none(String c) => [];

bool _eq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

const int _w = 16, _h = 8;

Uint8List _still() {
  final b = Uint8List(_w * _h * 4);
  for (var y = 0; y < _h; y++) {
    for (var x = 0; x < _w; x++) {
      final o = (y * _w + x) * 4;
      b[o] = (x * 37 + y * 11) % 256;
      b[o + 1] = (x * 91 + 20 + y * 5) % 256;
      b[o + 2] = (255 - x * 13 + y * 3) % 256;
      b[o + 3] = x < _w ~/ 4 ? 0 : (x < _w ~/ 2 ? 128 : 255);
    }
  }
  return b;
}

Uint8List _gray(int Function(int x, int y) f) => Uint8List.fromList([
      for (var y = 0; y < _h; y++)
        for (var x = 0; x < _w; x++) f(x, y),
    ]);

void _admitted(Map<String, dynamic> d, String clipId, String name) {
  final spec = clipMaskWithSameClipEffectsSpec(d, clipId);
  expect(spec, isNotNull, reason: name);
  expect(spec!.blobHash, _maskHashA, reason: name);
  expect(clipMaskSameClipEffectsActive(d, clipId), isTrue, reason: name);
  expect(isSkippableClipMask(d, _clipById(d, clipId), _maskOf(d, clipId)), isTrue,
      reason: name);
}

void main() {
  group('PEC G43 document layer: dissolve transparent still + identity mask + same-clip effects (D1-D5)', () {
    test('D1: dissolve, left leg transparent still + identity mask + crop left 0.25 admitted', () {
      final d = _leg('dissolve', _left, _crop);
      final asset = (d['assets'] as List).cast<Map>().singleWhere(
          (a) => a['id'] == (_clipById(d, _left)['source'] as Map)['id']);
      expect(asset['kind'], 'image');
      final pt =
          TimelineVideoGraph(ProjectDocument.fromJson(d)).sampleFrame(Q.of(1));
      expect(pt.secondary, isNotNull, reason: 'frame at cut is inside window');
      _admitted(d, _left, 'dissolve left crop');
    });

    test('D2: degeneration: all-255 non-invert mask + effects == resampleStillAlphaWithEffects; identity effects == G28 composeStillAlphaMaskCoverageLayer', () {
      final still = _still();
      final half = _gray((x, y) => x < _w ~/ 2 ? 0 : 255);
      final all255 = _gray((x, y) => 255);
      const fx = {
        'crop': {'left': 0.25, 'top': 0.0, 'right': 1.0, 'bottom': 1.0},
        'colorBasic': {'exposureStops': 0.5, 'contrast': 1.0, 'saturation': 1.0},
      };
      final masked = resampleStillAlphaMaskWithEffects(
        rgba: still, width: _w, height: _h,
        maskGray: all255, maskWidth: _w, maskHeight: _h,
        rasterEffects: fx,
      );
      final plain = resampleStillAlphaWithEffects(
        rgba: still, width: _w, height: _h,
        rasterEffects: fx,
      );
      expect(_eq(masked, plain), isTrue, reason: 'all-255 mask degenerates');

      final idFx = resampleStillAlphaMaskWithEffects(
        rgba: still, width: _w, height: _h,
        maskGray: half, maskWidth: _w, maskHeight: _h,
      );
      final g28 = composeStillAlphaMaskCoverageLayer(
        rgba: still, width: _w, height: _h,
        maskGray: half, maskWidth: _w, maskHeight: _h,
      );
      expect(_eq(idFx, g28), isTrue, reason: 'identity effects == G28');
    });

    test('D3: projectJsonWithIsolatedTransitionLeg removes the transition and keeps leg mask and crop', () {
      final time = Q.of(1);
      for (final legId in [_left, _right]) {
        final d = _leg('dissolve', legId, _crop);
        final before = jsonEncode(d);
        final pt = TimelineVideoGraph(ProjectDocument.fromJson(d)).sampleFrame(time);
        final leg = legId == _left ? pt : pt.secondary!;
        expect(leg.clipId, legId);
        final iso = projectJsonWithIsolatedTransitionLeg(d, leg: leg, time: time);
        expect(() => ProjectDocument.fromJson(iso), returnsNormally);
        final isoPt = TimelineVideoGraph(ProjectDocument.fromJson(iso)).sampleFrame(time);
        expect(isoPt.secondary, isNull, reason: '$legId isolated leg has no transition');
        final spec = clipMaskWithSameClipEffectsSpec(iso, legId);
        expect(spec, isNotNull, reason: legId);
        expect(spec!.blobHash, _maskHashA, reason: legId);
        expect(clipMaskSameClipEffectsActive(iso, legId), isTrue, reason: legId);
        final cropEff = (iso['effects'] as List)
            .cast<Map>()
            .where((e) => e['type'] == 'crop')
            .toList();
        expect(cropEff, isNotEmpty, reason: legId);
        expect((cropEff.first['parameters'] as Map)['left'], 0.25, reason: legId);
        expect(jsonEncode(d), before, reason: 'input unchanged');
      }
    });

    test('D4: right leg transparent still + identity mask + colorBasic exposure +1 admitted', () {
      final d = _leg('dissolve', _right, _exposure);
      _admitted(d, _right, 'dissolve right exposure');
    });

    test('D5: mask keyframes, effect keyframes, non-identity mask.transform stay refused by clipMaskWithSameClipEffectsSpec', () {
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
      // (see the G43 SDK suite, which keeps refusing transition legs).
      expect(clipMaskWithSameClipEffectsSpec(kc, _left), isNotNull,
          reason: 'G47 migrated crop keyframes: document layer admits');
      expect(clipMaskHasAnimatedSameClipEffects(kc, _left), isTrue,
          reason: 'G47 migrated crop keyframes: animated flag set');
      expect(isSkippableClipMask(kc, _clipById(kc, _left), _maskOf(kc, _left)),
          isTrue,
          reason: 'G47 migrated crop keyframes skippable at document layer');

      final km = _attachMask(_leg('dissolve', _right, _exposure, mask: false), _right,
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
      expect(() => clipMaskWithSameClipEffectsSpec(km, _right),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: 'mask keyframes');

      final nt = _attachMask(_leg('dissolve', _left, _crop, mask: false), _left,
          transform: [2, 0, 0, 1, 0, 0]);
      expect(() => clipMaskWithSameClipEffectsSpec(nt, _left),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: 'non-identity mask transform');
      final nid = _leg('dissolve', _left, _none);
      expect(clipMaskSameClipEffectsActive(nid, _left), isFalse);
    });
  });
}
