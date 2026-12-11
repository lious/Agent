import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  test(
    'drawCaptionsOntoProgramFrame refuses null coverage for non-empty hitting caption',
    () {
      final base = ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 'b',
        ),
        width: 64,
        height: 36,
        rgba: opaqueBlackProgramRgba(64, 36),
      );
      expect(
        () => drawCaptionsOntoProgramFrame(
          base: base,
          sequenceFps: FrameRate(30, 1),
          deliveryFrameIndex: 0,
          engineeringCanvasWidth: 64,
          engineeringCanvasHeight: 36,
          captions: [
            CaptionProgramDrawEntry(
              id: 'c1',
              start: Q.of(0),
              end: Q.of(1),
              text: 'hello',
              motion: CaptionMotionSpec(),
            ),
          ],
          coverageForCaption: ({
            required String captionId,
            required String text,
            required CaptionCanvas canvas,
            required CaptionMotionFrame motion,
          }) =>
              null,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S4_CAPTION_GLYPH_UNAVAILABLE',
          ),
        ),
      );
    },
  );
}
