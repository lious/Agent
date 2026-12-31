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
  projectId: 'p-web-retime',
  title: 'Web Retime Guard',
);

NormalizedTimelineSnapshot _snapshot({
  required Map<String, dynamic> fixedProjectJson,
  Map<String, Map<String, dynamic>>? retime,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipRetimeByClipId: retime,
);

void main() {
  setUp(() {
    globalContext.setProperty('studioMediaWasmHost'.toJS, JSObject());
  });

  tearDown(() {
    encodeS1ProgramFrameSequenceOverride = null;
    globalContext.delete('studioMediaWasmHost'.toJS);
  });

  test(
    'T9: real tryCreateWasmProgramCompositor + registerWasmEncodeS1Override guards clip retime fail-closed',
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

      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor!,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            retime: {
              'clip-a': {'pecReverse': true},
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
            'CLIP_RETIME_WEB_EXPORT_UNSUPPORTED',
          ),
        ),
      );

      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            retime: {
              'clip-a': {'pecFreeze': true},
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
            'CLIP_RETIME_WEB_EXPORT_UNSUPPORTED',
          ),
        ),
      );

      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            retime: {
              'clip-a': {'pecReverse': 'not-a-bool'},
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
            'CLIP_RETIME_INVALID',
          ),
        ),
      );

      try {
        await encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            retime: {
              'clip-a': {'pecReverse': false, 'pecFreeze': false},
            },
          ),
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 30,
          fpsDen: 1,
        );
      } on StudioException catch (error) {
        expect(error.code, isNot('CLIP_RETIME_WEB_EXPORT_UNSUPPORTED'));
        expect(error.code, isNot('CLIP_RETIME_INVALID'));
      }

      // T9 (preservePitch R2): preservePitch-only entry must NOT be refused by
      // CLIP_RETIME_WEB_EXPORT_UNSUPPORTED or CLIP_RETIME_INVALID (Web export
      // produces video only and does not mix or encode program audio).
      try {
        await encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: _snapshot(
            fixedProjectJson: doc.toJson(),
            retime: {
              'clip-a': {'preservePitch': true},
            },
          ),
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 30,
          fpsDen: 1,
        );
      } on StudioException catch (error) {
        expect(error.code, isNot('CLIP_RETIME_WEB_EXPORT_UNSUPPORTED'));
        expect(error.code, isNot('CLIP_RETIME_INVALID'));
      }
    },
  );
}
