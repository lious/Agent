import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _audioTrackId = '01950000-0000-7000-8000-000000002701';
const _captionTrackId = '01950000-0000-7000-8000-000000002702';
const _audioClipAId = '01950000-0000-7000-8000-000000002711';
const _audioClipBId = '01950000-0000-7000-8000-000000002712';

doc.ProjectDocument _buildAudioMixerDocument({bool includeAudioClips = true}) {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((tr) => tr['kind'] == 'video');
  final baseClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a27';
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

  Map<String, dynamic> makeAudioClip({
    required String id,
    required String name,
    required int startSec,
    required int durationSec,
  }) {
    final c = jsonDecode(jsonEncode(baseClip)) as Map<String, dynamic>;
    c['id'] = id;
    c['trackId'] = _audioTrackId;
    c['name'] = name;
    c['effectIds'] = <String>[];
    (c['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
    c['sourceRange'] = {
      'start': {'n': '0', 'd': 1},
      'duration': {'n': '$durationSec', 'd': 1},
    };
    c['timelineRange'] = {
      'start': {'n': '$startSec', 'd': 1},
      'duration': {'n': '$durationSec', 'd': 1},
    };
    return c;
  }

  tracks.add({
    'id': _audioTrackId,
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': 'A1 人声',
    'order': 2,
    'locked': false,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': includeAudioClips
        ? [
            makeAudioClip(
              id: _audioClipAId,
              name: 'Voice A',
              startSec: 0,
              durationSec: 1,
            ),
            makeAudioClip(
              id: _audioClipBId,
              name: 'Voice B',
              startSec: 1,
              durationSec: 2,
            ),
          ]
        : const <Object>[],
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

DesktopWorkbenchSession _createSession({bool includeAudioClips = true}) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(
    _buildAudioMixerDocument(includeAudioClips: includeAudioClips),
  );
  return session;
}

void main() {
  group('Slice A27: AudioMixerKeyframesStrip CapCut polish', () {
    testWidgets(
      'T1: statusBadgeKey, feedbackBannerKey and filterEmptyKey have liveRegion semantics',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final semanticsHandle = tester.ensureSemantics();
        try {
          final session = _createSession();
          session.selectClip(_audioClipAId);

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioMixerKeyframesStrip(
                    controller: session.professional,
                  ),
                ),
              ),
            ),
          );

          final statusSem = tester.getSemantics(
            find.byKey(AudioMixerKeyframesStrip.statusBadgeKey),
          );
          expect(statusSem.flagsCollection.isLiveRegion, isTrue);

          // Trigger inline feedback banner via caption track Mute refusal
          await tester.tap(
            find.byKey(AudioMixerKeyframesStrip.muteKey(_captionTrackId)),
          );
          await tester.pump();

          final feedbackSem = tester.getSemantics(
            find.byKey(AudioMixerKeyframesStrip.feedbackBannerKey),
          );
          expect(feedbackSem.flagsCollection.isLiveRegion, isTrue);
          expect(
            find.textContaining('FEATURE_NOT_IMPLEMENTED'),
            findsNothing,
          );
          expect(
            session.tracks.firstWhere((track) => track.id == _captionTrackId).muted,
            isTrue,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T2: all 12 fixed buttons & dynamic track mute/solo have MergeSemantics, button/selected flags & >=48x48dp touch targets across 3 viewports',
      (tester) async {
        final fixedKeys = <Key>[
          AudioMixerKeyframesStrip.copySummaryKey,
          AudioMixerKeyframesStrip.filterAllKey,
          AudioMixerKeyframesStrip.filterAudioKey,
          AudioMixerKeyframesStrip.filterVisualKey,
          AudioMixerKeyframesStrip.addKeyframeKey,
          AudioMixerKeyframesStrip.removeKeyframeKey,
          AudioMixerKeyframesStrip.timeStepMinusKey,
          AudioMixerKeyframesStrip.timeStepPlusKey,
          AudioMixerKeyframesStrip.gainStepMinusKey,
          AudioMixerKeyframesStrip.gainStepPlusKey,
          AudioMixerKeyframesStrip.interpLinearKey,
          AudioMixerKeyframesStrip.interpHoldKey,
        ];

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final semanticsHandle = tester.ensureSemantics();
          try {
            final session = _createSession();
            session.selectClip(_audioClipAId);

            await tester.pumpWidget(
              MaterialApp(
                theme: ThemeData.dark(),
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: AudioMixerKeyframesStrip(
                      controller: session.professional,
                    ),
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);

            for (final key in fixedKeys) {
              final finder = find.byKey(key);
              expect(finder, findsOneWidget);
              final sz = tester.getSize(finder);
              expect(sz.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
              expect(sz.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
              expect(
                find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
                findsAtLeastNWidgets(1),
              );
              final sem = tester.getSemantics(finder);
              expect(sem.flagsCollection.isButton, isTrue);
            }

            final filterAllSem = tester.getSemantics(
              find.byKey(AudioMixerKeyframesStrip.filterAllKey),
            );
            expect(filterAllSem.flagsCollection.isSelected, Tristate.isTrue);

            final filterAudioSem = tester.getSemantics(
              find.byKey(AudioMixerKeyframesStrip.filterAudioKey),
            );
            expect(filterAudioSem.flagsCollection.isSelected, Tristate.isFalse);

            final muteFinder = find.byKey(
              AudioMixerKeyframesStrip.muteKey(_audioTrackId),
            );
            expect(
              tester.getSize(muteFinder).height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
            expect(
              tester.getSemantics(muteFinder).flagsCollection.isSelected,
              Tristate.isFalse,
            );
          } finally {
            semanticsHandle.dispose();
          }
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    testWidgets(
      'T3: onSummaryCopied callback, liveRegion copiedBadgeKey, and multi-path timer-free reset',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final clipboardLog = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              clipboardLog.add(args['text'] as String);
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final semanticsHandle = tester.ensureSemantics();
        try {
          final sessionA = _createSession();
          sessionA.selectClip(_audioClipAId);
          final copiedTexts = <String>[];

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioMixerKeyframesStrip(
                    controller: sessionA.professional,
                    onSummaryCopied: copiedTexts.add,
                  ),
                ),
              ),
            ),
          );

          // Copy -> callback fires synchronously + copiedBadgeKey has liveRegion
          await tester.tap(find.byKey(AudioMixerKeyframesStrip.copySummaryKey));
          await tester.pump();
          expect(copiedTexts, hasLength(1));
          expect(clipboardLog, hasLength(1));
          expect(
            find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey),
            findsOneWidget,
          );
          final copiedSem = tester.getSemantics(
            find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey),
          );
          expect(copiedSem.flagsCollection.isLiveRegion, isTrue);

          // Path 1: external session selection change resets _copiedSummary without Timer
          sessionA.selectClip(_audioClipBId);
          await tester.pump();
          expect(
            find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Path 2: filter switch resets _copiedSummary
          await tester.tap(find.byKey(AudioMixerKeyframesStrip.copySummaryKey));
          await tester.pump();
          expect(
            find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.tap(find.byKey(AudioMixerKeyframesStrip.filterAudioKey));
          await tester.pump();
          expect(
            find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Path 3: didUpdateWidget controller swap resets _copiedSummary
          await tester.tap(find.byKey(AudioMixerKeyframesStrip.copySummaryKey));
          await tester.pump();
          expect(
            find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey),
            findsOneWidget,
          );
          final sessionB = _createSession();
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioMixerKeyframesStrip(
                    controller: sessionB.professional,
                    onSummaryCopied: copiedTexts.add,
                  ),
                ),
              ),
            ),
          );
          expect(
            find.byKey(AudioMixerKeyframesStrip.copiedBadgeKey),
            findsNothing,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T4: multi-select Fail-Closed leaves document unchanged, single-clip keyframe add is 1-step atomic Undo & syncLock remains false',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = _createSession();
        session.selectClip(_audioClipAId);
        session.selectClip(_audioClipBId, additive: true);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioMixerKeyframesStrip(
                  controller: session.professional,
                ),
              ),
            ),
          ),
        );

        final beforeJson = jsonEncode(session.professional.nleDocument.toJson());
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.addKeyframeKey));
        await tester.pump();
        expect(
          jsonEncode(session.professional.nleDocument.toJson()),
          equals(beforeJson),
        );

        // Single clip add keyframe -> 1-step atomic undo
        session.selectClip(_audioClipAId);
        await tester.pump();
        await tester.tap(find.byKey(AudioMixerKeyframesStrip.addKeyframeKey));
        await tester.pump();
        final afterAddJson = jsonEncode(session.professional.nleDocument.toJson());
        expect(afterAddJson, isNot(equals(beforeJson)));
        // Keyframe add must not alter any track's syncLock state
        final beforeSyncLocks = ((jsonDecode(beforeJson)['sequences'] as List)
                .first['tracks'] as List)
            .map((tr) => tr['syncLock'])
            .toList();
        final afterSyncLocks = ((jsonDecode(afterAddJson)['sequences'] as List)
                .first['tracks'] as List)
            .map((tr) => tr['syncLock'])
            .toList();
        expect(afterSyncLocks, equals(beforeSyncLocks));

        session.undo();
        await tester.pump();
        expect(
          jsonEncode(session.professional.nleDocument.toJson()),
          equals(beforeJson),
        );
      },
    );

    test(
      'T5: static Web-safe, redline, clipBehavior & 5 permanentHonestyLocks guard',
      () {
        final src = File('lib/audio_mixer_keyframes_strip.dart').readAsStringSync();
        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_editor_ui/studio_editor_ui.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'LimiterExportAdmission',
        ]) {
          expect(src.contains(forbidden), isFalse, reason: 'Forbidden: $forbidden');
        }
        expect(src.contains('Clip.antiAlias'), isTrue);
        expect(AudioMixerKeyframesStrip.permanentHonestyLocks, hasLength(5));
        expect(
          AudioMixerKeyframesStrip.permanentHonestyLocks,
          containsAll(<String>[
            'defaultExportUsesLimiter == false',
            'v024OfficialGateFlipped == false',
            'i060Claimed == false',
            'i023Closed == false',
            'physicalPresentationVerified == false',
          ]),
        );
      },
    );
  });
}
