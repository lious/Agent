import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _audioTrackId1 = '01950000-0000-7000-8000-000000000601';
const _audioTrackId2 = '01950000-0000-7000-8000-000000000602';
const _audioClipId1 = '01950000-0000-7000-8000-000000000611';
const _audioClipId2 = '01950000-0000-7000-8000-000000000612';
const _captionTrackId = '01950000-0000-7000-8000-000000000603';

doc.ProjectDocument _buildTwoAudioFixture() {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final templateClip1 = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;
  final templateClip2 = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a16';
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

  templateClip1['id'] = _audioClipId1;
  (templateClip1['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
  templateClip1['trackId'] = _audioTrackId1;
  templateClip1['name'] = 'Voiceover A1';
  templateClip1['effectIds'] = <String>[];

  templateClip2['id'] = _audioClipId2;
  (templateClip2['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
  templateClip2['trackId'] = _audioTrackId2;
  templateClip2['name'] = 'BGM A2';
  templateClip2['effectIds'] = <String>[];

  tracks.add({
    'id': _audioTrackId1,
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': 'A1 人声轨',
    'order': 2,
    'locked': false,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [templateClip1],
  });

  tracks.add({
    'id': _audioTrackId2,
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': 'A2 背景音乐',
    'order': 3,
    'locked': false,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [templateClip2],
  });

  tracks.add({
    'id': _captionTrackId,
    'sequenceId': seq['id'],
    'kind': 'caption',
    'name': 'C1 字幕轨',
    'order': 4,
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

DesktopWorkbenchSession _createTwoAudioSession() {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_buildTwoAudioFixture());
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

List<Map> _gainKeyframesForClip(doc.ProjectDocument document, String clipId) {
  final effects = (document.toJson()['effects'] as List).cast<Map>();
  for (final e in effects) {
    final owner = e['owner'] as Map?;
    if (e['type'] == 'gain' &&
        owner != null &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId) {
      final kfs = e['keyframes'] as List?;
      return kfs == null ? const <Map>[] : kfs.cast<Map>();
    }
  }
  return const <Map>[];
}

void main() {
  group('Slice A16: AudioMixerKeyframesStrip selection sync, track filter & summary', () {
    testWidgets(
      'T1: timeline single audio selection auto-targets clip with 1-step Undo/Redo and supports manual chip override',
      (WidgetTester tester) async {
        final session = _createTwoAudioSession();
        session.selectClip(_audioClipId2);

        await tester.pumpWidget(_wrapHost(session.professional));
        await tester.pumpAndSettle();

        expect(find.byKey(AudioMixerKeyframesStrip.statusBadgeKey), findsOneWidget);
        final statusText = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(AudioMixerKeyframesStrip.statusBadgeKey),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(statusText, contains('BGM A2'));

        // Adding a keyframe targets the selected second clip, not the first.
        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.addKeyframeKey));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.addKeyframeKey));
        await tester.pumpAndSettle();

        expect(_gainKeyframesForClip(session.professional.nleDocument, _audioClipId2), hasLength(1));
        expect(_gainKeyframesForClip(session.professional.nleDocument, _audioClipId1), isEmpty);

        // 1-step Undo / Redo works on the timeline-targeted edit.
        session.undo();
        await tester.pumpAndSettle();
        expect(_gainKeyframesForClip(session.professional.nleDocument, _audioClipId2), isEmpty);

        session.redo();
        await tester.pumpAndSettle();
        expect(_gainKeyframesForClip(session.professional.nleDocument, _audioClipId2), hasLength(1));

        // Manual chip click overrides target to A1, then timeline selection change re-syncs.
        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.clipChipKey(_audioClipId1)));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.clipChipKey(_audioClipId1)));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.gainPresetKey(-6)));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.gainPresetKey(-6)));
        await tester.pumpAndSettle();

        final statusAfterManual = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(AudioMixerKeyframesStrip.statusBadgeKey),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(statusAfterManual, contains('Voiceover A1'));

        session.selectClip(_audioClipId1);
        await tester.pumpAndSettle();
        session.selectClip(_audioClipId2);
        await tester.pumpAndSettle();
        final statusAfterTimelineChange = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(AudioMixerKeyframesStrip.statusBadgeKey),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(statusAfterTimelineChange, contains('BGM A2'));
      },
    );

    testWidgets(
      'T2: multi-selected audio clips fail closed with AMBIGUOUS_AUDIO_SELECTION and track filter chips filter cleanly',
      (WidgetTester tester) async {
        final session = _createTwoAudioSession();
        session.selectClip(_audioClipId1);
        session.selectClip(_audioClipId2, additive: true);

        await tester.pumpWidget(_wrapHost(session.professional));
        await tester.pumpAndSettle();

        final statusText = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(AudioMixerKeyframesStrip.statusBadgeKey),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(statusText, contains('多选歧义'));

        // Attempting static gain or keyframe write must fail closed with zero mutation.
        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.gainPresetKey(3)));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.gainPresetKey(3)));
        await tester.pumpAndSettle();

        expect(find.byKey(AudioMixerKeyframesStrip.feedbackBannerKey), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(AudioMixerKeyframesStrip.feedbackBannerKey),
            matching: find.textContaining('AMBIGUOUS_AUDIO_SELECTION'),
          ),
          findsOneWidget,
        );
        expect(_gainKeyframesForClip(session.professional.nleDocument, _audioClipId1), isEmpty);
        expect(_gainKeyframesForClip(session.professional.nleDocument, _audioClipId2), isEmpty);

        // Filter chips: default all -> audio only -> visual/caption only.
        expect(find.byKey(AudioMixerKeyframesStrip.muteKey(_audioTrackId1)), findsOneWidget);
        expect(find.byKey(AudioMixerKeyframesStrip.muteKey(_captionTrackId)), findsOneWidget);

        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.filterAudioKey));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.filterAudioKey));
        await tester.pumpAndSettle();

        expect(find.byKey(AudioMixerKeyframesStrip.muteKey(_audioTrackId1)), findsOneWidget);
        expect(find.byKey(AudioMixerKeyframesStrip.muteKey(_captionTrackId)), findsNothing);

        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.filterVisualKey));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.filterVisualKey));
        await tester.pumpAndSettle();

        expect(find.byKey(AudioMixerKeyframesStrip.muteKey(_audioTrackId1)), findsNothing);
        expect(find.byKey(AudioMixerKeyframesStrip.muteKey(_captionTrackId)), findsOneWidget);

        // Caption track mute uses the same setTrackMuteSolo command as the track header.
        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.muteKey(_captionTrackId)));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.muteKey(_captionTrackId)));
        await tester.pumpAndSettle();
        expect(find.textContaining('FEATURE_NOT_IMPLEMENTED'), findsNothing);
        expect(session.tracks.firstWhere((track) => track.id == _captionTrackId).muted, isTrue);
      },
    );

    testWidgets(
      'T3: deterministic mixer summary copy writes Clipboard, shows receipt badge, and resets on filter/action',
      (WidgetTester tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
            return null;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final summaryA = AudioMixerKeyframesStrip.buildDeterministicMixerSummary(
          audioTrackCount: 2,
          mutedAudioTrackCount: 1,
          soloAudioTrackCount: 0,
          visualCaptionTrackCount: 2,
          activeFilterLabel: '全部',
          targetClipLabel: 'BGM A2',
          ambiguousSelection: false,
          staticGainDb: -3.0,
          keyframeCount: 2,
        );
        final summaryB = AudioMixerKeyframesStrip.buildDeterministicMixerSummary(
          audioTrackCount: 2,
          mutedAudioTrackCount: 1,
          soloAudioTrackCount: 0,
          visualCaptionTrackCount: 2,
          activeFilterLabel: '全部',
          targetClipLabel: 'BGM A2',
          ambiguousSelection: false,
          staticGainDb: -3.0,
          keyframeCount: 2,
        );
        expect(summaryA, equals(summaryB));
        for (final lock in AudioMixerKeyframesStrip.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
        }
        expect(summaryA, contains('syncLockUntouched=true; sixPlatformVerified=false'));

        final session = _createTwoAudioSession();
        await tester.pumpWidget(_wrapHost(session.professional));
        await tester.pumpAndSettle();

        expect(find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey), findsNothing);
        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.copySummaryKey));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.copySummaryKey));
        await tester.pumpAndSettle();

        expect(copiedText, isNotNull);
        for (final lock in AudioMixerKeyframesStrip.permanentHonestyLocks) {
          expect(copiedText, contains(lock));
        }
        expect(find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey), findsOneWidget);

        // Switching filter resets copied receipt badge.
        await tester.ensureVisible(find.byKey(AudioMixerKeyframesStrip.filterAudioKey));
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.filterAudioKey));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero RenderFlex overflow and >=48x48dp touch targets',
      (WidgetTester tester) async {
        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final session = _createTwoAudioSession();
          await tester.pumpWidget(_wrapHost(session.professional, size: size));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'No overflow on $size');

          for (final key in const <Key>[
            AudioMixerKeyframesStrip.copySummaryKey,
            AudioMixerKeyframesStrip.filterAllKey,
            AudioMixerKeyframesStrip.filterAudioKey,
            AudioMixerKeyframesStrip.filterVisualKey,
          ]) {
            final boxSize = tester.getSize(find.byKey(key));
            expect(boxSize.width, greaterThanOrEqualTo(48.0), reason: '$key width on $size');
            expect(boxSize.height, greaterThanOrEqualTo(48.0), reason: '$key height on $size');
          }
        }
      },
    );

    test('T5: static Web-safe and audio redline guard on audio_mixer_keyframes_strip.dart', () {
      final raw = File('lib/audio_mixer_keyframes_strip.dart').readAsStringSync();
      final codeOnly = raw
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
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
        'DateTime.now',
        'Timer.',
        'LimiterExportAdmission',
        'pa_mainloop',
      ]) {
        expect(codeOnly.contains(forbidden), isFalse, reason: 'Forbidden token: $forbidden');
      }
      for (final lock in AudioMixerKeyframesStrip.permanentHonestyLocks) {
        expect(codeOnly.contains(lock), isTrue, reason: 'Missing honesty lock: $lock');
      }
    });
  });
}
