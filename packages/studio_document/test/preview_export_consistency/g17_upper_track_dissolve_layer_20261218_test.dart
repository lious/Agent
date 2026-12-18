import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import '../dissolve_test.dart' show dissolveFixture;

void main() {
  var serial = 100;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'g17-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  group('PEC G17 pure-Dart upper-track cross-dissolve coverage layer (D1-D8)', () {
    test('D1: isCrossDissolvePoint distinguishes dissolve from plain clip & all 8 named transitions', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final plain = TimelineVideoPoint('c1', 'a1', '1', Q.of(0));
      final dissolve = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);

      expect(isCrossDissolvePoint(plain), isFalse);
      expect(isCrossDissolvePoint(dissolve), isTrue);

      final half = Q(BigInt.one, BigInt.two);
      final luma = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null,
          LumaWipeSample(progress: half, softness: 0.1, invert: false));
      final push = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null,
          PushTransitionSample(progress: half, direction: 'left'));
      final slide = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));
      final wipe = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null,
          WipeTransitionSample(progress: half, direction: 'left'));
      final dip = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null,
          DipToColorTransitionSample(progress: half, colorRgb: const [0, 0, 0]));
      final iris = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null,
          IrisWipeTransitionSample(progress: half, mode: 'open'));
      final clock = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null,
          ClockWipeTransitionSample(progress: half, direction: 'cw'));
      final zoom = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null, null,
          ZoomTransitionSample(progress: half, mode: 'in'));

      for (final p in [luma, push, slide, wipe, dip, iris, clock, zoom]) {
        expect(isCrossDissolvePoint(p), isFalse);
      }
    });

    test('D2: projectJsonWithIsolatedTransitionLeg isolates left and right legs with exact sourceTime, transform2d, rasterEffects', () {
      var doc = dissolveFixture();
      doc = edit(
        doc,
        SetClipTransform('dissolve-left', {
          ...identityTransform2d,
          'translateX': 10.0,
          'translateY': -5.0,
          'scaleX': 0.5,
          'scaleY': 0.5,
        }),
      );
      doc = edit(
        doc,
        SetClipCrop('dissolve-right', {
          'left': 0.1,
          'right': 0.9,
          'top': 0.2,
          'bottom': 0.8,
        }),
      );
      doc = edit(
        doc,
        SetDissolve(
          'dissolve-left',
          'dissolve-right',
          Q(BigInt.one, BigInt.from(6)),
          Q(BigInt.one, BigInt.from(6)),
        ),
      );

      final json = doc.toJson();
      final graph = TimelineVideoGraph(doc);

      // Test both pre-cut (27/30 = 0.9s: right leg in handle) and post-cut (33/30 = 1.1s: left leg in handle).
      for (final time in [Q(BigInt.from(27), BigInt.from(30)), Q(BigInt.from(33), BigInt.from(30))]) {
        final pt = graph.sampleFrame(time);
        expect(isCrossDissolvePoint(pt), isTrue);

        final isoLJson = projectJsonWithIsolatedTransitionLeg(json, leg: pt, time: time);
        final isoL = TimelineVideoGraph(ProjectDocument.fromJson(isoLJson)).sampleFrame(time);
        expect(isoL.secondary, isNull);
        expect(isoL.assetId, pt.assetId);
        expect(isoL.sourceTime, pt.sourceTime);
        expect(isoL.transform2d, pt.transform2d);
        expect(isoL.rasterEffects, pt.rasterEffects);
        expect(isoL.opacityQ16, 65536);

        final rPt = pt.secondary!;
        final isoRJson = projectJsonWithIsolatedTransitionLeg(json, leg: rPt, time: time);
        final isoR = TimelineVideoGraph(ProjectDocument.fromJson(isoRJson)).sampleFrame(time);
        expect(isoR.secondary, isNull);
        expect(isoR.assetId, rPt.assetId);
        expect(isoR.sourceTime, rPt.sourceTime);
        expect(isoR.transform2d, rPt.transform2d);
        expect(isoR.rasterEffects, rPt.rasterEffects);
        expect(isoR.opacityQ16, 65536);
      }
    });

    test('D3: animated opacity/transform2d/crop keyframes on right leg are baked to static evaluated values at handle time without localTime shift', () {
      var doc = dissolveFixture();
      doc = edit(doc, SetOpacityKeyframe('dissolve-right', Q.of(0), 0.4));
      doc = edit(doc, SetOpacityKeyframe('dissolve-right', Q.of(1), 0.9));
      doc = edit(
        doc,
        SetTransformKeyframe('dissolve-right', Q.of(0), 'scaleX', 0.5),
      );
      doc = edit(
        doc,
        SetTransformKeyframe('dissolve-right', Q.of(1), 'scaleX', 1.0),
      );
      doc = edit(
        doc,
        SetRasterEffectKeyframe('dissolve-right', 'crop', Q.of(0), 'left', 0.1),
      );
      doc = edit(
        doc,
        SetRasterEffectKeyframe('dissolve-right', 'crop', Q.of(1), 'left', 0.4),
      );
      doc = edit(
        doc,
        SetDissolve(
          'dissolve-left',
          'dissolve-right',
          Q(BigInt.one, BigInt.from(6)),
          Q(BigInt.one, BigInt.from(6)),
        ),
      );

      final json = doc.toJson();
      final graph = TimelineVideoGraph(doc);
      // Sample in right clip handle region (27/30 = 0.9s < cut 1.0s).
      final time = Q(BigInt.from(27), BigInt.from(30));
      final pt = graph.sampleFrame(time);
      final rPt = pt.secondary!;

      final isoRJson = projectJsonWithIsolatedTransitionLeg(json, leg: rPt, time: time);
      final isoR = TimelineVideoGraph(ProjectDocument.fromJson(isoRJson)).sampleFrame(time);
      expect(isoR.opacityQ16, 65536);
      expect(isoR.transform2d, rPt.transform2d);
      expect(isoR.rasterEffects, rPt.rasterEffects);
      for (final e in (isoRJson['effects'] as List).cast<Map>()) {
        expect((e['keyframes'] as List), isEmpty);
      }
    });

    test('D4: negative sourceTime when expanding right leg handle throws HANDLE_UNAVAILABLE', () {
      final doc = dissolveFixture();
      final json = doc.toJson();
      // Force right clip sourceRange.start = 0 so expanding left into handle yields negative sourceTime.
      final right = (json['sequences'][0]['tracks'][0]['items'] as List)[1] as Map<String, dynamic>;
      right['sourceRange']['start'] = Q.of(0).toJson();
      final fakeRightLeg = TimelineVideoPoint(
        'dissolve-right',
        right['source']['id'] as String,
        right['source']['version'] as String,
        Q(BigInt.from(-3), BigInt.from(30)),
      );
      expect(
        () => projectJsonWithIsolatedTransitionLeg(
          json,
          leg: fakeRightLeg,
          time: Q(BigInt.from(27), BigInt.from(30)),
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'HANDLE_UNAVAILABLE'),
        ),
      );
    });

    test('D5: composeDissolveCoverageLayer at mixQ16=0 equals left and mixQ16=65536 equals right (oR=1)', () {
      final left = Uint8List.fromList([200, 50, 20, 255, 10, 20, 30, 0]);
      final right = Uint8List.fromList([30, 180, 220, 255, 90, 140, 210, 128]);

      final at0 = composeDissolveCoverageLayer(
        width: 2,
        height: 1,
        left: left,
        right: right,
        mixQ16: 0,
        rightOpacityQ16: 65536,
      );
      expect(at0.sublist(0, 4), [200, 50, 20, 255]);
      expect(at0[7], 0);

      final atFull = composeDissolveCoverageLayer(
        width: 2,
        height: 1,
        left: left,
        right: right,
        mixQ16: 65536,
        rightOpacityQ16: 65536,
      );
      expect(atFull.sublist(0, 4), [30, 180, 220, 255]);
      expect(atFull.sublist(4, 8), [90, 140, 210, 128]);
    });

    test('D6: composeDissolveCoverageLayer on fully-covered pixels matches native linear-light dissolve formula (delta <= 1)', () {
      final left = Uint8List.fromList([240, 40, 80, 255]);
      final right = Uint8List.fromList([20, 210, 160, 255]);
      const mixQ16 = 21845;
      final x = mixQ16 / 65536.0;

      final out = composeDissolveCoverageLayer(
        width: 1,
        height: 1,
        left: left,
        right: right,
        mixQ16: mixQ16,
        rightOpacityQ16: 65536,
      );
      expect(out[3], 255);
      for (var c = 0; c < 3; c++) {
        final expected = encodeBt709(
          (1.0 - x) * decodeBt709(left[c]) + x * decodeBt709(right[c]),
        );
        expect((out[c] - expected).abs(), lessThanOrEqualTo(1));
      }
    });

    test('D7: PiP uncovered pixel (CL=0, CR=255) has outC=0 at x=0 and monotonically increases with mixQ16', () {
      final left = Uint8List.fromList([0, 0, 0, 0]);
      final right = Uint8List.fromList([40, 200, 60, 255]);

      var prevC = -1;
      for (final mix in [0, 16384, 32768, 49152, 65536]) {
        final out = composeDissolveCoverageLayer(
          width: 1,
          height: 1,
          left: left,
          right: right,
          mixQ16: mix,
          rightOpacityQ16: 65536,
        );
        if (mix == 0) {
          expect(out[3], 0);
        } else {
          expect(out[3], greaterThan(prevC));
        }
        prevC = out[3];
      }
      expect(prevC, 255);
    });

    test('D8: size mismatch throws S5_TRACK_STACK_SIZE_MISMATCH and invalid mixQ16 throws DISSOLVE_POINT_INVALID', () {
      final ok = Uint8List(4);
      final bad = Uint8List(8);
      expect(
        () => composeDissolveCoverageLayer(
          width: 1,
          height: 1,
          left: ok,
          right: bad,
          mixQ16: 32768,
          rightOpacityQ16: 65536,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'S5_TRACK_STACK_SIZE_MISMATCH'),
        ),
      );
      for (final badMix in [-1, 65537]) {
        expect(
          () => composeDissolveCoverageLayer(
            width: 1,
            height: 1,
            left: ok,
            right: ok,
            mixQ16: badMix,
            rightOpacityQ16: 65536,
          ),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'DISSOLVE_POINT_INVALID'),
          ),
        );
      }
    });
  });
}
