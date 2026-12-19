import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G32 document-layer tests (D1-D5): clip mask inside the 8 non-dissolve
/// transition windows. Pure Dart, no native library.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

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

ProjectDocument _twoClipFixture(EditOperation transition) {
  final d = _base();
  final s = d['sequences'][0], t = s['tracks'][0], left = t['items'][0];
  left['id'] = 'g32-left';
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(1, 2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  final right = jsonDecode(jsonEncode(left)) as Map<String, dynamic>;
  right['id'] = 'g32-right';
  right['timelineRange']['start'] = Q.of(1).toJson();
  right['sourceRange']['start'] = Q.of(1).toJson();
  t['items'] = [left, right];
  s['duration'] = Q.of(2).toJson();
  var p = ProjectDocument.fromJson(d);
  p = applyEdit(
    p,
    transition,
    newId: () => 'g32-tr',
    nextVersion: (_) => '90',
  );
  return p;
}

Uint8List _solidCoverage(int w, int h, int r, int g, int b, [int a = 255]) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

Uint8List _leftHalfZeroMask(int w, int h) {
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      out[y * w + x] = x < w ~/ 2 ? 0 : 255;
    }
  }
  return out;
}

List<int> _px(Uint8List rgba, int w, int x, int y) {
  final o = (y * w + x) * 4;
  return [rgba[o], rgba[o + 1], rgba[o + 2], rgba[o + 3]];
}

void main() {
  group('PEC G32 document layer: composeCoverageLayerOverBlack & non-dissolve mask math', () {
    test('D1: composeCoverageLayerOverBlack C=255 unchanged, C=0 black alpha 255, intermediate matches linear-light math', () {
      const w = 4, h = 1;
      final input = Uint8List.fromList([
        200, 120, 40, 255, // C = 255: byte-exact unchanged
        200, 120, 40, 0, // C = 0: black, alpha 255
        200, 120, 40, 128, // C = 128: linear-light attenuation
        64, 180, 250, 64, // C = 64: linear-light attenuation
      ]);
      final out = composeCoverageLayerOverBlack(
        rgba: input,
        width: w,
        height: h,
      );
      expect(_px(out, w, 0, 0), [200, 120, 40, 255]);
      expect(_px(out, w, 1, 0), [0, 0, 0, 255]);
      for (final x in [2, 3]) {
        final c = input[x * 4 + 3] / 255.0;
        final got = _px(out, w, x, 0);
        expect(got[3], 255);
        for (var ch = 0; ch < 3; ch++) {
          final want = encodeBt709(decodeBt709(input[x * 4 + ch]) * c);
          expect((got[ch] - want).abs(), lessThanOrEqualTo(1),
              reason: 'x=$x ch=$ch got=${got[ch]} want=$want');
        }
      }
    });

    test('D2: composeCoverageLayerOverBlack parameter validation', () {
      expect(
        () => composeCoverageLayerOverBlack(
          rgba: Uint8List(4),
          width: 0,
          height: 1,
        ),
        _code('FRAME_SIZE_LIMIT'),
      );
      expect(
        () => composeCoverageLayerOverBlack(
          rgba: Uint8List(4),
          width: 1,
          height: 0,
        ),
        _code('FRAME_SIZE_LIMIT'),
      );
      expect(
        () => composeCoverageLayerOverBlack(
          rgba: Uint8List(12),
          width: 2,
          height: 2,
        ),
        _code('S5_TRACK_STACK_SIZE_MISMATCH'),
      );
    });

    test('D3: per-leg coverage mask + composeWipeCoverageLayer + composeCoverageLayerOverBlack', () {
      const w = 16, h = 4;
      final leftRaw = _solidCoverage(w, h, 240, 20, 10);
      final rightRaw = _solidCoverage(w, h, 10, 220, 30);
      final mask = _leftHalfZeroMask(w, h);
      final leftMasked = applyClipMaskToCoverageLayer(
        rgba: leftRaw,
        width: w,
        height: h,
        maskGray: mask,
        maskWidth: w,
        maskHeight: h,
        invert: false,
      );
      // direction='left' at progress=0.25 (boundary=4): incoming (right) occupies x < 4,
      // outgoing (left) occupies x >= 4.
      final wiped = composeWipeCoverageLayer(
        width: w,
        height: h,
        left: leftMasked,
        right: rightRaw,
        progress: 0.25,
        direction: 'left',
        rightOpacityQ16: 65536,
      );
      final black = composeCoverageLayerOverBlack(
        rgba: wiped,
        width: w,
        height: h,
      );
      // x=2 (< 4) selects right leg -> green
      expect(_px(black, w, 2, 1), [10, 220, 30, 255]);
      // x=6 (>= 4, < 8) selects left leg where mask=0 -> black
      expect(_px(black, w, 6, 1), [0, 0, 0, 255]);
      // x=12 (>= 8) selects left leg where mask=255 -> red
      expect(_px(black, w, 12, 1), [240, 20, 10, 255]);
    });

    test('D4: per-leg coverage mask + composePushCoverageLayer moves mask with owning leg', () {
      const w = 16, h = 4;
      final leftRaw = _solidCoverage(w, h, 240, 20, 10);
      final rightRaw = _solidCoverage(w, h, 10, 220, 30);
      // Right leg has left-half (x < 8) masked to 0, right-half (x >= 8) unmasked.
      final mask = _leftHalfZeroMask(w, h);
      final rightMasked = applyClipMaskToCoverageLayer(
        rgba: rightRaw,
        width: w,
        height: h,
        maskGray: mask,
        maskWidth: w,
        maskHeight: h,
        invert: false,
      );
      // direction='left' at progress=0.5: right leg enters from right, occupying
      // canvas x in [8, 16) with source sx = x - 8 in [0, 8), which is masked!
      final pushed = composePushCoverageLayer(
        width: w,
        height: h,
        left: leftRaw,
        right: rightMasked,
        progress: 0.5,
        direction: 'left',
        rightOpacityQ16: 65536,
      );
      final black = composeCoverageLayerOverBlack(
        rgba: pushed,
        width: w,
        height: h,
      );
      // Left half shows unmasked outgoing (left) leg shifted left -> red
      expect(_px(black, w, 2, 1), [240, 20, 10, 255]);
      // Right half shows incoming (right) leg's source x in [0, 8), which is masked -> black!
      expect(_px(black, w, 10, 1), [0, 0, 0, 255]);
      expect(_px(black, w, 14, 1), [0, 0, 0, 255]);
    });

    test('D5: lumaWipe / zoom / dipToColor with masked legs + isCrossDissolvePoint false for all 8 non-dissolve transitions', () {
      const w = 8, h = 4;
      final leftRaw = _solidCoverage(w, h, 220, 30, 20);
      final rightRaw = _solidCoverage(w, h, 20, 210, 230);
      final mask = _leftHalfZeroMask(w, h);
      final leftMasked = applyClipMaskToCoverageLayer(
        rgba: leftRaw,
        width: w,
        height: h,
        maskGray: mask,
        maskWidth: w,
        maskHeight: h,
        invert: false,
      );
      final rightMasked = applyClipMaskToCoverageLayer(
        rgba: rightRaw,
        width: w,
        height: h,
        maskGray: mask,
        maskWidth: w,
        maskHeight: h,
        invert: false,
      );

      // lumaWipe: masked right leg (x < 4) has RGB cleared to 0 (luma=0),
      // while unmasked right leg (x >= 4) has high luma.
      final lumaCov = composeLumaWipeCoverageLayer(
        width: w,
        height: h,
        left: leftRaw,
        right: rightMasked,
        progress: 0.5,
        softness: 0.1,
        invert: false,
        rightOpacityQ16: 65536,
      );
      final lumaBlack = composeCoverageLayerOverBlack(
        rgba: lumaCov,
        width: w,
        height: h,
      );
      expect(lumaBlack.length, w * h * 4);
      // At x=6 (right leg unmasked, high luma > 0.5): selects right leg (cyan) or left per rule;
      // at x=1 (right leg masked, luma=0 < 0.5): selects different leg than high-luma x=6.
      expect(_px(lumaBlack, w, 1, 1), isNot(equals(_px(lumaBlack, w, 6, 1))));

      // dipToColor phase 1 (progress=0.25, u=0.5) with black dip color [0,0,0]:
      // left masked to 0 at x=1 -> pure dip color (black);
      // left unmasked at x=6 -> 50% linear blend with black.
      final dipCov = composeDipToColorCoverageLayer(
        width: w,
        height: h,
        left: leftMasked,
        right: rightRaw,
        progress: 0.25,
        colorRgb: const [0, 0, 0],
        rightOpacityQ16: 65536,
      );
      final dipBlack = composeCoverageLayerOverBlack(
        rgba: dipCov,
        width: w,
        height: h,
      );
      expect(_px(dipBlack, w, 1, 1), [0, 0, 0, 255]);
      final wantR = encodeBt709(0.5 * decodeBt709(220));
      expect((_px(dipBlack, w, 6, 1)[0] - wantR).abs(), lessThanOrEqualTo(1));

      // zoom: masked left leg + unmasked right leg produces valid opaque black composite.
      final zoomCov = composeZoomCoverageLayer(
        width: w,
        height: h,
        left: leftMasked,
        right: rightRaw,
        progress: 0.5,
        mode: zoomTransitionDefaultMode,
        rightOpacityQ16: 65536,
      );
      final zoomBlack = composeCoverageLayerOverBlack(
        rgba: zoomCov,
        width: w,
        height: h,
      );
      expect(_px(zoomBlack, w, 1, 1)[3], 255);
      expect(_px(zoomBlack, w, 6, 1)[3], 255);

      // isCrossDissolvePoint must be false for all 8 non-dissolve transitions.
      final b = Q(BigInt.one, BigInt.from(6));
      final ops = <String, EditOperation>{
        'wipe': SetWipeTransition('g32-left', 'g32-right', b, b),
        'push': SetPushTransition('g32-left', 'g32-right', b, b),
        'slide': SetSlideTransition('g32-left', 'g32-right', b, b),
        'dipToColor': SetDipToColorTransition('g32-left', 'g32-right', b, b),
        'irisWipe': SetIrisWipeTransition('g32-left', 'g32-right', b, b),
        'clockWipe': SetClockWipeTransition('g32-left', 'g32-right', b, b),
        'lumaWipe': SetLumaWipe('g32-left', 'g32-right', b, b, softness: 0.1),
        'zoom': SetZoomTransition('g32-left', 'g32-right', b, b),
      };
      for (final e in ops.entries) {
        final doc = _twoClipFixture(e.value);
        final g = TimelineVideoGraph(doc);
        final pt = g.sample(Q.of(1));
        expect(pt.secondary, isNotNull, reason: e.key);
        expect(isCrossDissolvePoint(pt), isFalse, reason: e.key);
      }
    });
  });
}
