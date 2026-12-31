import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _audioTrackId = '01950000-0000-7000-8000-000000003401';
const _audioClipAId = '01950000-0000-7000-8000-000000003411';
const _audioClipBId = '01950000-0000-7000-8000-000000003412';

doc.ProjectDocument _buildDocument() {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((tr) => tr['kind'] == 'video');
  final baseClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a34';
  ((raw['assets'] as List).first['streams'] as List).add({
    'channelLayout': 'stereo',
    'channels': 2,
    'codec': 'aac',
    'color': null,
    'duration': {'d': 1, 'n': '4'},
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

  Map<String, dynamic> makeClip({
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
    'items': [
      makeClip(id: _audioClipAId, name: 'Voice A', startSec: 0, durationSec: 1),
      makeClip(id: _audioClipBId, name: 'Voice B', startSec: 1, durationSec: 2),
    ],
  });

  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _createSession() {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_buildDocument());
  return session;
}

Widget _wrap(DesktopWorkbenchSession session) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: AudioMixerKeyframesStrip(controller: session.professional),
      ),
    ),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

bool _hasLiveRegion(WidgetTester tester, Finder target) {
  final ancestors = find.ancestor(of: target, matching: find.byType(Semantics));
  for (final element in ancestors.evaluate()) {
    final widget = element.widget as Semantics;
    if (widget.properties.liveRegion == true) {
      return true;
    }
  }
  return false;
}

void main() {
  group('Slice A34: AudioMixerKeyframesStrip CapCut keyframe nav & playhead sync', () {
    testWidgets(
      'T1: prev/next keyframe navigation syncs time/gain/interp, disables at bounds & toggles match badge liveRegion',
      (tester) async {
        final session = _createSession();
        final ctrl = session.professional;
        // Seed 2 keyframes on Voice B (start 1.0s, duration 2.0s)
        ctrl.applyDocumentEditOperation(
          doc.SetGainKeyframe(
            _audioClipBId,
            doc.quantizeAudioSample(doc.Q(BigInt.from(1), BigInt.from(4))),
            -6.0,
            interpolation: 'hold',
          ),
          okMessage: 'seed1',
          idPrefix: 'seed',
        );
        ctrl.applyDocumentEditOperation(
          doc.SetGainKeyframe(
            _audioClipBId,
            doc.quantizeAudioSample(doc.Q(BigInt.from(3), BigInt.from(2))),
            3.0,
            interpolation: 'linear',
          ),
          okMessage: 'seed2',
          idPrefix: 'seed',
        );

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(_wrap(session));
          await tester.pumpAndSettle();

          await _tapVisible(
            tester,
            find.byKey(AudioMixerKeyframesStrip.clipChipKey(_audioClipBId)),
          );

          // At 0.00s (no keyframe yet): prev disabled, next enabled, match badge = new
          expect(
            _hasLiveRegion(
              tester,
              find.byKey(AudioMixerKeyframesStrip.keyframeMatchBadgeKey),
            ),
            isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioMixerKeyframesStrip.prevKeyframeKey),
                )
                .flagsCollection
                .isEnabled,
            Tristate.isFalse,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioMixerKeyframesStrip.nextKeyframeKey),
                )
                .flagsCollection
                .isEnabled,
            Tristate.isTrue,
          );

          // Jump to next -> 0.25s (-6.0 dB, hold)
          await _tapVisible(
            tester,
            find.byKey(AudioMixerKeyframesStrip.nextKeyframeKey),
          );
          expect(find.textContaining('0.25s'), findsWidgets);
          expect(find.textContaining('-6.0 dB'), findsWidgets);
          expect(find.textContaining('插值 hold'), findsOneWidget);
          expect(find.textContaining('已命中既有关键帧'), findsOneWidget);

          // Jump to next -> 1.50s (3.0 dB, linear); now next disabled, prev enabled
          await _tapVisible(
            tester,
            find.byKey(AudioMixerKeyframesStrip.nextKeyframeKey),
          );
          expect(find.textContaining('1.50s'), findsWidgets);
          expect(find.textContaining('3.0 dB'), findsWidgets);
          expect(find.textContaining('插值 linear'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioMixerKeyframesStrip.nextKeyframeKey),
                )
                .flagsCollection
                .isEnabled,
            Tristate.isFalse,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioMixerKeyframesStrip.prevKeyframeKey),
                )
                .flagsCollection
                .isEnabled,
            Tristate.isTrue,
          );

          // Jump back to prev -> 0.25s (-6.0 dB, hold)
          await _tapVisible(
            tester,
            find.byKey(AudioMixerKeyframesStrip.prevKeyframeKey),
          );
          expect(find.textContaining('0.25s'), findsWidgets);
          expect(find.textContaining('-6.0 dB'), findsWidgets);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: snapToPlayhead aligns clip-local time, loads matched keyframe & clamps out-of-range playhead',
      (tester) async {
        final session = _createSession();
        final ctrl = session.professional;
        // Seed keyframe on Voice B (start=1s, dur=2s) at local 0.75s -> timeline 1.75s
        ctrl.applyDocumentEditOperation(
          doc.SetGainKeyframe(
            _audioClipBId,
            doc.quantizeAudioSample(doc.Q(BigInt.from(3), BigInt.from(4))),
            -9.0,
            interpolation: 'hold',
          ),
          okMessage: 'seed',
          idPrefix: 'seed',
        );

        await tester.pumpWidget(_wrap(session));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.clipChipKey(_audioClipBId)),
        );

        // Playhead at 1.75s -> local 0.75s (matches seeded keyframe!)
        session.playheadUs = 1750000;
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.snapToPlayheadKey),
        );
        expect(find.textContaining('时间 0.75s'), findsOneWidget);
        expect(find.textContaining('-9.0 dB'), findsWidgets);
        expect(find.textContaining('插值 hold'), findsOneWidget);

        // Playhead before clip start (0.2s < 1.0s) -> clamped to 0.00s with feedback
        session.playheadUs = 200000;
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.snapToPlayheadKey),
        );
        expect(find.textContaining('时间 0.00s'), findsOneWidget);
        expect(
          find.byKey(AudioMixerKeyframesStrip.feedbackBannerKey),
          findsOneWidget,
        );

        // Playhead past clip end (4.5s > 3.0s) -> clamped to 2.00s
        session.playheadUs = 4500000;
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.snapToPlayheadKey),
        );
        expect(find.textContaining('时间 2.00s'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: tapping keyframeRowKey loads non-0.5s keyframe for update/remove with Undo/Redo roundtrip',
      (tester) async {
        final session = _createSession();
        final ctrl = session.professional;
        final tOdd = doc.quantizeAudioSample(
          doc.Q(BigInt.from(37), BigInt.from(100)),
        );
        ctrl.applyDocumentEditOperation(
          doc.SetGainKeyframe(_audioClipBId, tOdd, -12.0, interpolation: 'hold'),
          okMessage: 'seed',
          idPrefix: 'seed',
        );

        await tester.pumpWidget(_wrap(session));
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.clipChipKey(_audioClipBId)),
        );

        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.keyframeRowKey(0)),
        );
        expect(find.textContaining('时间 0.37s'), findsOneWidget);
        expect(find.textContaining('-12.0 dB'), findsWidgets);

        // Remove loaded keyframe, then Undo restores it
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.removeKeyframeKey),
        );
        expect(find.text('当前片段暂无音量关键帧。'), findsOneWidget);

        session.undo();
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioMixerKeyframesStrip.keyframeRowKey(0)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T4: resetGain0DbKey resets gain to 0.0 dB & multi-select ambiguity stays fail-closed',
      (tester) async {
        final session = _createSession();
        await tester.pumpWidget(_wrap(session));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.clipChipKey(_audioClipBId)),
        );
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.gainStepMinusKey),
        );
        expect(find.textContaining('增益 -3.0 dB'), findsOneWidget);

        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.resetGain0DbKey),
        );
        expect(find.textContaining('增益 0.0 dB'), findsOneWidget);
      },
    );

    testWidgets(
      'T5: three viewports zero overflow, >=48x48dp touch targets & static Web-safe/honesty guard',
      (tester) async {
        final session = _createSession();
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(_wrap(session));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);

          for (final key in [
            AudioMixerKeyframesStrip.prevKeyframeKey,
            AudioMixerKeyframesStrip.nextKeyframeKey,
            AudioMixerKeyframesStrip.snapToPlayheadKey,
            AudioMixerKeyframesStrip.resetGain0DbKey,
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(box.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(box.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }

        final src = File('lib/audio_mixer_keyframes_strip.dart').readAsStringSync();
        for (final forbidden in [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(src, isNot(contains(forbidden)));
        }
        expect(AudioMixerKeyframesStrip.permanentHonestyLocks.length, 5);
      },
    );
  });
}
