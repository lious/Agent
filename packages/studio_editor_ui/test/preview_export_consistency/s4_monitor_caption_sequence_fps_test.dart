import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

/// Design 4.9: the monitor shows the program frame that already has captions
/// drawn by the compositor. Caption hit testing needs the sequence frame rate.
/// The monitor snapshot leaves [NormalizedTimelineSnapshot.fixedProjectJson]
/// null so picture sampling stays on the live workbench document. That must
/// not make caption drawing fail with S4_CAPTION_SEQUENCE_FPS_REQUIRED while
/// export, which pins fixedProjectJson, can draw the same captions.
doc.ProjectDocument _docWithCaptions() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  const captionTrackId = 'track-caption-monitor-fps';
  tracks.add({
    'id': captionTrackId,
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });
  final cue = doc.CaptionCue(
    'cue:monitor-fps',
    doc.TimeRange(doc.Q.of(0), doc.Q.of(1)),
    'Hello',
  );
  raw['captions'] = [cue.toProjectJson(captionTrackId)];
  return doc.ProjectDocument.fromJson(raw);
}

void main() {
  testWidgets(
    'monitor caption draw has sequence fps without freezing the live document',
    (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      NormalizedTimelineSnapshot? seen;
      final pixels = ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 'monitor-caption-fps',
        ),
        width: 320,
        height: 180,
        rgba: Uint8List(320 * 180 * 4),
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 320,
        canvasHeight: 180,
        coverageForCaption: ({
          required captionId,
          required text,
          required canvas,
          required motion,
        }) {
          // Item 5: null coverage is an honest S4_CAPTION_GLYPH_UNAVAILABLE.
          // This monitor fps test only needs compose to succeed with captions present.
          return doc.CaptionGlyphCoverage(
            coverage: Uint8List.fromList(List.filled(4, 255)),
            width: 2,
            height: 2,
            originX: 2,
            originY: 2,
            fillR: 0,
            fillG: 255,
            fillB: 0,
          );
        },
        nativeFrameSource: (input) {
          seen = input.snapshot;
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'monitor-caption-fps',
            ),
            width: pixels.width,
            height: pixels.height,
            rgba: pixels.rgba,
          );
        },
      );
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.bindNleDocument(_docWithCaptions());

      final bound = session.professional.nleDocument.toJson();
      final boundSeq = (bound['sequences'] as List).first as Map;
      final captionTracks = [
        for (final t in boundSeq['tracks'] as List)
          if (t is Map && t['id'] == 'track-caption-monitor-fps') t['kind'],
      ];
      expect(captionTracks, ['caption']);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProgramCompositorMonitor(
              session: session,
              compositor: compositor,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final statusFinder = find.byKey(const Key('program-compositor-status'));
      if (statusFinder.evaluate().isNotEmpty) {
        // ignore: avoid_print
        print('STATUS: ${tester.widget<Text>(statusFinder).data}');
      }
      expect(seen, isNotNull);
      expect(
        seen!.captionEntries,
        isNotEmpty,
        reason: 'Monitor snapshot must carry project captions',
      );
      expect(seen!.captionSequenceFps, isNotNull);
      expect(seen!.captionSequenceFps!.n, 30);
      expect(seen!.captionSequenceFps!.d, 1);
      expect(
        seen!.fixedProjectJson,
        isNull,
        reason:
            'Monitor must keep sampling the live workbench document, not a frozen export document',
      );

      final status = find.byKey(const Key('program-compositor-status'));
      if (status.evaluate().isNotEmpty) {
        final text = tester.widget<Text>(status).data ?? '';
        expect(
          text.contains('S4_CAPTION_SEQUENCE_FPS_REQUIRED'),
          isFalse,
          reason:
              'Monitor caption draw must know the sequence frame rate without pinning fixedProjectJson',
        );
      }
      expect(
        find.byKey(const Key('program-compositor-scaled')),
        findsOneWidget,
        reason: 'Caption-bearing monitor compose should still show the program frame',
      );
    },
  );
}
