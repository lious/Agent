import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_envelope_loudness_strip.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

const _clipAId = 'clip-a26-1';
const _clipBId = 'clip-a26-2';

doc.ProjectDocument _buildDocument({bool includeAudioClip = true}) {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((tr) => tr['kind'] == 'video');
  final baseClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a26';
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
    required String trackId,
    required String name,
    required int startSec,
    required int durationSec,
  }) {
    final c = jsonDecode(jsonEncode(baseClip)) as Map<String, dynamic>;
    c['id'] = id;
    c['trackId'] = trackId;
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
    'id': 'track-a1',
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
    'items': includeAudioClip
        ? [
            makeAudioClip(
              id: _clipAId,
              trackId: 'track-a1',
              name: 'Voice A',
              startSec: 0,
              durationSec: 1,
            ),
            makeAudioClip(
              id: _clipBId,
              trackId: 'track-a1',
              name: 'Voice B',
              startSec: 1,
              durationSec: 2,
            ),
          ]
        : const <Object>[],
  });

  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _createSession({bool includeAudioClip = true}) {
  final session = DesktopWorkbenchSession();
  session.commitProfessional(
    const {},
    clips: includeAudioClip
        ? const [
            WorkbenchClip(
              id: _clipAId,
              label: 'Voice A',
              trackId: 'track-a1',
              startUs: 0,
              durationUs: 3000000,
            ),
            WorkbenchClip(
              id: _clipBId,
              label: 'Voice B',
              trackId: 'track-a1',
              startUs: 3000000,
              durationUs: 3000000,
            ),
          ]
        : const [],
  );
  session.professional.bindNleDocument(
    _buildDocument(includeAudioClip: includeAudioClip),
  );
  return session;
}

void main() {
  group('Slice A26: AudioEnvelopeLoudnessStrip CapCut polish', () {
    testWidgets(
      'T1: 5-state liveRegion statusBadgeKey and liveRegion targetBadgeKey',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final semanticsHandle = tester.ensureSemantics();
        try {
          // 1. Empty audio state
          final emptySession = _createSession(includeAudioClip: false);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioEnvelopeLoudnessStrip(
                    controller: emptySession.professional,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
              matching: find.textContaining('无可用音频片段'),
            ),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioEnvelopeLoudnessStrip.targetBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // 2. Ready (0 keyframes) state
          final session = _createSession();
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioEnvelopeLoudnessStrip(
                    controller: session.professional,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
              matching: find.textContaining('待设包络（就绪）'),
            ),
            findsOneWidget,
          );

          // 3. Ready (envelope keyframes present) state
          await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey));
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
              matching: find.textContaining('已设包络 2 点（就绪）'),
            ),
            findsOneWidget,
          );

          // 4. Master muted warning state
          await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.masterMuteKey));
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
              matching: find.textContaining('主总线已静音'),
            ),
            findsOneWidget,
          );

          // 5. Ambiguous multi-select state
          session.selectClip(_clipAId);
          session.selectClip(_clipBId, additive: true);
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
              matching: find.textContaining('多选歧义'),
            ),
            findsOneWidget,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T2: all 16 fixed buttons & track chips have MergeSemantics, button/selected flags, and >=48x48dp touch targets',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final semanticsHandle = tester.ensureSemantics();
        try {
          final session = _createSession();
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioEnvelopeLoudnessStrip(
                    controller: session.professional,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final keys = <Key>[
            AudioEnvelopeLoudnessStrip.fadeIn500msKey,
            AudioEnvelopeLoudnessStrip.fadeIn1000msKey,
            AudioEnvelopeLoudnessStrip.fadeIn2000msKey,
            AudioEnvelopeLoudnessStrip.fadeOut500msKey,
            AudioEnvelopeLoudnessStrip.fadeOut1000msKey,
            AudioEnvelopeLoudnessStrip.fadeOut2000msKey,
            AudioEnvelopeLoudnessStrip.clearEnvelopeKey,
            AudioEnvelopeLoudnessStrip.masterGainMinusKey,
            AudioEnvelopeLoudnessStrip.masterGainResetKey,
            AudioEnvelopeLoudnessStrip.masterGainPlusKey,
            AudioEnvelopeLoudnessStrip.masterPanLeftKey,
            AudioEnvelopeLoudnessStrip.masterPanCenterKey,
            AudioEnvelopeLoudnessStrip.masterPanRightKey,
            AudioEnvelopeLoudnessStrip.masterMuteKey,
            AudioEnvelopeLoudnessStrip.masterSoloKey,
            AudioEnvelopeLoudnessStrip.copySummaryKey,
            AudioEnvelopeLoudnessStrip.trackChipKey('track-a1'),
          ];

          for (final k in keys) {
            final finder = find.byKey(k);
            expect(finder, findsOneWidget, reason: 'Missing $k');
            final size = tester.getSize(finder);
            expect(
              size.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: 'Width < 48 for $k',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: 'Height < 48 for $k',
            );
            final node = tester.getSemantics(finder);
            expect(
              node.flagsCollection.isButton,
              isTrue,
              reason: 'Expected button semantics for $k',
            );
          }

          // Track A1 chip is active -> selected == isTrue
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioEnvelopeLoudnessStrip.trackChipKey('track-a1')),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          // Master mute inactive -> selected == isFalse
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioEnvelopeLoudnessStrip.masterMuteKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T3: onSummaryCopied callback, liveRegion copiedBadgeKey, and multi-path timer-free reset',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final copiedPayloads = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => null,
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final semanticsHandle = tester.ensureSemantics();
        try {
          final session1 = _createSession();
          final session2 = _createSession();
          final loudness1 = EditorLoudnessMeterController();
          final loudness2 = EditorLoudnessMeterController();

          Widget buildHost(
            DesktopWorkbenchSession s,
            EditorLoudnessMeterController l,
          ) {
            return MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioEnvelopeLoudnessStrip(
                    controller: s.professional,
                    loudnessController: l,
                    onSummaryCopied: copiedPayloads.add,
                  ),
                ),
              ),
            );
          }

          await tester.pumpWidget(buildHost(session1, loudness1));
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.copySummaryKey));
          await tester.pumpAndSettle();

          expect(copiedPayloads.length, 1);
          expect(
            copiedPayloads.single,
            contains('defaultExportUsesLimiter == false'),
          );
          expect(
            find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // Path 1: switching track chip resets copied badge without Timer
          final tracks = (session1.professional.nleDocument.toJson()['sequences']
                  as List)
              .first['tracks'] as List;
          final videoTrackId = (tracks.first as Map)['id'] as String;
          await tester.tap(
            find.byKey(AudioEnvelopeLoudnessStrip.trackChipKey(videoTrackId)),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again, then Path 2: session selection change resets copied badge
          await tester.tap(
            find.byKey(AudioEnvelopeLoudnessStrip.trackChipKey('track-a1')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.copySummaryKey));
          await tester.pumpAndSettle();
          expect(
            find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
            findsOneWidget,
          );
          session1.selectClip(_clipBId);
          await tester.pumpAndSettle();
          expect(
            find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again, then Path 3: didUpdateWidget swapping controller/loudness resets copied badge
          await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.copySummaryKey));
          await tester.pumpAndSettle();
          expect(
            find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.pumpWidget(buildHost(session2, loudness2));
          await tester.pumpAndSettle();
          expect(
            find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
            findsNothing,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T4: multi-select Fail-Closed leaves document unchanged and single-clip fade Undo is 1-step atomic',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = _createSession();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioEnvelopeLoudnessStrip(
                  controller: session.professional,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Multi-select Fail-Closed
        session.selectClip(_clipAId);
        session.selectClip(_clipBId, additive: true);
        await tester.pumpAndSettle();
        final beforeJson = session.professional.nleDocument.toJson().toString();
        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey));
        await tester.pumpAndSettle();
        expect(session.professional.nleDocument.toJson().toString(), beforeJson);
        expect(find.textContaining('AMBIGUOUS_AUDIO_SELECTION：当前多选了 2 条音频片段'), findsOneWidget);

        // Single-select 1-step atomic Undo
        session.selectClip(_clipAId);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
            matching: find.textContaining('已设包络 2 点（就绪）'),
          ),
          findsOneWidget,
        );
        session.undo();
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(AudioEnvelopeLoudnessStrip.statusBadgeKey),
            matching: find.textContaining('待设包络（就绪）'),
          ),
          findsOneWidget,
        );
      },
    );

    test(
      'T5: static Web-safe, redline, clipBehavior & 5 permanentHonestyLocks guard',
      () {
        final src = File('lib/audio_envelope_loudness_strip.dart')
            .readAsStringSync();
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
          expect(src.contains(forbidden), isFalse, reason: 'Found $forbidden');
        }
        expect(src.contains('Clip.antiAlias'), isTrue);
        expect(src.contains('MergeSemantics'), isTrue);
        expect(src.contains('liveRegion: true'), isTrue);
        expect(AudioEnvelopeLoudnessStrip.permanentHonestyLocks.length, 5);
        expect(
          AudioEnvelopeLoudnessStrip.permanentHonestyLocks,
          containsAll(const [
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
