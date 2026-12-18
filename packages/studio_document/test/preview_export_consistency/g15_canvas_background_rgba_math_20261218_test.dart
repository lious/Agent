import 'dart:convert';

import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import '../dissolve_test.dart' show dissolveFixture;

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

ProjectDocument withBackground(List<Object?> bg) {
  final d = jsonDecode(
    jsonEncode(dissolveFixture().toJson()),
  ) as Map<String, dynamic>;
  d['sequences'][0]['backgroundRGBA'] = bg;
  return ProjectDocument.fromJson(d);
}

/// PEC G15: opaque sequence.backgroundRGBA admission, quantization and
/// linear-light canvas background math. Pure Dart. Linux only.
void main() {
  group('G15 admission + quantization', () {
    test('opaque black stays [0, 0, 0, 255]', () {
      expect(parseOpaqueSequenceBackgroundRgba([0, 0, 0, 1]), [0, 0, 0, 255]);
    });

    test('opaque non-black quantizes with round(c*255)', () {
      expect(parseOpaqueSequenceBackgroundRgba([1, 0, 0, 1]), [255, 0, 0, 255]);
      expect(parseOpaqueSequenceBackgroundRgba([1, 1, 1, 1]), [
        255,
        255,
        255,
        255,
      ]);
      expect(parseOpaqueSequenceBackgroundRgba([0.5, 0.2, 0.8, 1.0]), [
        128,
        51,
        204,
        255,
      ]);
    });

    test('transparent, out-of-range, non-finite, wrong length rejected', () {
      for (final bad in <Object?>[
        [1, 0, 0, 0.5],
        [0, 0, 0, 0],
        [0, 0, 0, 1.0001],
        [1.2, 0, 0, 1],
        [-0.1, 0, 0, 1],
        [double.nan, 0, 0, 1],
        [0, double.infinity, 0, 1],
        [0, 0, 0],
        [0, 0, 0, 1, 1],
        [0, 0, '0', 1],
        'black',
        null,
      ]) {
        expect(parseOpaqueSequenceBackgroundRgba(bad), isNull, reason: '$bad');
      }
    });
  });

  group('G15 TimelineVideoGraph', () {
    test('opaque red admitted and exposes backgroundRgba8', () {
      final g = TimelineVideoGraph(withBackground([1, 0, 0, 1]));
      expect(g.backgroundRgba8, [255, 0, 0, 255]);
    });

    test('default black exposes backgroundRgba8 [0, 0, 0, 255]', () {
      expect(TimelineVideoGraph(dissolveFixture()).backgroundRgba8, [
        0,
        0,
        0,
        255,
      ]);
    });

    test(
      'transparent [1, 0, 0, 0.5] still TIMELINE_BACKGROUND_UNSUPPORTED',
      () {
        expect(
          () => TimelineVideoGraph(withBackground([1, 0, 0, 0.5])),
          code('TIMELINE_BACKGROUND_UNSUPPORTED'),
        );
      },
    );
  });

  group('G15 linear-light canvas background', () {
    test('opaqueProgramBackgroundRgba fills the quantized color', () {
      final rgba = opaqueProgramBackgroundRgba(2, 1, [10, 20, 30, 255]);
      expect(rgba, [10, 20, 30, 255, 10, 20, 30, 255]);
    });

    test(
      'empty stack over red background yields red, black default unchanged',
      () {
        final red = composeVideoTrackStackLinearLightReference(
          width: 2,
          height: 2,
          layers: const [],
          backgroundRgba8: const [255, 0, 0, 255],
        );
        expect(red.sublist(0, 4), [255, 0, 0, 255]);
        final black = composeVideoTrackStackLinearLightReference(
          width: 2,
          height: 2,
          layers: const [],
        );
        expect(black, opaqueBlackProgramRgba(2, 2));
      },
    );

    test(
      'half-opacity white over mid-gray background blends in linear light',
      () {
        final layer = Uint8List.fromList([255, 255, 255, 255]);
        final out = composeVideoTrackStackLinearLightReference(
          width: 1,
          height: 1,
          layers: [LinearTrackStackLayer(rgba: layer, opacityQ16: 32768)],
          backgroundRgba8: const [128, 128, 128, 255],
        );
        final a = 32768 / 65536.0;
        final expected = encodeBt709(
          decodeBt709(255) * a + decodeBt709(128) * (1 - a),
        );
        expect(out[0], expected);
        expect(out[3], 255);
        // Linear-light blend differs from encoded-space blend.
        expect(out[0], isNot(((255 * a + 128 * (1 - a))).round()));
      },
    );

    test('transparent layer coverage leaves the background visible', () {
      final layer = Uint8List.fromList([0, 0, 255, 0]);
      final out = composeVideoTrackStackLinearLightReference(
        width: 1,
        height: 1,
        layers: [LinearTrackStackLayer(rgba: layer, opacityQ16: 65536)],
        backgroundRgba8: const [0, 200, 0, 255],
      );
      expect(out, [0, 200, 0, 255]);
    });

    test('black background result identical to legacy default with layers', () {
      final layer = Uint8List.fromList([
        200, 30, 90, 128, //
        10, 250, 40, 255,
      ]);
      final legacy = composeVideoTrackStackLinearLightReference(
        width: 2,
        height: 1,
        layers: [LinearTrackStackLayer(rgba: layer, opacityQ16: 40000)],
      );
      final explicit = composeVideoTrackStackLinearLightReference(
        width: 2,
        height: 1,
        layers: [LinearTrackStackLayer(rgba: layer, opacityQ16: 40000)],
        backgroundRgba8: const [0, 0, 0, 255],
      );
      expect(explicit, legacy);
    });
  });
}
