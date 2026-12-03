import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void expectSample(
  LutRgbSample actual,
  double r,
  double g,
  double b, {
  double eps = 1e-12,
}) {
  expect(actual.r, closeTo(r, eps), reason: 'R');
  expect(actual.g, closeTo(g, eps), reason: 'G');
  expect(actual.b, closeTo(b, eps), reason: 'B');
}

String rewindCanonical<T>(
  String encoded,
  T Function(Map<String, dynamic>) parse,
  String Function(T) dump,
) {
  final decoded = jsonDecode(encoded);
  expect(decoded, isA<Map>());
  final restored = parse(Map<String, dynamic>.from(decoded as Map));
  return dump(restored);
}

ScopeRgbBuffer solid(
  double r,
  double g,
  double b, {
  int width = 8,
  int height = 4,
}) {
  return ScopeRgbBuffer.solid(width: width, height: height, r: r, g: g, b: b);
}

void main() {
  group('CubeLut3D.parse and toCubeString', () {
    test('parses TITLE, DOMAIN, comments, blanks and CRLF', () {
      const cube =
          'TITLE "Demo LUT"\r\n'
          '\r\n'
          '# a comment\r\n'
          'LUT_3D_SIZE 2\r\n'
          'DOMAIN_MIN 0.0 0.0 0.0\r\n'
          'DOMAIN_MAX 1.0 1.0 1.0\r\n'
          '\r\n'
          '0.0 0.0 0.0\r\n'
          '1.0 0.0 0.0\r\n'
          '0.0 1.0 0.0\r\n'
          '1.0 1.0 0.0\r\n'
          '0.0 0.0 1.0\r\n'
          '1.0 0.0 1.0\r\n'
          '0.0 1.0 1.0\r\n'
          '1.0 1.0 1.0\r\n';
      final lut = CubeLut3D.parse(cube);
      expect(lut.title, 'Demo LUT');
      expect(lut.size, 2);
      expect(lut.domainMin, [0.0, 0.0, 0.0]);
      expect(lut.domainMax, [1.0, 1.0, 1.0]);
      expect(lut.entryCount, 8);
      expectSample(lut.sample(0, 0, 0), 0, 0, 0);
      expectSample(lut.sample(1, 1, 1), 1, 1, 1);
      expectSample(lut.sample(1, 0, 0), 1, 0, 0);
      expectSample(lut.sample(0, 1, 0), 0, 1, 0);
      expectSample(lut.sample(0, 0, 1), 0, 0, 1);
    });

    test('accepts an unquoted TITLE and scientific notation', () {
      const cube =
          'TITLE Unquoted_Look\n'
          'LUT_3D_SIZE 2\n'
          'DOMAIN_MIN 0.0e0 0.0 0\n'
          'DOMAIN_MAX 1.0e0 1 1.0\n'
          '0.0 0.0 0.0\n'
          '5.0e-1 0.0 0.0\n'
          '0.0 5.0e-1 0.0\n'
          '0.5 0.5 0.0\n'
          '0.0 0.0 0.5\n'
          '0.5 0.0 0.5\n'
          '0.0 0.5 0.5\n'
          '0.5 0.5 0.5\n';
      final lut = CubeLut3D.parse(cube);
      expect(lut.title, 'Unquoted_Look');
      expectSample(lut.sample(1, 0, 0), 0.5, 0, 0, eps: 1e-12);
    });

    test('toCubeString round-trips through parse', () {
      final original = CubeLut3D.fromMapper(
        (r, g, b) => LutRgbSample(r * 0.5 + 0.1, g * 0.75, b * 0.25 + 0.2),
        size: 3,
        title: 'Round Trip "Look"',
        id: 'round_trip',
        domainMin: const [0.0, 0.0, 0.0],
        domainMax: const [1.0, 1.0, 1.0],
      );
      final text = original.toCubeString();
      expect(text, contains('TITLE "Round Trip \\"Look\\""'));
      expect(text, contains('LUT_3D_SIZE 3'));
      expect(text.contains('\r\n'), isFalse);
      final restored = CubeLut3D.parse(text, id: 'round_trip');
      expect(restored.title, 'Round Trip "Look"');
      expect(restored.size, 3);
      expect(restored.domainMin, original.domainMin);
      expect(restored.domainMax, original.domainMax);
      expect(restored.table.length, original.table.length);
      for (var i = 0; i < original.table.length; i++) {
        expect(restored.table[i], closeTo(original.table[i], 1e-12));
      }
      expectSample(
        restored.sample(0.25, 0.5, 0.75),
        original.sample(0.25, 0.5, 0.75).r,
        original.sample(0.25, 0.5, 0.75).g,
        original.sample(0.25, 0.5, 0.75).b,
        eps: 1e-12,
      );
    });

    test('rejects missing size, wrong counts, mixed 1D, inverted domain and non-finite values', () {
      expect(
        () => CubeLut3D.parse('0.0 0.0 0.0\n'),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse('LUT_3D_SIZE 2\n0.0 0.0 0.0\n'),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse(
          'LUT_1D_SIZE 2\nLUT_3D_SIZE 2\n'
          '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
        ),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse('LUT_3D_SIZE 1\n0 0 0\n'),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse('LUT_3D_SIZE 66\n'),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse(
          'LUT_3D_SIZE 2\nDOMAIN_MIN 1 0 0\nDOMAIN_MAX 0 1 1\n'
          '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
        ),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse('LUT_3D_SIZE 2\n0 0\n'),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse('LUT_3D_SIZE 2\n0 0 0 1\n'),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse(
          'LUT_3D_SIZE 2\nNaN 0 0\n'
          '1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
        ),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse(
          'LUT_3D_SIZE 2\ninf 0 0\n'
          '1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
        ),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D.parse(
          'TITLE "unterminated\nLUT_3D_SIZE 2\n'
          '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
        ),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D(size: 2, table: const [1, 2, 3]),
        throwsCode(cubeLutInvalid),
      );
      expect(
        () => CubeLut3D(
          size: 2,
          table: List<double>.filled(24, 0)..[0] = double.nan,
        ),
        throwsCode(cubeLutInvalid),
      );
    });
  });

  group('CubeLut3D.identity and trilinear sample', () {
    test('identity is exact on and off lattice points', () {
      final lut = CubeLut3D.identity(size: 17);
      expect(lut.id, 'identity');
      expect(lut.title, 'Identity');
      const points = <List<double>>[
        [0, 0, 0],
        [1, 1, 1],
        [0.5, 0.5, 0.5],
        [0.25, 0.5, 0.75],
        [1 / 3, 2 / 3, 0.125],
        [0.0625, 0.9375, 0.5],
        [0.999, 0.001, 0.4],
      ];
      for (final p in points) {
        final s = lut.sample(p[0], p[1], p[2]);
        expectSample(s, p[0], p[1], p[2], eps: 1e-9);
      }
    });

    test('trilinear interpolation of a linear map is exact off-lattice', () {
      final lut = CubeLut3D.fromMapper(
        (r, g, b) => LutRgbSample(0.25 + 0.5 * r, 0.1 + 0.8 * g, 0.9 * b),
        size: 5,
        title: 'Linear',
      );
      const samples = <List<double>>[
        [0.0, 0.0, 0.0],
        [1.0, 1.0, 1.0],
        [0.3, 0.6, 0.9],
        [0.125, 0.875, 0.5],
        [2 / 3, 1 / 7, 0.42],
      ];
      for (final p in samples) {
        expectSample(
          lut.sample(p[0], p[1], p[2]),
          0.25 + 0.5 * p[0],
          0.1 + 0.8 * p[1],
          0.9 * p[2],
          eps: 1e-12,
        );
      }
    });

    test('strength blends the input with the LUT result', () {
      final lut = CubeLut3D.fromMapper(
        (r, g, b) => LutRgbSample(1, 1, 1),
        size: 2,
      );
      expectSample(lut.sample(0.2, 0.4, 0.6, strength: 0), 0.2, 0.4, 0.6);
      expectSample(lut.sample(0.2, 0.4, 0.6, strength: 1), 1, 1, 1);
      expectSample(lut.sample(0.2, 0.4, 0.6, strength: 0.5), 0.6, 0.7, 0.8);
      expect(
        () => lut.sample(0, 0, 0, strength: 1.1),
        throwsCode(cubeLutInvalid),
      );
      expect(() => lut.sample(double.nan, 0, 0), throwsCode(cubeLutInvalid));
    });

    test('input is normalized by DOMAIN_MIN / DOMAIN_MAX and clamped', () {
      final lut = CubeLut3D.identity(
        size: 3,
        domainMin: const [0.0, 0.0, 0.0],
        domainMax: const [2.0, 2.0, 2.0],
      );
      expectSample(lut.sample(0, 0, 0), 0, 0, 0, eps: 1e-9);
      expectSample(lut.sample(2, 2, 2), 2, 2, 2, eps: 1e-9);
      expectSample(lut.sample(1, 1, 1), 1, 1, 1, eps: 1e-9);
      // Outside the domain clamps to the edge lattice (domain max).
      expectSample(lut.sample(4, 4, 4), 2, 2, 2, eps: 1e-9);
    });
  });

  group('CubeLut3D built-in looks and JSON', () {
    test('teal_orange_cinematic pushes shadows teal and highlights orange', () {
      final lut = CubeLut3D.tealOrangeCinematic(size: 17);
      expect(lut.id, 'teal_orange_cinematic');
      expect(lut.title, 'Teal Orange Cinematic');
      final shadow = lut.sample(0.10, 0.10, 0.10);
      expect(shadow.b, greaterThan(shadow.r));
      expect(shadow.b, greaterThan(0.10));
      expect(shadow.r, lessThan(0.10));
      final highlight = lut.sample(0.88, 0.82, 0.70);
      expect(highlight.r, greaterThan(highlight.b));
      final skinIn = lut.sample(0.80, 0.60, 0.50);
      expect(skinIn.r - skinIn.b, greaterThan(0.80 - 0.50));
    });

    test(
      'warm_vintage_fade lifts blacks, softens contrast and warms highlights',
      () {
        final lut = CubeLut3D.warmVintageFade(size: 17);
        expect(lut.id, 'warm_vintage_fade');
        expect(lut.title, 'Warm Vintage Fade');
        final black = lut.sample(0, 0, 0);
        expect(black.r, greaterThan(0));
        expect(black.g, greaterThan(0));
        expect(black.b, greaterThan(0));
        final white = lut.sample(1, 1, 1);
        expect(white.r - black.r, lessThan(1));
        expect(white.g - black.g, lessThan(1));
        expect(white.b - black.b, lessThan(1));
        final high = lut.sample(0.85, 0.85, 0.85);
        expect(high.r, greaterThan(high.b));
      },
    );

    test('canonical JSON round-trip is byte-identical', () {
      final lut = CubeLut3D.tealOrangeCinematic(size: 5);
      final encoded = lut.toCanonicalJsonString();
      expect(encoded, contains('"id":"teal_orange_cinematic"'));
      expect(encoded, equals(lut.toCanonicalJsonString()));
      final keys = (jsonDecode(encoded) as Map).keys.toList();
      final sorted = List<String>.from(keys)..sort();
      expect(keys, sorted);
      final again = rewindCanonical(
        encoded,
        CubeLut3D.fromJson,
        (s) => s.toCanonicalJsonString(),
      );
      expect(again, encoded);
      expect(CubeLut3D.fromJson(lut.toJson()), lut);

      final vintage = CubeLut3D.warmVintageFade(size: 4);
      final vintageEncoded = vintage.toCanonicalJsonString();
      expect(
        rewindCanonical(
          vintageEncoded,
          CubeLut3D.fromJson,
          (s) => s.toCanonicalJsonString(),
        ),
        vintageEncoded,
      );
    });
  });

  group('ScopeRgbBuffer guards', () {
    test('rejects non-positive size, wrong length and non-finite channels', () {
      expect(
        () => ScopeRgbBuffer.fromNormalizedRgb(0, 1, const [0, 0, 0]),
        throwsCode(videoScopeAnalysisInvalid),
      );
      expect(
        () => ScopeRgbBuffer.fromNormalizedRgb(1, 1, const [0.0, 0.0]),
        throwsCode(videoScopeAnalysisInvalid),
      );
      expect(
        () => ScopeRgbBuffer.fromNormalizedRgb(1, 1, const [double.nan, 0, 0]),
        throwsCode(videoScopeAnalysisInvalid),
      );
      expect(
        () => ScopeRgbBuffer.fromRgb8(2, 1, const [0, 0, 0]),
        throwsCode(videoScopeAnalysisInvalid),
      );
    });

    test('8-bit and normalized constructors agree exactly', () {
      const rgb8 = [0, 16, 235, 255, 128, 64];
      final a = ScopeRgbBuffer.fromRgb8(2, 1, rgb8);
      final b = ScopeRgbBuffer.fromNormalizedRgb(2, 1, [
        for (final v in rgb8) v / 255.0,
      ]);
      expect(a, b);
      expect(a.width, 2);
      expect(a.height, 1);
      expect(a.pixelCount, 2);
    });
  });

  group('VideoScopeAnalyzer luma waveform and RGB parade', () {
    test('pure black, white and mid-grey have exact luma traces', () {
      final analyzer = VideoScopeAnalyzer.withOptions(columns: 4, lumaBins: 32);
      final black = analyzer.analyze(solid(0, 0, 0, width: 8, height: 4));
      final white = analyzer.analyze(solid(1, 1, 1, width: 8, height: 4));
      final grey = analyzer.analyze(solid(0.5, 0.5, 0.5, width: 8, height: 4));
      for (final report in [black, white, grey]) {
        expect(report.columns, 4);
        expect(report.pixelCount, 32);
      }
      for (var c = 0; c < 4; c++) {
        expect(black.lumaWaveform.minLuma[c], closeTo(0, 1e-12));
        expect(black.lumaWaveform.maxLuma[c], closeTo(0, 1e-12));
        expect(black.lumaWaveform.avgLuma[c], closeTo(0, 1e-12));
        expect(white.lumaWaveform.avgLuma[c], closeTo(1, 1e-12));
        expect(grey.lumaWaveform.avgLuma[c], closeTo(0.5, 1e-12));
        expect(grey.rgbParade.red.avg[c], closeTo(0.5, 1e-12));
        expect(grey.rgbParade.green.avg[c], closeTo(0.5, 1e-12));
        expect(grey.rgbParade.blue.avg[c], closeTo(0.5, 1e-12));
      }
      expect(black.lumaWaveform.countAt(0, 0), 8);
      expect(white.lumaWaveform.countAt(0, 31), 8);
    });

    test('RGB primaries produce Rec.709 luma and isolated parade channels', () {
      final analyzer = VideoScopeAnalyzer.withOptions(columns: 1, lumaBins: 16);
      final red = analyzer.analyze(solid(1, 0, 0, width: 4, height: 2));
      final green = analyzer.analyze(solid(0, 1, 0, width: 4, height: 2));
      final blue = analyzer.analyze(solid(0, 0, 1, width: 4, height: 2));
      expect(red.lumaWaveform.avgLuma[0], closeTo(0.2126, 1e-12));
      expect(green.lumaWaveform.avgLuma[0], closeTo(0.7152, 1e-12));
      expect(blue.lumaWaveform.avgLuma[0], closeTo(0.0722, 1e-12));
      expect(red.rgbParade.red.mean, closeTo(1, 1e-12));
      expect(red.rgbParade.green.mean, closeTo(0, 1e-12));
      expect(red.rgbParade.blue.mean, closeTo(0, 1e-12));
      expect(red.rgbParade.red.peak, closeTo(1, 1e-12));
      expect(green.rgbParade.green.mean, closeTo(1, 1e-12));
      expect(blue.rgbParade.blue.mean, closeTo(1, 1e-12));
    });

    test('color bars aggregate independently per column', () {
      final rgb = <double>[];
      const bars = [
        [1.0, 1.0, 1.0],
        [1.0, 1.0, 0.0],
        [0.0, 1.0, 1.0],
        [0.0, 1.0, 0.0],
        [1.0, 0.0, 1.0],
        [1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0],
        [0.0, 0.0, 0.0],
      ];
      for (var y = 0; y < 2; y++) {
        for (final bar in bars) {
          rgb.addAll(bar);
        }
      }
      final buffer = ScopeRgbBuffer.fromNormalizedRgb(8, 2, rgb);
      final report = VideoScopeAnalyzer.withOptions(columns: 8).analyze(buffer);
      for (var c = 0; c < 8; c++) {
        expect(report.rgbParade.red.avg[c], closeTo(bars[c][0], 1e-12));
        expect(report.rgbParade.green.avg[c], closeTo(bars[c][1], 1e-12));
        expect(report.rgbParade.blue.avg[c], closeTo(bars[c][2], 1e-12));
        final y = rec709Luma(bars[c][0], bars[c][1], bars[c][2]);
        expect(report.lumaWaveform.avgLuma[c], closeTo(y, 1e-12));
      }
    });
  });

  group('VideoScopeAnalyzer vectorscope and broadcast audit', () {
    test('neutrals sit at the origin with zero chroma radius', () {
      final analyzer = VideoScopeAnalyzer.withOptions(columns: 2);
      for (final color in [
        [0.0, 0.0, 0.0],
        [0.5, 0.5, 0.5],
        [1.0, 1.0, 1.0],
      ]) {
        final report = analyzer.analyze(solid(color[0], color[1], color[2]));
        expect(report.vectorscope.maxChromaRadius, closeTo(0, 1e-12));
        expect(report.vectorscope.meanChromaRadius, closeTo(0, 1e-12));
        expect(report.vectorscope.meanCb, closeTo(0, 1e-12));
        expect(report.vectorscope.meanCr, closeTo(0, 1e-12));
        expect(report.vectorscope.skinToneProximityRatio, 0);
        expect(report.vectorscope.skinToneLineAngleDeg, 123);
      }
    });

    test(
      'primaries match the documented Rec.709 Cb/Cr equations and max radius',
      () {
        final report = VideoScopeAnalyzer.withOptions(columns: 1)
            .analyze(solid(1, 0, 0, width: 4, height: 2));
        const cb = -0.1146;
        const cr = 0.5;
        final radius = math.sqrt(cb * cb + cr * cr);
        expect(report.vectorscope.meanCb, closeTo(cb, 1e-12));
        expect(report.vectorscope.meanCr, closeTo(cr, 1e-12));
        expect(report.vectorscope.maxChromaRadius, closeTo(radius, 1e-12));
        expect(report.vectorscope.meanChromaRadius, closeTo(radius, 1e-12));
      },
    );

    test(
      'a skin-tone patch sits on the I-line band; a blue patch does not',
      () {
        final analyzer = VideoScopeAnalyzer.withOptions(columns: 1);
        final skin = analyzer.analyze(
          solid(0.76, 0.57, 0.47, width: 6, height: 4),
        );
        expect(skin.vectorscope.skinToneLineAngleDeg, closeTo(123, 1e-12));
        expect(skin.vectorscope.skinToneProximityRatio, closeTo(1, 1e-12));
        expect(skin.vectorscope.maxChromaRadius, greaterThan(0.05));
        final angle =
            math.atan2(skin.vectorscope.meanCr, skin.vectorscope.meanCb) *
            180 /
            math.pi;
        var wrapped = angle % 360;
        if (wrapped < 0) wrapped += 360;
        expect((wrapped - 123).abs(), lessThan(10));

        final blue = analyzer.analyze(solid(0, 0, 1, width: 6, height: 4));
        expect(blue.vectorscope.skinToneProximityRatio, 0);
      },
    );

    test(
      'broadcast legal audit flags super-black, super-white and out-of-gamut',
      () {
        final analyzer = VideoScopeAnalyzer.withOptions(columns: 1);
        final mid = analyzer.analyze(solid(0.5, 0.5, 0.5));
        expect(mid.gamutAudit.isBroadcastLegal, isTrue);
        expect(mid.gamutAudit.superBlackRatio, 0);
        expect(mid.gamutAudit.superWhiteRatio, 0);
        expect(mid.gamutAudit.outOfGamutRatio, 0);
        expect(mid.gamutAudit.diagnostics, isEmpty);
        expect(mid.gamutAudit.legalMin, closeTo(16 / 255.0, 1e-12));
        expect(mid.gamutAudit.legalMax, closeTo(235 / 255.0, 1e-12));

        final black = analyzer.analyze(solid(0, 0, 0));
        expect(black.gamutAudit.superBlackRatio, 1);
        expect(black.gamutAudit.superWhiteRatio, 0);
        expect(black.gamutAudit.outOfGamutRatio, 0);
        expect(black.gamutAudit.isBroadcastLegal, isFalse);
        expect(
          black.gamutAudit.diagnostics.single.code,
          broadcastSuperBlackCode,
        );

        final white = analyzer.analyze(solid(1, 1, 1));
        expect(white.gamutAudit.superWhiteRatio, 1);
        expect(white.gamutAudit.isBroadcastLegal, isFalse);
        expect(
          white.gamutAudit.diagnostics.single.code,
          broadcastSuperWhiteCode,
        );

        final hot = analyzer.analyze(
          solid(1.2, 0.5, -0.1, width: 2, height: 2),
        );
        expect(hot.gamutAudit.outOfGamutRatio, 1);
        expect(hot.gamutAudit.isBroadcastLegal, isFalse);
        expect(
          hot.gamutAudit.diagnostics.map((d) => d.code),
          contains(broadcastOutOfGamutCode),
        );
      },
    );

    test('half-and-half super-black / legal yields a 0.5 ratio', () {
      final rgb = <double>[
        0.0,
        0.0,
        0.0,
        0.4,
        0.4,
        0.4,
        0.0,
        0.0,
        0.0,
        0.4,
        0.4,
        0.4,
      ];
      final report = VideoScopeAnalyzer.withOptions(columns: 2)
          .analyze(ScopeRgbBuffer.fromNormalizedRgb(2, 2, rgb));
      expect(report.gamutAudit.superBlackRatio, closeTo(0.5, 1e-12));
      expect(report.gamutAudit.superWhiteRatio, 0);
      expect(report.lumaWaveform.avgLuma[0], closeTo(0, 1e-12));
      expect(report.lumaWaveform.avgLuma[1], closeTo(0.4, 1e-12));
    });

    test('8-bit and normalized inputs produce identical reports', () {
      final rgb8 = <int>[for (var i = 0; i < 8 * 2 * 3; i++) (i * 13) % 256];
      final normalized = [for (final v in rgb8) v / 255.0];
      final analyzer = VideoScopeAnalyzer.withOptions(columns: 8, lumaBins: 16);
      final a = analyzer.analyze(ScopeRgbBuffer.fromRgb8(8, 2, rgb8));
      final b = analyzer.analyze(
        ScopeRgbBuffer.fromNormalizedRgb(8, 2, normalized),
      );
      expect(a.toCanonicalJsonString(), b.toCanonicalJsonString());
      expect(a, b);
    });

    test(
      'canonical JSON key order is fixed and byte-identical after rewind',
      () {
        final rgb = <double>[];
        for (var y = 0; y < 4; y++) {
          for (var x = 0; x < 8; x++) {
            rgb.add(x / 7);
            rgb.add(y / 3);
            rgb.add(0.25);
          }
        }
        final report = VideoScopeAnalyzer.withOptions(
          columns: 8,
          lumaBins: 16,
        ).analyze(ScopeRgbBuffer.fromNormalizedRgb(8, 4, rgb));
        final encoded = report.toCanonicalJsonString();
        expect(encoded, equals(report.toCanonicalJsonString()));
        _assertLexicographicKeys(jsonDecode(encoded));
        final again = rewindCanonical(
          encoded,
          VideoScopeReport.fromJson,
          (s) => s.toCanonicalJsonString(),
        );
        expect(again, encoded);
        expect(VideoScopeReport.fromJson(report.toJson()), report);
      },
    );

    test('rejects illegal analyzer configuration', () {
      expect(
        () => VideoScopeAnalysisConfig(lumaBins: 1),
        throwsCode(videoScopeAnalysisInvalid),
      );
      expect(
        () => VideoScopeAnalysisConfig(columns: 0),
        throwsCode(videoScopeAnalysisInvalid),
      );
      expect(
        () => VideoScopeAnalysisConfig(legalMin: 0.5, legalMax: 0.5),
        throwsCode(videoScopeAnalysisInvalid),
      );
      expect(
        () => VideoScopeAnalysisConfig(legalMin: double.nan),
        throwsCode(videoScopeAnalysisInvalid),
      );
      expect(
        () =>
            VideoScopeAnalyzer.withOptions(columns: 16)
                .analyze(solid(0.5, 0.5, 0.5, width: 8, height: 2)),
        throwsCode(videoScopeAnalysisInvalid),
      );
    });
  });
}

void _assertLexicographicKeys(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList();
    final sorted = List<String>.from(keys)..sort();
    expect(keys, sorted, reason: 'JSON object keys must be lexicographic');
    for (final entry in value.values) {
      _assertLexicographicKeys(entry);
    }
  } else if (value is List) {
    for (final item in value) {
      _assertLexicographicKeys(item);
    }
  }
}
