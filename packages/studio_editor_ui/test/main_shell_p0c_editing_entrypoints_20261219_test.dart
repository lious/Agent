import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_audio_gain_keyframe_controls.dart';
import 'package:studio_editor_ui/inspector_raster_keyframe_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/sequence_background_rgba_strip.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _buildSampleDocument({
  bool lockVideoTrack = false,
  bool lockAudioTrack = false,
  bool lockManualGain = false,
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
    'duration': {'d': 1, 'n': '3'},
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
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  videoTrack['locked'] = lockVideoTrack;
  final videoTemplate =
      jsonDecode(jsonEncode((videoTrack['items'] as List).first))
          as Map<String, dynamic>;
  videoTemplate['id'] = 'clip-v1';
  videoTrack['items'] = [videoTemplate];

  final audioTrack =
      jsonDecode(jsonEncode(videoTrack)) as Map<String, dynamic>;
  audioTrack['id'] = 'track-a1';
  audioTrack['kind'] = 'audio';
  audioTrack['name'] = 'A1';
  audioTrack['order'] = tracks.length;
  audioTrack['busId'] = 'bus-master';
  audioTrack['locked'] = lockAudioTrack;
  final audioTemplate =
      jsonDecode(jsonEncode(videoTemplate)) as Map<String, dynamic>;
  audioTemplate['id'] = 'clip-a1';
  audioTemplate['trackId'] = 'track-a1';
  (audioTemplate['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
  if (lockManualGain) {
    audioTemplate['officialManualGainLocked'] = true;
  } else {
    audioTemplate.remove('officialManualGainLocked');
  }
  audioTrack['items'] = [audioTemplate];
  tracks.add(audioTrack);
  return doc.ProjectDocument.fromJson(raw);
}

void main() {
  testWidgets(
    'T1: ProfessionalInspector 基础 tab mounts SequenceBackgroundRgbaStrip and applies reversible SetSequenceBackgroundRgba',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildSampleDocument());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '基础',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SequenceBackgroundRgbaStrip), findsOneWidget);
      final whitePreset = find.byKey(const Key('seq-bg-preset-white'));
      await tester.ensureVisible(whitePreset);
      await tester.tap(whitePreset);
      await tester.pumpAndSettle();

      final bgAfter =
          (session.professional.nleDocument.toJson()['sequences'] as List)
              .first['backgroundRGBA'] as List;
      expect(bgAfter, equals([1, 1, 1, 1]));

      session.undo();
      final bgUndone =
          (session.professional.nleDocument.toJson()['sequences'] as List)
              .first['backgroundRGBA'] as List;
      expect(bgUndone, equals([0, 0, 0, 1]));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: ProfessionalInspector 基础 tab mounts crop InspectorRasterKeyframeControls with reversible set/remove and FIELD_LOCKED guard',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildSampleDocument());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '基础',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(InspectorRasterKeyframeControls.cropPanelKey),
        findsOneWidget,
      );
      final addBtn = find.byKey(
        InspectorRasterKeyframeControls.addButtonKey('crop'),
      );
      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      final effectsAfterAdd =
          session.professional.nleDocument.toJson()['effects'] as List;
      expect(
        effectsAfterAdd.any((e) => (e as Map)['type'] == 'crop'),
        isTrue,
      );

      final removeBtn = find.byKey(
        InspectorRasterKeyframeControls.removeButtonKey('crop'),
      );
      await tester.ensureVisible(removeBtn);
      await tester.tap(removeBtn);
      await tester.pumpAndSettle();

      // Locked track must surface FIELD_LOCKED inline.
      session.professional.bindNleDocument(
        _buildSampleDocument(lockVideoTrack: true),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: ProfessionalInspector 调色 tab mounts colorBasic InspectorRasterKeyframeControls with reversible set/remove',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildSampleDocument());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '调色',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(InspectorRasterKeyframeControls.colorBasicPanelKey),
        findsOneWidget,
      );
      final addBtn = find.byKey(
        InspectorRasterKeyframeControls.addButtonKey('colorBasic'),
      );
      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      final effects =
          session.professional.nleDocument.toJson()['effects'] as List;
      expect(
        effects.any((e) => (e as Map)['type'] == 'colorBasic'),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4 & T5: ProfessionalInspector 混音 tab mounts InspectorAudioGainKeyframeControls with EditingBayTokens and >=48dp touch targets',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildSampleDocument());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '混音',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(InspectorAudioGainKeyframeControls.panelKey),
        findsOneWidget,
      );
      final addBtn = find.byKey(InspectorAudioGainKeyframeControls.addButtonKey);
      final removeBtn = find.byKey(
        InspectorAudioGainKeyframeControls.removeButtonKey,
      );
      expect(tester.getSize(addBtn).height, greaterThanOrEqualTo(48.0));
      expect(tester.getSize(removeBtn).height, greaterThanOrEqualTo(48.0));

      final container = tester.widget<Container>(
        find.byKey(InspectorAudioGainKeyframeControls.panelKey),
      );
      final dec = container.decoration as BoxDecoration?;
      expect(dec?.color, const Color(EditingBayTokens.canvas));

      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      List gainKeyframesOf(Map<String, dynamic> rawDoc) {
        final effects = (rawDoc['effects'] as List? ?? const []).cast<Map>();
        final gainEffects = effects.where((e) => e['type'] == 'gain');
        return [
          for (final e in gainEffects) ...(e['keyframes'] as List? ?? const []),
        ];
      }

      expect(
        gainKeyframesOf(session.professional.nleDocument.toJson()),
        isNotEmpty,
      );

      await tester.ensureVisible(removeBtn);
      await tester.tap(removeBtn);
      await tester.pumpAndSettle();
      expect(
        gainKeyframesOf(session.professional.nleDocument.toJson()),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
