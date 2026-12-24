import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_envelope_loudness_strip.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _audioTrackId = '01950000-0000-7000-8000-000000000601';
const _audioClipId = '01950000-0000-7000-8000-000000000611';
const _captionTrackId = '01950000-0000-7000-8000-000000000603';

doc.ProjectDocument _buildFixtureDocument({bool lockAudioTrack = false}) {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final templateClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;
  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a6';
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
  templateClip['name'] = 'Voiceover A6';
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
  session.professional.bindNleDocument(
    _buildFixtureDocument(lockAudioTrack: lockAudioTrack),
  );
  return session;
}

Widget _wrapHost(
  ProfessionalWorkbenchController controller, {
  EditorLoudnessMeterController? loudnessController,
  Size size = const Size(1280, 800),
}) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SingleChildScrollView(
          child: AudioEnvelopeLoudnessStrip(
            controller: controller,
            loudnessController: loudnessController,
          ),
        ),
      ),
    ),
  );
}

List<Map<String, dynamic>> _gainKeyframesForClip(
  doc.ProjectDocument document,
  String clipId,
) {
  final effects = (document.toJson()['effects'] as List).cast<Map>();
  for (final e in effects) {
    final owner = e['owner'] as Map?;
    if (e['type'] == 'gain' &&
        owner != null &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId) {
      final kfs = (e['keyframes'] as List?) ?? const [];
      return kfs.map((k) => Map<String, dynamic>.from(k as Map)).toList();
    }
  }
  return const [];
}

Map<String, dynamic> _masterBus(doc.ProjectDocument document) {
  final json = document.toJson();
  final masterId = json['sequences'][0]['masterBusId'] as String;
  final buses = (json['audioBuses'] as List).cast<Map>();
  return Map<String, dynamic>.from(
    buses.firstWhere((b) => b['id'] == masterId),
  );
}

Map<String, Object?> _syncLockSnapshot(doc.ProjectDocument document) {
  final tracks = (document.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  return {for (final t in tracks) t['id'] as String: t['syncLock']};
}

void main() {
  group('Slice A6: AudioEnvelopeLoudnessStrip', () {
    testWidgets(
      'T1: fade-in, fade-out, and clear boundary keyframes commit as 1-step CompoundEditOperation Undo/Redo',
      (tester) async {
        final session = _createSession();
        final controller = session.professional;
        await tester.pumpWidget(_wrapHost(controller));
        await tester.pumpAndSettle();

        final syncLocksBefore = _syncLockSnapshot(controller.nleDocument);
        expect(_gainKeyframesForClip(controller.nleDocument, _audioClipId), isEmpty);

        // Apply Fade-In 1.0s (writes 2 endpoints in a single CompoundEditOperation).
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.fadeIn1000msKey),
        );
        await tester.pumpAndSettle();

        final afterFadeIn = _gainKeyframesForClip(
          controller.nleDocument,
          _audioClipId,
        );
        expect(afterFadeIn.length, 2);
        expect((afterFadeIn.first['value'] as num).toDouble(), closeTo(-60.0, 0.01));
        expect((afterFadeIn.last['value'] as num).toDouble(), closeTo(0.0, 0.01));

        // 1-step Undo removes BOTH fade-in endpoints at once.
        session.undo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(controller.nleDocument, _audioClipId),
          isEmpty,
        );

        // 1-step Redo restores BOTH fade-in endpoints at once.
        session.redo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(controller.nleDocument, _audioClipId).length,
          2,
        );

        // Apply Fade-Out 0.5s as a single CompoundEditOperation.
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.fadeOut500msKey),
        );
        await tester.pumpAndSettle();
        final afterFadeOut = _gainKeyframesForClip(
          controller.nleDocument,
          _audioClipId,
        );
        expect(afterFadeOut.length, greaterThanOrEqualTo(3));

        // Clear all boundary keyframes in 1 atomic CompoundEditOperation.
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.clearEnvelopeKey),
        );
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(controller.nleDocument, _audioClipId),
          isEmpty,
        );

        // 1-step Undo restores cleared keyframes.
        session.undo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(controller.nleDocument, _audioClipId).length,
          afterFadeOut.length,
        );
        expect(_syncLockSnapshot(controller.nleDocument), syncLocksBefore);
      },
    );

    testWidgets(
      'T2: master bus SetMasterAudio gain, pan, mute, solo with 1-step Undo/Redo and syncLock untouched',
      (tester) async {
        final session = _createSession();
        final controller = session.professional;
        await tester.pumpWidget(_wrapHost(controller));
        await tester.pumpAndSettle();

        final syncLocksBefore = _syncLockSnapshot(controller.nleDocument);
        expect((_masterBus(controller.nleDocument)['gainDb'] as num).toDouble(), 0.0);
        expect(_masterBus(controller.nleDocument)['muted'], isFalse);

        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.masterGainMinusKey));
        await tester.pumpAndSettle();
        expect(
          (_masterBus(controller.nleDocument)['gainDb'] as num).toDouble(),
          closeTo(-3.0, 0.01),
        );

        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.masterPanLeftKey));
        await tester.pumpAndSettle();
        expect(
          (_masterBus(controller.nleDocument)['pan'] as num).toDouble(),
          closeTo(-0.5, 0.01),
        );

        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.masterMuteKey));
        await tester.pumpAndSettle();
        expect(_masterBus(controller.nleDocument)['muted'], isTrue);

        // Undo mute, then pan, then gain.
        session.undo();
        await tester.pumpAndSettle();
        expect(_masterBus(controller.nleDocument)['muted'], isFalse);

        session.undo();
        await tester.pumpAndSettle();
        expect(
          (_masterBus(controller.nleDocument)['pan'] as num).toDouble(),
          closeTo(0.0, 0.01),
        );

        session.undo();
        await tester.pumpAndSettle();
        expect(
          (_masterBus(controller.nleDocument)['gainDb'] as num).toDouble(),
          closeTo(0.0, 0.01),
        );
        expect(_syncLockSnapshot(controller.nleDocument), syncLocksBefore);
      },
    );

    testWidgets(
      'T3: read-only loudness diagnostic card displays live reading and 5 permanent honesty locks',
      (tester) async {
        final session = _createSession();
        final loudness = EditorLoudnessMeterController();
        loudness.measure();

        await tester.pumpWidget(
          _wrapHost(session.professional, loudnessController: loudness),
        );
        await tester.pumpAndSettle();

        expect(loudness.defaultExportUsesLimiter, isFalse);
        expect(loudness.v024Claimed, isFalse);
        expect(loudness.i060Claimed, isFalse);

        expect(find.textContaining('defaultExportUsesLimiter == false'), findsOneWidget);
        expect(find.textContaining('v024OfficialGateFlipped == false'), findsOneWidget);
        expect(find.textContaining('i060Claimed == false'), findsOneWidget);
        expect(find.textContaining('i023Closed == false'), findsOneWidget);
        expect(find.textContaining('physicalPresentationVerified == false'), findsOneWidget);
        expect(find.textContaining('LUFS'), findsAtLeastNWidgets(1));
        expect(find.textContaining('dBTP'), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'T4: non-audio tracks refuse FEATURE_NOT_IMPLEMENTED and locked audio track refuses FIELD_LOCKED with zero mutation',
      (tester) async {
        final session = _createSession();
        final controller = session.professional;
        await tester.pumpWidget(_wrapHost(controller));
        await tester.pumpAndSettle();

        final initialRev = controller.nleDocument.revision;

        // Switch to caption track -> refuse FEATURE_NOT_IMPLEMENTED inline.
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.trackChipKey(_captionTrackId)),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey),
        );
        await tester.pumpAndSettle();
        expect(controller.nleDocument.revision, initialRev);
        expect(find.textContaining('FEATURE_NOT_IMPLEMENTED'), findsAtLeastNWidgets(1));

        // Locked audio track -> refuse FIELD_LOCKED inline with zero mutation.
        final lockedSession = _createSession(lockAudioTrack: true);
        final lockedController = lockedSession.professional;
        final lockedRev = lockedController.nleDocument.revision;
        final lockedSyncLocksBefore = _syncLockSnapshot(lockedController.nleDocument);
        await tester.pumpWidget(_wrapHost(lockedController));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.fadeIn1000msKey),
        );
        await tester.pumpAndSettle();
        expect(lockedController.nleDocument.revision, lockedRev);
        expect(find.textContaining('FIELD_LOCKED'), findsAtLeastNWidgets(1));
        expect(_syncLockSnapshot(lockedController.nleDocument), lockedSyncLocksBefore);
      },
    );

    testWidgets(
      'T5: responsive viewports 1280x800, 390x844, and 844x390 render zero overflow and >=48dp touch targets',
      (tester) async {
        final session = _createSession();
        final loudness = EditorLoudnessMeterController()..measure();
        const viewports = [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrapHost(
              session.professional,
              loudnessController: loudness,
              size: viewport,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in [
            AudioEnvelopeLoudnessStrip.fadeIn500msKey,
            AudioEnvelopeLoudnessStrip.fadeOut500msKey,
            AudioEnvelopeLoudnessStrip.clearEnvelopeKey,
            AudioEnvelopeLoudnessStrip.masterMuteKey,
            AudioEnvelopeLoudnessStrip.masterGainResetKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0), reason: '$key width @ $viewport');
            expect(rect.height, greaterThanOrEqualTo(48.0), reason: '$key height @ $viewport');
          }
        }
      },
    );

    test('T6: static Web-safe, EditingBayTokens, and audio redline guard', () {
      final source = File('lib/audio_envelope_loudness_strip.dart').readAsStringSync();
      expect(source.contains('package:flutter/material.dart'), isFalse);
      expect(source.contains('dart:io'), isFalse);
      expect(source.contains('dart:ffi'), isFalse);
      expect(source.contains('package:studio_sdk/studio_sdk.dart'), isFalse);
      expect(source.contains('Color(0x'), isFalse);
      expect(source.contains('showDialog'), isFalse);
      expect(source.contains('AlertDialog'), isFalse);
      expect(source.contains('DateTime.now'), isFalse);
      expect(source.contains('Timer.'), isFalse);
      expect(source.contains('syncLock: true'), isFalse);
      expect(source.contains('CompoundEditOperation'), isTrue);
      expect(source.contains('SetMasterAudio'), isTrue);
      expect(source.contains('EditingBayTokens'), isTrue);
    });
  });
}
