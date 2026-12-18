import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('PEC G12 pure-Dart BT.709 transfer & linear-light source-over', () {
    test('decodeBt709 / encodeBt709 boundary, threshold & 0..255 roundtrip <= 1', () {
      expect(decodeBt709(0), 0.0);
      expect(decodeBt709(255), closeTo(1.0, 1e-6));
      expect(encodeBt709(0.0), 0);
      expect(encodeBt709(1.0), 255);

      // Thresholds matching studio_media.cpp:515-518:
      // e < 0.081 => e / 4.5, else pow((e + 0.099) / 1.099, 1 / 0.45)
      // l < 0.018 => 4.5 * l, else 1.099 * pow(l, 0.45) - 0.099
      expect(decodeBt709(20), closeTo((20 / 255.0) / 4.5, 1e-6));
      expect(
        decodeBt709(21),
        closeTo(math.pow((21 / 255.0 + 0.099) / 1.099, 1.0 / 0.45), 1e-6),
      );
      expect(encodeBt709(0.017), ((4.5 * 0.017) * 255.0).round());
      expect(
        encodeBt709(0.019),
        ((1.099 * math.pow(0.019, 0.45) - 0.099) * 255.0).round(),
      );

      for (var v = 0; v <= 255; v++) {
        final rt = encodeBt709(decodeBt709(v));
        expect((rt - v).abs(), lessThanOrEqualTo(1), reason: 'v=$v rt=$rt');
      }
    });

    test('white 50% opacity over black is ~188 in linear light (not encoding 128)', () {
      final dstLinear = opaqueBlackProgramRgba(1, 1);
      final white = Uint8List.fromList([255, 255, 255, 255]);
      sourceOverVideoTrackLinearLightReference(
        destination: dstLinear,
        source: white,
        opacityQ16: 32768,
      );

      // Linear light 0.5 -> BT.709 encoded: 1.099 * 0.5^0.45 - 0.099 ~= 0.7055 -> ~180..188
      // Exact BT.709 formula: (1.099 * pow(0.5, 0.45) - 0.099) * 255 = 180.0
      final expected = encodeBt709(0.5);
      expect(dstLinear[0], expected);
      expect(dstLinear[1], expected);
      expect(dstLinear[2], expected);
      expect(dstLinear[3], 255);

      // Anti-spoofing: must be clearly brighter than encoding-space 128.
      final dstEncoded = opaqueBlackProgramRgba(1, 1);
      sourceOverVideoTrackRgba(
        destination: dstEncoded,
        source: white,
        opacityQ16: 32768,
      );
      expect(dstEncoded[0], closeTo(127, 1));
      expect(dstLinear[0] - dstEncoded[0], greaterThan(45));
    });

    test('C=0 or opacityQ16=0 leaves background unchanged; C=255 & opacityQ16=65536 replaces', () {
      final bg = Uint8List.fromList([40, 120, 200, 255]);

      final d1 = Uint8List.fromList(bg);
      sourceOverVideoTrackLinearLightReference(
        destination: d1,
        source: Uint8List.fromList([255, 0, 0, 0]),
        opacityQ16: 65536,
      );
      expect(d1, equals(bg));

      final d2 = Uint8List.fromList(bg);
      sourceOverVideoTrackLinearLightReference(
        destination: d2,
        source: Uint8List.fromList([255, 0, 0, 255]),
        opacityQ16: 0,
      );
      expect(d2, equals(bg));

      final d3 = Uint8List.fromList(bg);
      sourceOverVideoTrackLinearLightReference(
        destination: d3,
        source: Uint8List.fromList([180, 90, 30, 255]),
        opacityQ16: 65536,
      );
      expect((d3[0] - 180).abs(), lessThanOrEqualTo(1));
      expect((d3[1] - 90).abs(), lessThanOrEqualTo(1));
      expect((d3[2] - 30).abs(), lessThanOrEqualTo(1));
      expect(d3[3], 255);
    });

    test('3-layer stack order matters and matches manual linear-light accumulation', () {
      final red = Uint8List.fromList([255, 0, 0, 255]);
      final green = Uint8List.fromList([0, 255, 0, 255]);
      final blue = Uint8List.fromList([0, 0, 255, 255]);

      final outRgb = composeVideoTrackStackLinearLightReference(
        width: 1,
        height: 1,
        layers: [
          LinearTrackStackLayer(rgba: red, opacityQ16: 65536),
          LinearTrackStackLayer(rgba: green, opacityQ16: 32768),
          LinearTrackStackLayer(rgba: blue, opacityQ16: 32768),
        ],
      );

      // Manual: after red -> (1, 0, 0); after green 0.5 -> (0.5, 0.5, 0);
      // after blue 0.5 -> (0.25, 0.25, 0.5).
      expect(outRgb[0], encodeBt709(0.25));
      expect(outRgb[1], encodeBt709(0.25));
      expect(outRgb[2], encodeBt709(0.5));
      expect(outRgb[3], 255);

      // Swapping green and blue changes output.
      final outRbg = composeVideoTrackStackLinearLightReference(
        width: 1,
        height: 1,
        layers: [
          LinearTrackStackLayer(rgba: red, opacityQ16: 65536),
          LinearTrackStackLayer(rgba: blue, opacityQ16: 32768),
          LinearTrackStackLayer(rgba: green, opacityQ16: 32768),
        ],
      );
      expect(outRbg[1], encodeBt709(0.5));
      expect(outRbg[2], encodeBt709(0.25));
      expect(outRbg, isNot(equals(outRgb)));
    });

    test('partial coverage C=128 with opacity 0.5 combines multiplicatively', () {
      final dst = opaqueBlackProgramRgba(1, 1);
      final src = Uint8List.fromList([255, 255, 255, 128]);
      sourceOverVideoTrackLinearLightReference(
        destination: dst,
        source: src,
        opacityQ16: 32768,
      );
      final a = (128 / 255.0) * (32768 / 65536.0);
      final expected = encodeBt709(a);
      expect(dst[0], expected);
      expect(dst[1], expected);
      expect(dst[2], expected);
      expect(dst[3], 255);
    });

    test('size mismatch throws S5_TRACK_STACK_SIZE_MISMATCH', () {
      expect(
        () => sourceOverVideoTrackLinearLightReference(
          destination: opaqueBlackProgramRgba(2, 2),
          source: Uint8List(4),
          opacityQ16: 65536,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_TRACK_STACK_SIZE_MISMATCH',
          ),
        ),
      );
    });
  });

  group('PEC G12 multitrack upper-track transition admission', () {
    test('bottom visible track transition admitted; non-bottom refused; muted excluded', () {
      final tracks = <Map<String, dynamic>>[
        {'id': 'v0', 'kind': 'video', 'order': 0, 'muted': false, 'solo': false},
        {'id': 'v1', 'kind': 'video', 'order': 1, 'muted': false, 'solo': false},
        {'id': 'v2', 'kind': 'video', 'order': 2, 'muted': false, 'solo': false},
      ];
      final visibleAll = [tracks[0], tracks[1], tracks[2]];

      expect(isBottomVisibleVideoTrack(visibleVideoTracks: visibleAll, trackId: 'v0'), isTrue);
      expect(isBottomVisibleVideoTrack(visibleVideoTracks: visibleAll, trackId: 'v1'), isFalse);
      expect(isBottomVisibleVideoTrack(visibleVideoTracks: visibleAll, trackId: 'v2'), isFalse);

      // Bottom track with transition: allowed.
      admitMultiTrackLayerTransition(
        visibleVideoTracks: visibleAll,
        trackId: 'v0',
        hasTransition: true,
      );
      // Upper track without transition: allowed.
      admitMultiTrackLayerTransition(
        visibleVideoTracks: visibleAll,
        trackId: 'v1',
        hasTransition: false,
      );
      // Upper track with non-dissolve transition: refused.
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: visibleAll,
          trackId: 'v1',
          hasTransition: true,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED',
          ),
        ),
      );
      // PEC G17: upper track with cross-dissolve is admitted (coverage path).
      admitMultiTrackLayerTransition(
        visibleVideoTracks: visibleAll,
        trackId: 'v1',
        hasTransition: true,
        isCrossDissolve: true,
      );
      expect(
        upperTrackDissolveAdmitted(
          visibleVideoTracks: visibleAll,
          trackId: 'v1',
          isCrossDissolve: true,
        ),
        isTrue,
      );
      expect(
        upperTrackDissolveAdmitted(
          visibleVideoTracks: visibleAll,
          trackId: 'v0',
          isCrossDissolve: true,
        ),
        isFalse,
      );
      expect(
        upperTrackDissolveAdmitted(
          visibleVideoTracks: visibleAll,
          trackId: 'v1',
          isCrossDissolve: false,
        ),
        isFalse,
      );

      // When v0 is muted (excluded from visibleVideoTracks), v1 becomes bottom visible track.
      final visibleWithoutV0 = [tracks[1], tracks[2]];
      expect(isBottomVisibleVideoTrack(visibleVideoTracks: visibleWithoutV0, trackId: 'v1'), isTrue);
      admitMultiTrackLayerTransition(
        visibleVideoTracks: visibleWithoutV0,
        trackId: 'v1',
        hasTransition: true,
      );
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: visibleWithoutV0,
          trackId: 'v2',
          hasTransition: true,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED',
          ),
        ),
      );
    });
  });
}
