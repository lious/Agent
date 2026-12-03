import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

void main() {
  const analyzer = VideoScopesAnalyzer();

  test('pure black, white, and red histograms, waveforms, and vectorscope are exact', () {
    const width = 8;
    const height = 6;
    final black = analyzer.analyzeRgba8(
      rgbaSolid(width: width, height: height, r: 0, g: 0, b: 0),
      width: width,
      height: height,
    );
    expect(black.pixelCount, width * height);
    expect(black.histogram.redTotal, width * height);
    expect(black.histogram.greenTotal, width * height);
    expect(black.histogram.blueTotal, width * height);
    expect(black.histogram.lumaTotal, width * height);
    expect(black.histogram.red[0], width * height);
    expect(black.histogram.green[0], width * height);
    expect(black.histogram.blue[0], width * height);
    expect(black.histogram.luma[0], width * height);
    expect(black.histogram.red[255], 0);
    expect(black.vectorscope.centerCount, width * height);
    for (var x = 0; x < width; x++) {
      expect(black.waveform.countAt(x, 0), height);
      expect(black.waveform.columnTotal(x), height);
      expect(black.parade.countAt(0, x, 0), height);
      expect(black.parade.countAt(1, x, 0), height);
      expect(black.parade.countAt(2, x, 0), height);
    }

    final white = analyzer.analyzeRgba8(
      rgbaSolid(width: width, height: height, r: 255, g: 255, b: 255),
      width: width,
      height: height,
    );
    expect(white.histogram.red[255], width * height);
    expect(white.histogram.green[255], width * height);
    expect(white.histogram.blue[255], width * height);
    expect(white.histogram.luma[255], width * height);
    expect(white.vectorscope.centerCount, width * height);
    final whiteLumaBin = 255; // lumaBins default 256, last bin 255
    for (var x = 0; x < width; x++) {
      expect(white.waveform.countAt(x, whiteLumaBin), height);
      expect(white.parade.countAt(0, x, 255), height);
      expect(white.parade.countAt(1, x, 255), height);
      expect(white.parade.countAt(2, x, 255), height);
    }

    final red = analyzer.analyzeRgba8(
      rgbaSolid(width: width, height: height, r: 255, g: 0, b: 0),
      width: width,
      height: height,
    );
    expect(red.histogram.red[255], width * height);
    expect(red.histogram.green[0], width * height);
    expect(red.histogram.blue[0], width * height);
    final redLuma8 = (rec709Luma(1, 0, 0) * 255).round();
    expect(red.histogram.luma[redLuma8], width * height);
    final redLumaWave = (rec709Luma(1, 0, 0) * 255).round();
    for (var x = 0; x < width; x++) {
      expect(red.waveform.countAt(x, redLumaWave), height);
      expect(red.parade.countAt(0, x, 255), height);
      expect(red.parade.countAt(1, x, 0), height);
      expect(red.parade.countAt(2, x, 0), height);
    }
    final chroma = rec709Chroma(1, 0, 0);
    expect(chroma.$2, greaterThan(0)); // +Cr
    expect(chroma.$1, lessThan(0)); // slight -Cb
    expect(red.vectorscope.countNear(chroma.$1, chroma.$2), width * height);
    expect(red.vectorscope.centerCount, 0);
  });

  test(
    'standard color bars land on known parade, waveform, and vectorscope loci',
    () {
      const width = 80;
      const height = 16;
      final bars = rgbaColorBars(width: width, height: height);
      final scopes = analyzer.analyzeRgba8(bars, width: width, height: height);
      expect(scopes.histogram.redTotal, width * height);
      expect(scopes.histogram.lumaTotal, width * height);

      final barWidth = width ~/ 8;
      for (var bar = 0; bar < 8; bar++) {
        final color = colorBarPrimaries[bar];
        final r = color[0] / 255.0;
        final g = color[1] / 255.0;
        final b = color[2] / 255.0;
        final lumaBin = (rec709Luma(r, g, b) * 255).round();
        final chroma = rec709Chroma(r, g, b);
        var waveHits = 0;
        var paradeHits = 0;
        for (var x = bar * barWidth; x < (bar + 1) * barWidth; x++) {
          waveHits += scopes.waveform.countAt(x, lumaBin);
          expect(scopes.waveform.columnTotal(x), height);
          expect(scopes.parade.countAt(0, x, color[0]), height);
          expect(scopes.parade.countAt(1, x, color[1]), height);
          expect(scopes.parade.countAt(2, x, color[2]), height);
          paradeHits += 1;
        }
        expect(waveHits, barWidth * height, reason: 'bar $bar luma');
        expect(paradeHits, barWidth);
        if (color[0] == color[1] && color[1] == color[2]) {
          // White and black (and any gray) collapse to the vectorscope origin.
          expect(chroma.$1, closeTo(0, 1e-12));
          expect(chroma.$2, closeTo(0, 1e-12));
        } else {
          expect(
            scopes.vectorscope.countNear(chroma.$1, chroma.$2),
            greaterThan(0),
            reason: 'bar $bar chroma $chroma',
          );
        }
      }

      // Primary vector directions: red +Cr, green −Cr/−Cb, blue +Cb.
      final redChroma = rec709Chroma(1, 0, 0);
      final greenChroma = rec709Chroma(0, 1, 0);
      final blueChroma = rec709Chroma(0, 0, 1);
      expect(redChroma.$2, greaterThan(0.4));
      expect(greenChroma.$1, lessThan(0));
      expect(greenChroma.$2, lessThan(0));
      expect(blueChroma.$1, greaterThan(0.4));
      expect(
        scopes.vectorscope.countNear(redChroma.$1, redChroma.$2),
        barWidth * height,
      );
      expect(
        scopes.vectorscope.countNear(greenChroma.$1, greenChroma.$2),
        barWidth * height,
      );
      expect(
        scopes.vectorscope.countNear(blueChroma.$1, blueChroma.$2),
        barWidth * height,
      );

      // Mid-gray energy stays at the origin (white + black bars only, plus
      // any accidental neutrals). White and black together: 2 bars.
      expect(scopes.vectorscope.centerCount, 2 * barWidth * height);
    },
  );

  test('empty, mismatched, and non-positive buffers are refused', () {
    expect(
      () => analyzer.analyzeRgba8(Uint8List(0), width: 0, height: 0),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          videoScopeBufferInvalid,
        ),
      ),
    );
    expect(
      () => analyzer.analyzeRgba8(Uint8List(4), width: 2, height: 1),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          videoScopeBufferInvalid,
        ),
      ),
    );
    expect(
      () => analyzer.analyzeRgba8(Uint8List(8), width: -1, height: 2),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          videoScopeBufferInvalid,
        ),
      ),
    );
    expect(
      () => rgbaColorBars(width: 7, height: 4),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          videoScopeBufferInvalid,
        ),
      ),
    );
  });
}
