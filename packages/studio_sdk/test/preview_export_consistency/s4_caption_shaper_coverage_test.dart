import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/caption_shaper_coverage.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';
import 'package:test/test.dart';

Uint8List _fixture(String name) {
  for (final path in [
    'packages/studio_text_shaper/test/fixtures/$name',
    '../studio_text_shaper/test/fixtures/$name',
    'test/fixtures/$name',
  ]) {
    final f = File(path);
    if (f.existsSync()) return f.readAsBytesSync();
  }
  throw StateError('missing fixture $name (cwd=${Directory.current.path})');
}

void main() {
  late FontRegistry fonts;
  late SharedTextShaper shaper;

  setUp(() {
    fonts = FontRegistry();
    fonts.register(
      FontRecord(
        fontRef: 'font:test-latin',
        bytes: _fixture('latin_primary.ttf'),
        licensedForFallback: true,
      ),
    );
    shaper = SharedTextShaper(fonts);
  });

  test('GlyphRasterizer reports ink origin for a real glyph', () {
    final font = fonts.resolve(fontRef: 'font:test-latin');
    final gid = font.glyphFor(0x41);
    expect(gid, isNotNull);
    final raster = const GlyphRasterizer().rasterize(
      font: font,
      glyphId: gid!,
      pixelSize: 48,
      fillRule: FillRule.nonZero,
    );
    expect(raster.coverage.any((v) => v > 0), isTrue);
    // Origin must be the ink min in y-up local space — not always 0.
    expect(raster.originX != 0 || raster.originY != 0, isTrue);
  });

  test(
    'captionGlyphCoverageFromSharedTextShaper shapes real text into CaptionGlyphCoverage',
    () {
      const canvasW = 320;
      const canvasH = 180;
      final canvas = CaptionCanvas(widthPx: canvasW, heightPx: canvasH);
      final motion = CaptionMotionFrame(
        window: 'hold',
        opacityPermille: 1000,
        scalePermilleX: 1000,
        scalePermilleY: 1000,
        offsetXPx: 0,
        offsetYPx: 0,
        rotationMilliDeg: 0,
        units: const [],
        timing: const CaptionMotionTiming(
          captionDurationMs: 1000,
          enterMs: 0,
          exitMs: 0,
          scaled: false,
        ),
      );
      final glyph = captionGlyphCoverageFromSharedTextShaper(
        shaper: shaper,
        fontRegistry: fonts,
        captionId: 'cue:hi',
        text: 'Hi',
        canvas: canvas,
        motion: motion,
        fontRef: 'font:test-latin',
      );
      expect(glyph, isNotNull);
      expect(glyph!.width, greaterThan(1));
      expect(glyph.height, greaterThan(1));
      expect(glyph.coverage.any((v) => v > 0), isTrue);
      // Coverage origin must sit on the engineering canvas (full size layout).
      expect(glyph.originX, greaterThanOrEqualTo(0));
      expect(glyph.originY, greaterThanOrEqualTo(0));
      expect(glyph.originX + glyph.width, lessThanOrEqualTo(canvasW));
      expect(glyph.originY + glyph.height, lessThanOrEqualTo(canvasH));
      // Default fill is opaque white (no Flutter overlay / libass).
      expect(glyph.fillR, 255);
      expect(glyph.fillG, 255);
      expect(glyph.fillB, 255);
    },
  );

  test(
    'coverageForCaptionFromSharedTextShaper is usable by drawCaptionsOntoProgramFrame',
    () {
      const canvasW = 160;
      const canvasH = 90;
      final rgba = Uint8List(canvasW * canvasH * 4);
      for (var i = 0; i < rgba.length; i += 4) {
        rgba[i + 3] = 255; // opaque black
      }
      final base = ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 's4-shaper-base',
        ),
        width: canvasW,
        height: canvasH,
        rgba: rgba,
      );
      final coverageForCaption = coverageForCaptionFromSharedTextShaper(
        shaper: shaper,
        fontRegistry: fonts,
        fontRef: 'font:test-latin',
      );
      final drawn = drawCaptionsOntoProgramFrame(
        base: base,
        sequenceFps: FrameRate(30, 1),
        deliveryFrameIndex: 0,
        engineeringCanvasWidth: canvasW,
        engineeringCanvasHeight: canvasH,
        captions: [
          CaptionProgramDrawEntry(
            id: 'cue:draw',
            start: Q.of(0),
            end: Q.of(1),
            text: 'A',
            motion: CaptionMotionSpec(),
          ),
        ],
        coverageForCaption: coverageForCaption,
      );
      expect(drawn.frame.effectEvaluationId, contains('caption'));
      // At least one non-black pixel from the shaped glyph.
      var lit = 0;
      for (var i = 0; i < drawn.rgba.length; i += 4) {
        if (drawn.rgba[i] > 0 || drawn.rgba[i + 1] > 0 || drawn.rgba[i + 2] > 0) {
          lit++;
        }
      }
      expect(lit, greaterThan(0));
    },
  );
}
