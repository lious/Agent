import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _audioTrackId = '01950000-0000-7000-8000-000000000501';
const _audioClipId = '01950000-0000-7000-8000-000000000511';
const _captionTrackId = '01950000-0000-7000-8000-000000000301';

doc.ProjectDocument _buildFixtureDocument({
  bool lockAudioTrack = false,
}) {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final templateClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;
  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-1';
  ((raw['assets'] as List).first['streams'] as List).add({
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
  templateClip['id'] = _audioClipId;
  (templateClip['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
  templateClip['trackId'] = _audioTrackId;
  templateClip['name'] = 'Voiceover A1';
  templateClip['effectIds'] = <String>[];

  tracks.add({
    'id': _audioTrackId,
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': 'A1 人声轨',
    'order': 2,
    'locked': lockAudioTrack,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [templateClip],
  });

  tracks.add({
    'id': _captionTrackId,
    'sequenceId': seq['id'],
    'kind': 'caption',
    'name': 'C1 字幕轨',
    'order': 3,
    'locked': false,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': null,
    'items': const <Object>[],
  });

  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _createSession({bool lockAudioTrack = false}) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_buildFixtureDocument(
    lockAudioTrack: lockAudioTrack,
  ));
  return session;
}

Widget _wrapHost(
  ProfessionalWorkbenchController controller, {
  Size size = const Size(1280, 800),
}) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SingleChildScrollView(
          child: AudioMixerKeyframesStrip(controller: controller),
        ),
      ),
    ),
  );
}

Map _trackByKind(doc.ProjectDocument document, String kind) {
  final tracks =
      (document.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  return tracks.firstWhere((t) => t['kind'] == kind);
}

List<Map> _gainKeyframesForClip(doc.ProjectDocument document, String clipId) {
  final effects = (document.toJson()['effects'] as List).cast<Map>();
  for (final e in effects) {
    final owner = e['owner'] as Map?;
    if (e['type'] == 'gain' &&
        owner != null &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId) {
      return (e['keyframes'] as List).cast<Map>();
    }
  }
  return const [];
}

double? _staticGainForClip(doc.ProjectDocument document, String clipId) {
  final effects = (document.toJson()['effects'] as List).cast<Map>();
  for (final e in effects) {
    final owner = e['owner'] as Map?;
    if (e['type'] == 'gain' &&
        owner != null &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId) {
      return (e['parameters']['gainDb'] as num?)?.toDouble();
    }
  }
  return null;
}

void main() {
  testWidgets(
    'A5-T1: audio track Mute/Solo commits SetAudioTrackState with 1-step Undo/Redo and keeps syncLock false',
    (tester) async {
      final session = _createSession();
      addTearDown(session.dispose);
      final controller = session.professional;

      await tester.pumpWidget(_wrapHost(controller));
      await tester.pumpAndSettle();

      final beforeSyncLock = _trackByKind(controller.nleDocument, 'audio')['syncLock'];
      final muteBtn = find.byKey(AudioMixerKeyframesStrip.muteKey(_audioTrackId));
      expect(muteBtn, findsOneWidget);
      await tester.ensureVisible(muteBtn);
      await tester.tap(muteBtn);
      await tester.pumpAndSettle();

      expect(_trackByKind(controller.nleDocument, 'audio')['muted'], isTrue);
      expect(_trackByKind(controller.nleDocument, 'audio')['syncLock'], beforeSyncLock);

      session.undo();
      await tester.pumpAndSettle();
      expect(_trackByKind(controller.nleDocument, 'audio')['muted'], isFalse);

      session.redo();
      await tester.pumpAndSettle();
      expect(_trackByKind(controller.nleDocument, 'audio')['muted'], isTrue);

      final soloBtn = find.byKey(AudioMixerKeyframesStrip.soloKey(_audioTrackId));
      await tester.ensureVisible(soloBtn);
      await tester.tap(soloBtn);
      await tester.pumpAndSettle();
      expect(_trackByKind(controller.nleDocument, 'audio')['solo'], isTrue);

      session.undo();
      await tester.pumpAndSettle();
      expect(_trackByKind(controller.nleDocument, 'audio')['solo'], isFalse);
    },
  );

  testWidgets(
    'A5-T2: video and caption track Mute/Solo honestly refuse FEATURE_NOT_IMPLEMENTED inline with zero mutation and zero dialog',
    (tester) async {
      final session = _createSession();
      addTearDown(session.dispose);
      final controller = session.professional;
      final videoTrackId =
          _trackByKind(controller.nleDocument, 'video')['id'] as String;
      final beforeJson = controller.nleDocument.toJson().toString();

      await tester.pumpWidget(_wrapHost(controller));
      await tester.pumpAndSettle();

      final vMute = find.byKey(AudioMixerKeyframesStrip.muteKey(videoTrackId));
      await tester.ensureVisible(vMute);
      await tester.tap(vMute);
      await tester.pumpAndSettle();

      expect(find.textContaining('FEATURE_NOT_IMPLEMENTED'), findsWidgets);
      expect(controller.nleDocument.toJson().toString(), beforeJson);
      expect(find.byType(AlertDialog), findsNothing);

      final cSolo =
          find.byKey(AudioMixerKeyframesStrip.soloKey(_captionTrackId));
      await tester.ensureVisible(cSolo);
      await tester.tap(cSolo);
      await tester.pumpAndSettle();

      expect(find.textContaining('FEATURE_NOT_IMPLEMENTED'), findsWidgets);
      expect(controller.nleDocument.toJson().toString(), beforeJson);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets(
    'A5-T3: SetClipGain and I-009 SetGainKeyframe / RemoveGainKeyframe round-trip with 1-step Undo/Redo',
    (tester) async {
      final session = _createSession();
      addTearDown(session.dispose);
      final controller = session.professional;

      await tester.pumpWidget(_wrapHost(controller));
      await tester.pumpAndSettle();

      final presetNeg6 = find.byKey(AudioMixerKeyframesStrip.gainPresetKey(-6));
      await tester.ensureVisible(presetNeg6);
      await tester.tap(presetNeg6);
      await tester.pumpAndSettle();
      expect(_staticGainForClip(controller.nleDocument, _audioClipId), -6.0);

      session.undo();
      await tester.pumpAndSettle();
      expect(_staticGainForClip(controller.nleDocument, _audioClipId), isNull);

      session.redo();
      await tester.pumpAndSettle();
      expect(_staticGainForClip(controller.nleDocument, _audioClipId), -6.0);

      final addKf = find.byKey(AudioMixerKeyframesStrip.addKeyframeKey);
      await tester.ensureVisible(addKf);
      await tester.tap(addKf);
      await tester.pumpAndSettle();

      var kfs = _gainKeyframesForClip(controller.nleDocument, _audioClipId);
      expect(kfs.length, 1);
      expect(doc.Q.fromJson(kfs.first['localTime']), doc.Q.of(0));

      final timePlus = find.byKey(AudioMixerKeyframesStrip.timeStepPlusKey);
      await tester.ensureVisible(timePlus);
      await tester.tap(timePlus);
      await tester.pumpAndSettle();

      await tester.ensureVisible(addKf);
      await tester.tap(addKf);
      await tester.pumpAndSettle();
      kfs = _gainKeyframesForClip(controller.nleDocument, _audioClipId);
      expect(kfs.length, 2);

      session.undo();
      await tester.pumpAndSettle();
      expect(
        _gainKeyframesForClip(controller.nleDocument, _audioClipId).length,
        1,
      );

      session.redo();
      await tester.pumpAndSettle();
      expect(
        _gainKeyframesForClip(controller.nleDocument, _audioClipId).length,
        2,
      );

      final removeKf = find.byKey(AudioMixerKeyframesStrip.removeKeyframeKey);
      await tester.ensureVisible(removeKf);
      await tester.tap(removeKf);
      await tester.pumpAndSettle();
      expect(
        _gainKeyframesForClip(controller.nleDocument, _audioClipId).length,
        1,
      );

      session.undo();
      await tester.pumpAndSettle();
      expect(
        _gainKeyframesForClip(controller.nleDocument, _audioClipId).length,
        2,
      );
    },
  );

  testWidgets(
    'A5-T4: locked audio track refuses SetAudioTrackState and SetGainKeyframe inline with FIELD_LOCKED and zero mutation',
    (tester) async {
      final session = _createSession(lockAudioTrack: true);
      addTearDown(session.dispose);
      final controller = session.professional;
      final beforeJson = controller.nleDocument.toJson().toString();

      await tester.pumpWidget(_wrapHost(controller));
      await tester.pumpAndSettle();

      final muteBtn = find.byKey(AudioMixerKeyframesStrip.muteKey(_audioTrackId));
      await tester.ensureVisible(muteBtn);
      await tester.tap(muteBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('FIELD_LOCKED'), findsWidgets);
      expect(controller.nleDocument.toJson().toString(), beforeJson);

      final addKf = find.byKey(AudioMixerKeyframesStrip.addKeyframeKey);
      await tester.ensureVisible(addKf);
      await tester.tap(addKf);
      await tester.pumpAndSettle();

      expect(find.textContaining('FIELD_LOCKED'), findsWidgets);
      expect(controller.nleDocument.toJson().toString(), beforeJson);
    },
  );

  testWidgets(
    'A5-T5: responsive layout at 1280x800, 390x844, and 844x390 has >=48x48dp touch targets and zero overflow',
    (tester) async {
      final session = _createSession();
      addTearDown(session.dispose);
      final controller = session.professional;

      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_wrapHost(controller, size: size));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final key in [
          AudioMixerKeyframesStrip.muteKey(_audioTrackId),
          AudioMixerKeyframesStrip.soloKey(_audioTrackId),
          AudioMixerKeyframesStrip.addKeyframeKey,
          AudioMixerKeyframesStrip.removeKeyframeKey,
        ]) {
          final rect = tester.getRect(find.byKey(key));
          expect(rect.width, greaterThanOrEqualTo(48.0));
          expect(rect.height, greaterThanOrEqualTo(48.0));
        }
      }
    },
  );

  test('A5-T6: static Web-safe and design-token redline guard', () {
    final source = File(
      'lib/audio_mixer_keyframes_strip.dart',
    ).readAsStringSync();
    expect(source, isNot(contains('dart:io')));
    expect(source, isNot(contains('dart:ffi')));
    expect(source, isNot(contains('dart:isolate')));
    expect(source, isNot(contains('dart:html')));
    expect(source, isNot(contains('package:flutter/material.dart')));
    expect(source, isNot(contains('package:studio_sdk/')));
    expect(source, isNot(contains('showDialog')));
    expect(source, isNot(contains('AlertDialog')));
    expect(source, isNot(contains('Color(0x')));
    expect(source, isNot(contains('DateTime.now')));
    expect(source, isNot(contains('Timer.')));
    expect(source, contains('EditingBayTokens'));
    expect(source, contains('FEATURE_NOT_IMPLEMENTED'));
    expect(source, contains('SetAudioTrackState'));
    expect(source, contains('SetGainKeyframe'));
    expect(source, contains('RemoveGainKeyframe'));
  });
}
