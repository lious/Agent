import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/caption_shaper_coverage.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

ProjectDocument _localVideo() => ProjectDocument.fromJson(
      jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
          as Map<String, dynamic>,
    );

ProjectDocument _withCaption(ProjectDocument p) {
  var serial = 0;
  final versions = <String, int>{};
  ProjectDocument edit(ProjectDocument d, EditOperation op) => applyEdit(
        d,
        op,
        newId: () => 'cap-${serial++}',
        nextVersion: (id) =>
            '${versions.update(id, (v) => v + 1, ifAbsent: () => 20)}',
      );
  final cue = CaptionCue(
    'cap1',
    TimeRange(Q.of(0), Q.of(1)),
    'Hi',
    manualFields: {'text', 'timing'},
  );
  return edit(p, SetCaptions(CaptionStore([cue])));
}

void main() {
  test(
    'TimelineVideoGraph refuses captions; strip + compositor redraws glyphs',
    () async {
      final withCap = _withCaption(_localVideo());
      expect((withCap.toJson()['captions'] as List), isNotEmpty);

      expect(
        () => TimelineVideoGraph(withCap),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CAPTION_RENDER_POLICY_NOT_IMPLEMENTED',
          ),
        ),
      );

      final raw = Map<String, dynamic>.from(withCap.toJson());
      final stripped = projectDocumentJsonWithoutCaptionsForVideoGraph(raw);
      expect((stripped['captions'] as List), isEmpty);
      try {
        TimelineVideoGraph(
          ProjectDocument.fromJson(stripped),
          allowSourceCanvasMismatch: true,
        );
      } on StudioException catch (e) {
        expect(e.code, isNot('CAPTION_RENDER_POLICY_NOT_IMPLEMENTED'));
      }

      final entries = captionEntriesFromProjectJson(raw);
      expect(entries, isNotEmpty);

      final fontFile = File(
        'packages/studio_text_shaper/test/fixtures/latin_primary.ttf',
      );
      expect(fontFile.existsSync(), isTrue);
      final coverage = coverageForCaptionFromFontBytes(
        fontBytes: Uint8List.fromList(fontFile.readAsBytesSync()),
        fontRef: 'font:latin',
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        sequenceFps: FrameRate(30, 1),
        coverageForCaption: coverage,
        nativeFrameSource: (input) async {
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'b-${input.deliveryFrameIndex}',
            ),
            width: 64,
            height: 36,
            rgba: opaqueBlackProgramRgba(64, 36),
          );
        },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final pixels = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: entries,
            captionFonts: const ['font:latin'],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: stripped,
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      var lit = 0;
      for (var i = 0; i < pixels.rgba.length; i += 4) {
        if ((pixels.rgba[i] | pixels.rgba[i + 1] | pixels.rgba[i + 2]) > 0) {
          lit++;
        }
      }
      expect(
        lit,
        greaterThan(0),
        reason:
            'same project captions must be drawn after strip-for-video-graph',
      );
    },
  );
}
