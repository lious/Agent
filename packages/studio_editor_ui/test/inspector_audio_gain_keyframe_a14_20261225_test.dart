import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_audio_gain_keyframe_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _buildAudioDocument({
  int fpsNum = 30,
  int fpsDen = 1,
  bool twoAudioClips = false,
}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final streams = (asset['streams'] as List).cast<Map<String, dynamic>>();
  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-1';
  streams.add({
    'channelLayout': 'stereo',
    'channels': 2,
    'codec': 'aac',
    'color': null,
    'duration': {'d': 1, 'n': '6'},
    'height': null,
    'id': audioStreamId,
    'nominalFrameRate': null,
    'pixelFormat': null,
    'profile': null,
    'rotationDeg': 0,
    'sampleRate': 48000,
    'startPTS': '0',
    'timeBase': {'d': 48000, 'n': '1'},
    'type': 'audio',
    'variableFrameRate': false,
    'width': null,
  });

  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['frameRate'] = {'n': fpsNum, 'd': fpsDen};
  Map<String, dynamic> qForFrames(int frames) =>
      doc.Q(BigInt.from(frames * fpsDen), BigInt.from(fpsNum)).toJson();
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final videoTemplate =
      jsonDecode(jsonEncode((videoTrack['items'] as List).first))
          as Map<String, dynamic>;
  videoTemplate['id'] = 'clip-v1';
  if (fpsDen != 1) {
    final dur90 = qForFrames(60);
    seq['duration'] = dur90;
    (videoTemplate['timelineRange'] as Map<String, dynamic>)['duration'] = dur90;
    (videoTemplate['sourceRange'] as Map<String, dynamic>)['duration'] = dur90;
  }
  videoTrack['items'] = [videoTemplate];

  final audioTrack =
      jsonDecode(jsonEncode(videoTrack)) as Map<String, dynamic>;
  audioTrack['id'] = 'track-a1';
  audioTrack['kind'] = 'audio';
  audioTrack['name'] = 'A1';
  audioTrack['order'] = tracks.length;
  audioTrack['busId'] = 'bus-master';
  audioTrack['locked'] = false;

  Map<String, dynamic> makeAudioClip(String id, int startSec, int durationSec) {
    final c = jsonDecode(jsonEncode(videoTemplate)) as Map<String, dynamic>;
    c['id'] = id;
    c['trackId'] = 'track-a1';
    final dur = fpsDen == 1
        ? {'n': '$durationSec', 'd': 1}
        : qForFrames(60);
    final start = fpsDen == 1
        ? {'n': '$startSec', 'd': 1}
        : qForFrames(startSec * 30);
    c['timelineRange'] = {'start': start, 'duration': dur};
    c['sourceRange'] = {'start': {'n': '0', 'd': 1}, 'duration': dur};
    (c['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
    c.remove('officialManualGainLocked');
    return c;
  }

  if (twoAudioClips) {
    seq['duration'] = {'n': '4', 'd': 1};
  }
  audioTrack['items'] = twoAudioClips
      ? [makeAudioClip('clip-a1', 0, 2), makeAudioClip('clip-a2', 2, 2)]
      : [makeAudioClip('clip-a1', 0, 3)];
  tracks.add(audioTrack);
  return doc.ProjectDocument.fromJson(raw);
}

List<Map<String, dynamic>> _gainKeyframesForClip(
  doc.ProjectDocument document,
  String clipId,
) {
  final raw = document.toJson();
  final effects = (raw['effects'] as List? ?? const []).cast<Map>();
  final result = <Map<String, dynamic>>[];
  for (final e in effects) {
    if (e['type'] == 'gain' &&
        e['owner'] is Map &&
        (e['owner'] as Map)['id'] == clipId) {
      for (final kf in (e['keyframes'] as List? ?? const [])) {
        result.add(Map<String, dynamic>.from(kf as Map));
      }
    }
  }
  return result;
}

Color? _outlinedButtonBg(WidgetTester tester, Key key) {
  final btn = tester.widget<OutlinedButton>(find.byKey(key));
  return btn.style?.backgroundColor?.resolve(<WidgetState>{});
}

void main() {
  group('Slice A14: InspectorAudioGainKeyframeControls desktop/mobile ergonomics', () {
    testWidgets(
      'T1: playhead local-time keyframing, 29.97fps 48kHz sample alignment, and 1-step Undo/Redo',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        session.professional.bindNleDocument(_buildAudioDocument());

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InspectorAudioGainKeyframeControls(
                  controller: session.professional,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(InspectorAudioGainKeyframeControls.summaryKey),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(InspectorAudioGainKeyframeControls.summaryKey),
              )
              .data,
          contains('clip-a1'),
        );

        // Write at 0.0s
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, 'clip-a1')
              .length,
          1,
        );

        // Move playhead to 1.5s and write a second keyframe
        session.scrubTo(1500000);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();

        final kfs = _gainKeyframesForClip(
          session.professional.nleDocument,
          'clip-a1',
        );
        expect(kfs.length, 2);
        final times = kfs.map((k) => doc.Q.fromJson(k['localTime'])).toList();
        expect(times.any((t) => t == doc.Q.of(0)), isTrue);
        expect(times.any((t) => t == doc.Q(BigInt.from(3), BigInt.from(2))), isTrue);

        // 1-step Undo rolls back the 1.5s keyframe, Redo restores it
        session.undo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, 'clip-a1')
              .length,
          1,
        );
        session.redo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, 'clip-a1')
              .length,
          2,
        );

        // Remove at 1.5s removes only the 1.5s keyframe
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.removeButtonKey),
        );
        await tester.pumpAndSettle();
        final remaining = _gainKeyframesForClip(
          session.professional.nleDocument,
          'clip-a1',
        );
        expect(remaining.length, 1);
        expect(doc.Q.fromJson(remaining.single['localTime']), doc.Q.of(0));

        // 29.97fps (30000/1001) at frame 1 (~33367 us): frame-quantized time
        // 1001/30000s = 1601.6 samples must be aligned to 48kHz via quantizeAudioSample
        final session2997 = DesktopWorkbenchSession();
        session2997.professional.bindNleDocument(
          _buildAudioDocument(fpsNum: 30000, fpsDen: 1001),
        );
        session2997.scrubTo(33367);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InspectorAudioGainKeyframeControls(
                  controller: session2997.professional,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();

        final kfs2997 = _gainKeyframesForClip(
          session2997.professional.nleDocument,
          'clip-a1',
        );
        expect(kfs2997.length, 1);
        final writtenTime = doc.Q.fromJson(kfs2997.single['localTime']);
        expect(writtenTime > doc.Q.of(0), isTrue);
        expect(doc.quantizeAudioSample(writtenTime), writtenTime);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: single selected audio clip priority, playhead out-of-clip fail-closed (no clamp), multi-select fail-closed, fallback when unselected',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        session.commitProfessional(
          const {},
          clips: const [
            WorkbenchClip(
              id: 'clip-a1',
              trackId: 'A1',
              label: 'Audio 1',
              startUs: 0,
              durationUs: 2000000,
            ),
            WorkbenchClip(
              id: 'clip-a2',
              trackId: 'A1',
              label: 'Audio 2',
              startUs: 2000000,
              durationUs: 2000000,
            ),
          ],
        );
        session.professional.bindNleDocument(
          _buildAudioDocument(twoAudioClips: true),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InspectorAudioGainKeyframeControls(
                  controller: session.professional,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Single-select clip-a2 with playhead at 2.5s -> writes local 0.5s on clip-a2
        session.selectClip('clip-a2');
        session.scrubTo(2500000);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();

        final a2Kfs = _gainKeyframesForClip(
          session.professional.nleDocument,
          'clip-a2',
        );
        expect(a2Kfs.length, 1);
        expect(
          doc.Q.fromJson(a2Kfs.single['localTime']),
          doc.Q(BigInt.from(1), BigInt.from(2)),
        );
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, 'clip-a1'),
          isEmpty,
        );

        // 2. Single-select clip-a2 with playhead at 0.5s (outside clip-a2 [2s, 4s])
        //    -> fail-closed PLAYHEAD_OUT_OF_CLIP, zero document mutation, no clamping to 0s
        session.scrubTo(500000);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('PLAYHEAD_OUT_OF_CLIP'), findsOneWidget);
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, 'clip-a2')
              .length,
          1,
        );

        // 3. Multi-select clip-a1 + clip-a2 -> fail-closed AMBIGUOUS_AUDIO_SELECTION, zero mutation
        session.selectClip('clip-a1', additive: true);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('AMBIGUOUS_AUDIO_SELECTION'), findsOneWidget);
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, 'clip-a1'),
          isEmpty,
        );
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, 'clip-a2')
              .length,
          1,
        );

        // 4. Clear selection at 0.5s -> falls back to first audio clip clip-a1
        session.clearSelection();
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();

        final a1Kfs = _gainKeyframesForClip(
          session.professional.nleDocument,
          'clip-a1',
        );
        expect(a1Kfs.length, 1);
        expect(
          doc.Q.fromJson(a1Kfs.single['localTime']),
          doc.Q(BigInt.from(1), BigInt.from(2)),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: interpolation active accent highlight, 0/-6/-12/-96 dB presets, and zero dialogs',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        session.professional.bindNleDocument(_buildAudioDocument());

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InspectorAudioGainKeyframeControls(
                  controller: session.professional,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Default linear active, -6 dB active
        expect(
          _outlinedButtonBg(
            tester,
            InspectorAudioGainKeyframeControls.interpLinearKey,
          ),
          const Color(EditingBayTokens.accent),
        );
        expect(
          _outlinedButtonBg(
            tester,
            InspectorAudioGainKeyframeControls.interpHoldKey,
          ),
          const Color(EditingBayTokens.surfaceRaised),
        );
        expect(
          _outlinedButtonBg(
            tester,
            InspectorAudioGainKeyframeControls.presetNeg6Key,
          ),
          const Color(EditingBayTokens.accent),
        );

        // Switch to hold + 0 dB preset and write
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.interpHoldKey),
        );
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.preset0Key),
        );
        await tester.pumpAndSettle();

        expect(
          _outlinedButtonBg(
            tester,
            InspectorAudioGainKeyframeControls.interpHoldKey,
          ),
          const Color(EditingBayTokens.accent),
        );
        expect(
          _outlinedButtonBg(
            tester,
            InspectorAudioGainKeyframeControls.preset0Key,
          ),
          const Color(EditingBayTokens.accent),
        );

        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();

        var kfs = _gainKeyframesForClip(
          session.professional.nleDocument,
          'clip-a1',
        );
        expect(kfs.single['interpolation'], 'hold');
        expect((kfs.single['value'] as num).toDouble(), 0.0);

        // Test -12 dB and -96 dB presets
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.presetNeg12Key),
        );
        await tester.pumpAndSettle();
        expect(
          _outlinedButtonBg(
            tester,
            InspectorAudioGainKeyframeControls.presetNeg12Key,
          ),
          const Color(EditingBayTokens.accent),
        );

        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.presetNeg96Key),
        );
        await tester.pumpAndSettle();
        expect(
          _outlinedButtonBg(
            tester,
            InspectorAudioGainKeyframeControls.presetNeg96Key,
          ),
          const Color(EditingBayTokens.accent),
        );

        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();

        kfs = _gainKeyframesForClip(
          session.professional.nleDocument,
          'clip-a1',
        );
        expect((kfs.single['value'] as num).toDouble(), -96.0);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow and >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        final allButtonKeys = <Key>[
          InspectorAudioGainKeyframeControls.interpLinearKey,
          InspectorAudioGainKeyframeControls.interpHoldKey,
          InspectorAudioGainKeyframeControls.preset0Key,
          InspectorAudioGainKeyframeControls.presetNeg6Key,
          InspectorAudioGainKeyframeControls.presetNeg12Key,
          InspectorAudioGainKeyframeControls.presetNeg96Key,
          InspectorAudioGainKeyframeControls.addButtonKey,
          InspectorAudioGainKeyframeControls.removeButtonKey,
        ];

        for (final vp in viewports) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;

          final session = DesktopWorkbenchSession();
          session.professional.bindNleDocument(_buildAudioDocument());

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: ProfessionalInspector(
                    controller: session.professional,
                    tab: '混音',
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final key in allButtonKeys) {
            final size = tester.getSize(find.byKey(key));
            expect(
              size.width,
              greaterThanOrEqualTo(48.0),
              reason: '$key width < 48 on $vp',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(48.0),
              reason: '$key height < 48 on $vp',
            );
          }
          expect(find.byType(AlertDialog), findsNothing);
          expect(tester.takeException(), isNull);
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test('T5: static Web-safe and audio redline guard', () {
      final raw = File(
        'lib/inspector_audio_gain_keyframe_controls.dart',
      ).readAsStringSync();
      final codeOnly = raw
          .split('\n')
          .where((line) {
            final t = line.trimLeft();
            return !t.startsWith('//') &&
                !t.startsWith('/*') &&
                !t.startsWith('*');
          })
          .join('\n');

      for (final forbidden in const <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'Timer.',
        'DateTime.now',
        'LimiterExportAdmission',
        'syncLock',
        'SetAudioTrackState',
      ]) {
        expect(
          codeOnly.contains(forbidden),
          isFalse,
          reason: 'Forbidden token found in code: $forbidden',
        );
      }
    });
  });
}
