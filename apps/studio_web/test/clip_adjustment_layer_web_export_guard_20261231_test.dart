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
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipAdjustmentLayersByClipId: adjustments,
);

void main() {
  setUp(() {
    // Install a minimal stub JS host object so WasmStudioMedia.isHostInstalled
    // returns true and both tryCreateWasmProgramCompositor and
    // registerWasmEncodeS1Override enter the real guard chain (:224-257).
    globalContext.setProperty('studioMediaWasmHost'.toJS, JSObject());
  });

  tearDown(() {
    encodeS1ProgramFrameSequenceOverride = null;
    globalContext.delete('studioMediaWasmHost'.toJS);
  });

  test(
    'T9: real tryCreateWasmProgramCompositor + registerWasmEncodeS1Override guards adjustment layers fail-closed',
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

      // 1. Non-identity adjustment layer -> CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED
      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor!,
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

      // 2. Invalid adjustment layer config -> CLIP_ADJUSTMENT_LAYER_INVALID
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

      // 3. Identity adjustment layer (lift == 0) -> passes adjustment guard
      //    (proceeds to downstream video-track check, never throws adjustment refusal)
      try {
        await encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            adjustments: {
              'clip-a': {'adjustment': true, 'lift': 0.0},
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
          isNot('CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED'),
        );
        expect(error.code, isNot('CLIP_ADJUSTMENT_LAYER_INVALID'));
      }
    },
  );
}
