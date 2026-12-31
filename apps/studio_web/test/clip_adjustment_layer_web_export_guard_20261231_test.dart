@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_web/wasm_program_compositor.dart';
import 'package:test/test.dart';

ProjectDocument _minimalDoc() => ProjectDocument.empty(
  namespace: Namespace('studio_web', 'local', 'test'),
  projectId: 'p-web-adj',
  title: 'Web Adjustment Guard',
);

NormalizedTimelineSnapshot _snapshot({
  required Map<String, dynamic> fixedProjectJson,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? colorGrades,
  List<Map<String, dynamic>> captionEntries = const [],
  bool burnCaptions = false,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: captionEntries,
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipAdjustmentLayersByClipId: adjustments,
  clipColorGradesByClipId: colorGrades,
  burnCaptions: burnCaptions,
);

void main() {
  setUp(() {
    // Install a minimal stub JS host object so WasmStudioMedia.isHostInstalled
    // returns true and both tryCreateWasmProgramCompositor and
    // registerWasmEncodeS1Override enter the real guard chain (:243-299).
    globalContext.setProperty('studioMediaWasmHost'.toJS, JSObject());
  });

  tearDown(() {
    encodeS1ProgramFrameSequenceOverride = null;
    globalContext.delete('studioMediaWasmHost'.toJS);
  });

  test(
    'T8/T9: real tryCreateWasmProgramCompositor + registerWasmEncodeS1Override enforces exact Web export guard order and caption burn refusal',
    () async {
      final doc = _minimalDoc();
      final compositor = tryCreateWasmProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        liveDocument: () => doc,
        resolveAssetUri: (_) => null,
      );
      expect(compositor, isNotNull);

      registerWasmEncodeS1Override(resolveAssetUri: (_) => null);

      // 1. adjustment: true, lift: 0 + non-identity color grade -> color guard (:243-250) fires first
      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor!,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            adjustments: {
              'clip-a': {'adjustment': true, 'lift': 0.0},
            },
            colorGrades: {
              'clip-a': {'creativeLut': 'warm'},
            },
          ),
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 30,
          fpsDen: 1,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED',
          ),
        ),
      );

      // 2. Both maps carrying shared lift: 1.0 (real export snapshot shape) -> color guard (:243-250) fires before adjustment guard (:267-282)
      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            adjustments: {
              'clip-a': {'adjustment': true, 'lift': 1.0},
            },
            colorGrades: {
              'clip-a': {'lift': 1.0},
            },
          ),
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 30,
          fpsDen: 1,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED',
          ),
        ),
      );

      // 3. Only adjustment map carrying non-identity exposure -> CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED
      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            adjustments: {
              'clip-a': {'adjustment': true, 'lift': 1.0},
            },
          ),
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 30,
          fpsDen: 1,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED',
          ),
        ),
      );

      // 4. Invalid adjustment layer config -> CLIP_ADJUSTMENT_LAYER_INVALID
      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            adjustments: {
              'clip-a': {'adjustment': 'not-a-bool', 'lift': 1.0},
            },
          ),
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 30,
          fpsDen: 1,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_ADJUSTMENT_LAYER_INVALID',
          ),
        ),
      );

      // 5. Identity adjustment layer (lift == 0) + identity color grade -> passes both guards
      try {
        await encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            adjustments: {
              'clip-a': {'adjustment': true, 'lift': 0.0},
            },
            colorGrades: {
              'clip-a': {'lift': 0.0},
            },
          ),
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 30,
          fpsDen: 1,
        );
      } on StudioException catch (error) {
        expect(
          error.code,
          isNot('CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED'),
        );
        expect(
          error.code,
          isNot('CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED'),
        );
        expect(error.code, isNot('CLIP_ADJUSTMENT_LAYER_INVALID'));
      }

      // 6. Caption burn refusal remains unaffected when adjustment/color are identity
      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            adjustments: {
              'clip-a': {'adjustment': true, 'lift': 0.0},
            },
            burnCaptions: true,
            captionEntries: const [
              {'id': 'cap-1', 'text': 'Hello'},
            ],
          ),
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 30,
          fpsDen: 1,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CAPTION_BURN_WEB_EXPORT_UNSUPPORTED',
          ),
        ),
      );
    },
  );
}
