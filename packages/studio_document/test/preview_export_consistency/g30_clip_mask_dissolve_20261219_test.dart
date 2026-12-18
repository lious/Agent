import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G30 document-layer tests (D1-D6): clip mask inside dissolve transition
/// windows. Pure Dart, no native library.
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

/// Two sequential clips 'dissolve-left' [0,1) and 'dissolve-right' [1,2)
/// with 0.5s handles (same layout as dissolve_test.dart fixture).
ProjectDocument _dissolveFixture({bool dissolve = true}) {
  final d = _base();
  final s = d['sequences'][0], t = s['tracks'][0], left = t['items'][0];
  left['id'] = 'dissolve-left';
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(1, 2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  final right = jsonDecode(jsonEncode(left)) as Map<String, dynamic>;
  right['id'] = 'dissolve-right';
  right['timelineRange']['start'] = Q.of(1).toJson();
  right['sourceRange']['start'] = Q.of(1).toJson();
  t['items'] = [left, right];
  s['duration'] = Q.of(2).toJson();
  var p = ProjectDocument.fromJson(d);
  if (dissolve) {
    p = applyEdit(
      p,
      SetDissolve(
        'dissolve-left',
        'dissolve-right',
        Q(BigInt.one, BigInt.from(6)),
        Q(BigInt.one, BigInt.from(6)),
      ),
      newId: () => 'g30-dissolve',
      nextVersion: (_) => '90',
    );
  }
  return p;
}

Map<String, dynamic> _maskEffect(String clipId, String id, String blobHash) => {
  'id': id,
  'version': '1',
  'owner': {'kind': 'clip', 'id': clipId},
  'pluginVersion': '1.0.0',
  'enabled': true,
  'keyframes': <dynamic>[],
  'extensions': <String, dynamic>{},
  'type': 'mask',
  'parameters': {
    'blobHash': blobHash,
    'transform': [1, 0, 0, 1, 0, 0],
    'invert': false,
  },
};

Map _clipById(Map<String, dynamic> d, String id) {
  for (final i in d['sequences'][0]['tracks'][0]['items'] as List) {
    if ((i as Map)['id'] == id) return i;
  }
  throw StateError(id);
}

/// Adds mask blobs + clip mask effects. [leftHash]/[rightHash] null = no mask.
Map<String, dynamic> _withMasks(
  Map<String, dynamic> d, {
  String? leftHash,
  String? rightHash,
}) {
  final blobs = d['blobs'] as List;
  final effects = d['effects'] as List;
  final added = <String>{};
  void addBlob(String h) {
    if (!added.add(h)) return;
    blobs.add({
      'hash': h,
      'bytes': '100',
      'mime': 'image/png',
      'packagePath': 'assets/g30-mask-${h.substring(7, 11)}.png',
      'role': 'mask',
    });
  }

  if (leftHash != null) {
    addBlob(leftHash);
    effects.add(_maskEffect('dissolve-left', 'g30-mask-l', leftHash));
    (_clipById(d, 'dissolve-left')['effectIds'] as List).add('g30-mask-l');
  }
  if (rightHash != null) {
    addBlob(rightHash);
    effects.add(_maskEffect('dissolve-right', 'g30-mask-r', rightHash));
    (_clipById(d, 'dissolve-right')['effectIds'] as List).add('g30-mask-r');
  }
  return d;
}

Uint8List _ramp(int w, int h, int seed) {
  final b = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    b[i * 4] = (i * 37 + seed) % 256;
    b[i * 4 + 1] = (i * 91 + 20 + seed * 3) % 256;
    b[i * 4 + 2] = (255 - i * 13 + seed * 5) % 256;
    b[i * 4 + 3] = 255;
  }
  return b;
}

Uint8List _half(int w, int h) => Uint8List.fromList([
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x < w ~/ 2 ? 0 : 255,
]);

Uint8List _gradient(int w, int h) => Uint8List.fromList([
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) (x * 255) ~/ (w - 1),
]);

int _handBlack(int l, int r, double x) =>
    encodeBt709((1 - x) * decodeBt709(l) + x * decodeBt709(r));

void main() {
  const w = 16, h = 4;

  group('PEC G30 clip mask inside dissolve windows document layer (D1-D6)', () {
    test('D1: black-composite dissolve matches scene-linear hand calc; endpoints; alpha 255; not encoded-domain mix', () {
      final left = _ramp(w, h, 1);
      final right = _ramp(w, h, 9);
      final mid = composeClipMaskDissolveBlackComposite(
        width: w,
        height: h,
        left: left,
        right: right,
        mixQ16: 32768,
      );
      final enc = Uint8List(w * h * 4);
      var maxVsEncoded = 0;
      for (var i = 0; i < w * h; i++) {
        final o = i * 4;
        for (var ch = 0; ch < 3; ch++) {
          expect(mid[o + ch], _handBlack(left[o + ch], right[o + ch], 0.5),
              reason: 'pixel $i ch $ch');
          enc[o + ch] = ((left[o + ch] + right[o + ch]) / 2).round();
          final dd = (mid[o + ch] - enc[o + ch]).abs();
          if (dd > maxVsEncoded) maxVsEncoded = dd;
        }
        expect(mid[o + 3], 255);
      }
      print('G30 D1 max delta scene-linear vs encoded-domain mix = $maxVsEncoded');
      expect(maxVsEncoded, greaterThan(3),
          reason: 'blend must happen in scene-linear light');

      final x0 = composeClipMaskDissolveBlackComposite(
          width: w, height: h, left: left, right: right, mixQ16: 0);
      final x1 = composeClipMaskDissolveBlackComposite(
          width: w, height: h, left: left, right: right, mixQ16: 65536);
      var d0 = 0, d1 = 0;
      for (var i = 0; i < left.length; i++) {
        final a = (x0[i] - left[i]).abs();
        final b = (x1[i] - right[i]).abs();
        if (a > d0) d0 = a;
        if (b > d1) d1 = b;
      }
      print('G30 D1 mixQ16=0 maxDelta vs left = $d0; mixQ16=65536 maxDelta vs right = $d1');
      expect(d0, lessThanOrEqualTo(1));
      expect(d1, lessThanOrEqualTo(1));

      // Quarter mix too.
      final q = composeClipMaskDissolveBlackComposite(
          width: w, height: h, left: left, right: right, mixQ16: 16384);
      for (var i = 0; i < w * h; i++) {
        for (var ch = 0; ch < 3; ch++) {
          expect(q[i * 4 + ch],
              _handBlack(left[i * 4 + ch], right[i * 4 + ch], 0.25));
        }
      }
    });

    test('D2: parameter validation codes', () {
      final a = _ramp(w, h, 1);
      expect(
          () => composeClipMaskDissolveBlackComposite(
              width: 0, height: h, left: a, right: a, mixQ16: 0),
          _code('FRAME_SIZE_LIMIT'));
      expect(
          () => composeClipMaskDissolveBlackComposite(
              width: w, height: -1, left: a, right: a, mixQ16: 0),
          _code('FRAME_SIZE_LIMIT'));
      expect(
          () => composeClipMaskDissolveBlackComposite(
              width: w,
              height: h,
              left: a.sublist(0, a.length - 4),
              right: a,
              mixQ16: 0),
          _code('S5_TRACK_STACK_SIZE_MISMATCH'));
      expect(
          () => composeClipMaskDissolveBlackComposite(
              width: w,
              height: h,
              left: a,
              right: Uint8List(a.length + 4),
              mixQ16: 0),
          _code('S5_TRACK_STACK_SIZE_MISMATCH'));
      expect(
          () => composeClipMaskDissolveBlackComposite(
              width: w, height: h, left: a, right: a, mixQ16: -1),
          _code('DISSOLVE_POINT_INVALID'));
      expect(
          () => composeClipMaskDissolveBlackComposite(
              width: w, height: h, left: a, right: a, mixQ16: 65537),
          _code('DISSOLVE_POINT_INVALID'));
    });

    test('D3: per-leg black-composite mask then black dissolve', () {
      final left = _ramp(w, h, 2);
      final right = _ramp(w, h, 7);
      final half = _half(w, h);
      final maskedLeft = applyClipMaskToBlackComposite(
        rgba: left,
        width: w,
        height: h,
        maskGray: half,
        maskWidth: w,
        maskHeight: h,
        invert: false,
      );
      final out = composeClipMaskDissolveBlackComposite(
        width: w,
        height: h,
        left: maskedLeft,
        right: right,
        mixQ16: 32768,
      );
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = y * w + x;
          final o = i * 4;
          for (var ch = 0; ch < 3; ch++) {
            final expectV = half[i] == 0
                ? _handBlack(0, right[o + ch], 0.5)
                : _handBlack(left[o + ch], right[o + ch], 0.5);
            expect(out[o + ch], expectV, reason: 'x=$x y=$y ch=$ch');
          }
          expect(out[o + 3], 255);
        }
      }
    });

    test('D4: per-leg coverage mask then coverage dissolve', () {
      final left = _ramp(w, h, 3);
      final right = _ramp(w, h, 5);
      final grad = _gradient(w, h);
      final maskedLeft = applyClipMaskToCoverageLayer(
        rgba: left,
        width: w,
        height: h,
        maskGray: grad,
        maskWidth: w,
        maskHeight: h,
        invert: false,
      );
      final out = composeDissolveCoverageLayer(
        width: w,
        height: h,
        left: maskedLeft,
        right: right,
        mixQ16: 32768,
        rightOpacityQ16: 65536,
      );
      var maxD = 0;
      for (var i = 0; i < w * h; i++) {
        final o = i * 4;
        final cL = maskedLeft[o + 3] / 255.0;
        if (grad[i] == 0) expect(maskedLeft[o + 3], 0);
        final cOut = 0.5 * cL + 0.5 * 1.0;
        final expC = (cOut * 255).round();
        final dc = (out[o + 3] - expC).abs();
        if (dc > maxD) maxD = dc;
        for (var ch = 0; ch < 3; ch++) {
          final m = 0.5 * decodeBt709(maskedLeft[o + ch]) * cL +
              0.5 * decodeBt709(right[o + ch]);
          final e = encodeBt709(m / cOut);
          final dd = (out[o + ch] - e).abs();
          if (dd > maxD) maxD = dd;
        }
      }
      print('G30 D4 coverage dissolve maxDelta vs hand calc = $maxD');
      expect(maxD, lessThanOrEqualTo(1));
      final oL = ((h ~/ 2) * w + 1) * 4 + 3;
      final oR = ((h ~/ 2) * w + w - 2) * 4 + 3;
      expect(out[oL], lessThan(out[oR]));
    });

    test('D5: isolating a leg prunes the other leg unreferenced mask blob; shared blob kept; input unchanged', () {
      final time = Q.of(1); // cut at 1.0 s in this fixture

      // Different blobs on the two legs.
      final diff = _withMasks(_dissolveFixture().toJson(),
          leftHash: _maskHashA, rightHash: _maskHashB);
      final diffBefore = jsonEncode(diff);
      final doc = ProjectDocument.fromJson(diff);
      final pt = TimelineVideoGraph(doc).sampleFrame(time);
      expect(isCrossDissolvePoint(pt), isTrue);

      final isoL = projectJsonWithIsolatedTransitionLeg(diff, leg: pt, time: time);
      final hashesL = [for (final b in isoL['blobs'] as List) (b as Map)['hash']];
      expect(hashesL, contains(_maskHashA));
      expect(hashesL, isNot(contains(_maskHashB)),
          reason: 'right leg mask blob must be pruned from left leg copy');
      expect(() => ProjectDocument.fromJson(isoL), returnsNormally);
      expect(clipMaskSpec(isoL, 'dissolve-left')!.blobHash, _maskHashA);

      final isoR = projectJsonWithIsolatedTransitionLeg(diff,
          leg: pt.secondary!, time: time);
      final hashesR = [for (final b in isoR['blobs'] as List) (b as Map)['hash']];
      expect(hashesR, contains(_maskHashB));
      expect(hashesR, isNot(contains(_maskHashA)));
      expect(() => ProjectDocument.fromJson(isoR), returnsNormally);
      expect(clipMaskSpec(isoR, 'dissolve-right')!.blobHash, _maskHashB);
      expect(jsonEncode(diff), diffBefore, reason: 'input JSON must not change');

      // One leg only.
      for (final only in ['left', 'right']) {
        final one = _withMasks(_dissolveFixture().toJson(),
            leftHash: only == 'left' ? _maskHashA : null,
            rightHash: only == 'right' ? _maskHashB : null);
        final p1 = TimelineVideoGraph(ProjectDocument.fromJson(one)).sampleFrame(time);
        for (final leg in [p1, p1.secondary!]) {
          final iso = projectJsonWithIsolatedTransitionLeg(one, leg: leg, time: time);
          expect(() => ProjectDocument.fromJson(iso), returnsNormally,
              reason: 'only $only leg masked, isolating ${leg.clipId}');
        }
      }

      // Shared blob: kept when isolating either leg.
      final shared = _withMasks(_dissolveFixture().toJson(),
          leftHash: _maskHashA, rightHash: _maskHashA);
      final ps = TimelineVideoGraph(ProjectDocument.fromJson(shared)).sampleFrame(time);
      for (final leg in [ps, ps.secondary!]) {
        final iso = projectJsonWithIsolatedTransitionLeg(shared, leg: leg, time: time);
        final hs = [for (final b in iso['blobs'] as List) (b as Map)['hash']];
        expect(hs, contains(_maskHashA), reason: 'shared blob kept');
        expect(() => ProjectDocument.fromJson(iso), returnsNormally);
      }

    });

    test('D6: isCrossDissolvePoint classification; clipMaskSpec reads right leg independently', () {
      final sec = TimelineVideoPoint('dissolve-right', 'a2', '1', Q.of(0));
      final plain = TimelineVideoPoint('dissolve-left', 'a1', '1', Q.of(0));
      final dissolve = TimelineVideoPoint(
          'dissolve-left', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
      expect(isCrossDissolvePoint(plain), isFalse);
      expect(isCrossDissolvePoint(dissolve), isTrue);
      final half = Q(BigInt.one, BigInt.two);
      final wipe = TimelineVideoPoint('dissolve-left', 'a1', '1', Q.of(0), 65536,
          null, sec, 0, null, null, null, null,
          WipeTransitionSample(progress: half, direction: 'left'));
      final push = TimelineVideoPoint('dissolve-left', 'a1', '1', Q.of(0), 65536,
          null, sec, 0, null, null,
          PushTransitionSample(progress: half, direction: 'left'));
      expect(isCrossDissolvePoint(wipe), isFalse);
      expect(isCrossDissolvePoint(push), isFalse);

      final d = _withMasks(_dissolveFixture().toJson(), rightHash: _maskHashB);
      expect(clipMaskSpec(d, 'dissolve-left'), isNull);
      expect(clipMaskSpec(d, 'dissolve-right')!.blobHash, _maskHashB);
    });
  });
}
