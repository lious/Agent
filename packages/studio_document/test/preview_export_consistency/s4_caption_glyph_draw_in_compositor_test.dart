import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Task 10 S4 Step 3: shape/layout at full engineering-canvas size and draw
/// glyphs inside the compositor into ProgramFramePixels — not a Flutter
/// overlay and not libass burn-in.
void main() {
  test('blitGlyphCoverageIntoProgramFrame composites coverage with motion opacity',
      () {
    final base = Uint8List(8 * 4 * 4); // 8x4 black opaque
    for (var i = 0; i < base.length; i += 4) {
      base[i + 3] = 255;
    }
    final frame = ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 'base-0',
      ),
      width: 8,
      height: 4,
      rgba: base,
    );
    // 2x2 white coverage at (3,1)
    final coverage = Uint8List.fromList([255, 255, 255, 255]);
    final out = blitGlyphCoverageIntoProgramFrame(
      frame,
      coverage: coverage,
      coverageWidth: 2,
      coverageHeight: 2,
      destX: 3,
      destY: 1,
      fillR: 255,
      fillG: 255,
      fillB: 0,
      opacityPermille: 1000,
    );
    expect(out.width, 8);
    expect(out.height, 4);
    final i = (1 * 8 + 3) * 4;
    expect(out.rgba[i], 255);
    expect(out.rgba[i + 1], 255);
    expect(out.rgba[i + 2], 0);
    expect(out.rgba[i + 3], 255);
    // Untouched corner stays black.
    expect(out.rgba[0], 0);
    expect(out.rgba[1], 0);
    expect(out.rgba[2], 0);
  });

  test(
    'drawCaptionsOntoProgramFrame uses full canvas CaptionCanvas and motion sampler',
    () {
      final canvasW = 64;
      final canvasH = 36;
      final rgba = Uint8List(canvasW * canvasH * 4);
      for (var i = 0; i < rgba.length; i += 4) {
        rgba[i + 3] = 255;
      }
      final base = ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 's4-base',
        ),
        width: canvasW,
        height: canvasH,
        rgba: rgba,
      );
      final fps = FrameRate(30, 1);
      // Caption covers frame 0; text will be drawn via injected coverage
      // provider that records the CaptionCanvas size it was asked to use.
      CaptionCanvas? seenCanvas;
      final drawn = drawCaptionsOntoProgramFrame(
        base: base,
        sequenceFps: fps,
        deliveryFrameIndex: 0,
        engineeringCanvasWidth: canvasW,
        engineeringCanvasHeight: canvasH,
        captions: [
          CaptionProgramDrawEntry(
            id: 'cap1',
            start: Q.of(0),
            end: Q.of(1),
            text: 'Hi',
            motion: CaptionMotionSpec(),
          ),
        ],
        coverageForCaption: ({
          required String captionId,
          required String text,
          required CaptionCanvas canvas,
          required CaptionMotionFrame motion,
        }) {
          seenCanvas = canvas;
          expect(canvas.widthPx, canvasW);
          expect(canvas.heightPx, canvasH);
          // Simple 4x4 block centered-ish via dest from motion offsets.
          return CaptionGlyphCoverage(
            coverage: Uint8List.fromList(List.filled(16, 255)),
            width: 4,
            height: 4,
            originX: canvas.widthPx ~/ 2 - 2 + motion.offsetXPx,
            originY: canvas.heightPx ~/ 2 - 2 + motion.offsetYPx,
            fillR: 0,
            fillG: 255,
            fillB: 0,
          );
        },
      );
      expect(seenCanvas, isNotNull);
      expect(seenCanvas!.widthPx, canvasW);
      expect(seenCanvas!.heightPx, canvasH);
      // Green glyph pixels present near canvas center.
      final cx = canvasW ~/ 2;
      final cy = canvasH ~/ 2;
      final i = (cy * canvasW + cx) * 4;
      expect(drawn.rgba[i + 1], 255);
      expect(drawn.frame.effectEvaluationId, contains('caption'));
    },
  );

  test('drawCaptionsOntoProgramFrame refuses monitor-sized layout canvas', () {
    final rgba = Uint8List(64 * 36 * 4);
    final base = ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 's4-base',
      ),
      width: 64,
      height: 36,
      rgba: rgba,
    );
    expect(
      () => drawCaptionsOntoProgramFrame(
        base: base,
        sequenceFps: FrameRate(30, 1),
        deliveryFrameIndex: 0,
        engineeringCanvasWidth: 1920,
        engineeringCanvasHeight: 1080,
        captions: const [],
        coverageForCaption: ({
          required String captionId,
          required String text,
          required CaptionCanvas canvas,
          required CaptionMotionFrame motion,
        }) =>
            throw StateError('unused'),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S4_CAPTION_LAYOUT_NOT_FULL_CANVAS',
        ),
      ),
    );
  });
}
