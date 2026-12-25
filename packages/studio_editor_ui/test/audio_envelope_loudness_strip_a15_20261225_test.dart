import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_envelope_loudness_strip.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _audioTrack1Id = '01950000-0000-7000-8000-000000001501';
const _audioTrack2Id = '01950000-0000-7000-8000-000000001502';
const _captionTrackId = '01950000-0000-7000-8000-000000001503';
const _audioClipAId = '01950000-0000-7000-8000-000000001511';
const _audioClipBId = '01950000-0000-7000-8000-000000001512';
const _audioClipLockedId = '01950000-0000-7000-8000-000000001513';

doc.ProjectDocument _buildTwoClipAudioDocument({
  bool lockSecondAudioTrack = false,
}) {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final baseClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a15';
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
    'id': _audioTrack1Id,
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': 'A1 人声主轨',
    'order': 2,
    'locked': false,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [
      makeAudioClip(
        id: _audioClipAId,
        trackId: _audioTrack1Id,
        name: 'Voice A',
        startSec: 0,
        durationSec: 1,
      ),
      makeAudioClip(
        id: _audioClipBId,
        trackId: _audioTrack1Id,
        name: 'Voice B',
        startSec: 1,
        durationSec: 2,
      ),
    ],
  });

  tracks.add({
    'id': _audioTrack2Id,
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': 'A2 音乐轨',
    'order': 3,
    'locked': lockSecondAudioTrack,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [
      makeAudioClip(
        id: _audioClipLockedId,
        trackId: _audioTrack2Id,
        name: 'BGM Locked',
        startSec: 0,
        durationSec: 3,
      ),
    ],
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

DesktopWorkbenchSession _createSession({bool lockSecondAudioTrack = false}) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(
    _buildTwoClipAudioDocument(lockSecondAudioTrack: lockSecondAudioTrack),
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

void main() {
  group(
      'Slice A15: AudioEnvelopeLoudnessStrip selection & deterministic summary',
      () {
    testWidgets(
      'T1: single selected audio clip takes priority, honors actual track FIELD_LOCKED, supports 1-step Undo/Redo, and updates target badge',
      (tester) async {
        final session = _createSession(lockSecondAudioTrack: true);
        session.selectClip(_audioClipBId);

        await tester.pumpWidget(_wrapHost(session.professional));
        await tester.pumpAndSettle();

        expect(
          find.byKey(AudioEnvelopeLoudnessStrip.targetBadgeKey),
          findsOneWidget,
        );
        expect(find.textContaining('Voice B'), findsWidgets);

        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey));
        await tester.pumpAndSettle();

        expect(
          _gainKeyframesForClip(session.professional.nleDocument, _audioClipBId)
              .length,
          2,
        );
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, _audioClipAId),
          isEmpty,
        );

        // 1-step Undo restores Voice B cleanly.
        session.undo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, _audioClipBId),
          isEmpty,
        );

        // Redo restores the 2 keyframes, then clearEnvelope removes them in 1 step.
        session.redo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, _audioClipBId)
              .length,
          2,
        );

        await tester
            .tap(find.byKey(AudioEnvelopeLoudnessStrip.clearEnvelopeKey));
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, _audioClipBId),
          isEmpty,
        );

        // Selecting a clip on locked A2 while chip is on A1 still enforces FIELD_LOCKED of A2.
        session.selectClip(_audioClipLockedId);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey));
        await tester.pumpAndSettle();

        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(
          _gainKeyframesForClip(
            session.professional.nleDocument,
            _audioClipLockedId,
          ),
          isEmpty,
        );
      },
    );

    testWidgets(
      'T2: multi-selected audio clips fail-closed with AMBIGUOUS_AUDIO_SELECTION, clearing selection falls back to first clip, and non-audio tracks refuse FEATURE_NOT_IMPLEMENTED',
      (tester) async {
        final session = _createSession();
        session.selectClip(_audioClipAId);
        session.selectClip(_audioClipBId, additive: true);

        await tester.pumpWidget(_wrapHost(session.professional));
        await tester.pumpAndSettle();

        expect(find.textContaining('多选歧义'), findsWidgets);

        await tester
            .tap(find.byKey(AudioEnvelopeLoudnessStrip.fadeIn1000msKey));
        await tester.pumpAndSettle();

        expect(find.textContaining('AMBIGUOUS_AUDIO_SELECTION：当前多选了 2 条音频片段'), findsOneWidget);
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, _audioClipAId),
          isEmpty,
        );
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, _audioClipBId),
          isEmpty,
        );
        expect(find.byType(AlertDialog), findsNothing);

        // Clearing selection falls back to first clip (Voice A).
        session.clearSelection();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey));
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesForClip(session.professional.nleDocument, _audioClipAId)
              .length,
          2,
        );

        // Switching to caption track still fails closed with FEATURE_NOT_IMPLEMENTED.
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.trackChipKey(_captionTrackId)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey));
        await tester.pumpAndSettle();
        expect(find.textContaining('FEATURE_NOT_IMPLEMENTED'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic diagnostics summary copy writes Clipboard, shows inline badge, resets on state change, zero dialogs',
      (tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final s1 =
            AudioEnvelopeLoudnessStrip.buildDeterministicDiagnosticsSummary(
          trackId: _audioTrack1Id,
          trackName: 'A1 人声主轨',
          trackKind: 'audio',
          syncLock: false,
          targetClipId: _audioClipBId,
          targetClipName: 'Voice B',
          ambiguousSelection: false,
          selectedAudioClipCount: 1,
          keyframeCount: 2,
          masterGainDb: -3.0,
          masterPan: 0.0,
          masterMuted: false,
          masterSolo: false,
        );
        final s2 =
            AudioEnvelopeLoudnessStrip.buildDeterministicDiagnosticsSummary(
          trackId: _audioTrack1Id,
          trackName: 'A1 人声主轨',
          trackKind: 'audio',
          syncLock: false,
          targetClipId: _audioClipBId,
          targetClipName: 'Voice B',
          ambiguousSelection: false,
          selectedAudioClipCount: 1,
          keyframeCount: 2,
          masterGainDb: -3.0,
          masterPan: 0.0,
          masterMuted: false,
          masterSolo: false,
        );
        expect(s1, equals(s2));
        for (final lock in AudioEnvelopeLoudnessStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }
        expect(s1, contains('syncLockUntouched=true'));
        expect(s1, contains('sixPlatformVerified=false'));

        final session = _createSession();
        session.selectClip(_audioClipBId);
        final loudness = EditorLoudnessMeterController();
        loudness.measure();

        await tester.pumpWidget(
          _wrapHost(session.professional, loudnessController: loudness),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
          findsNothing,
        );
        await tester.ensureVisible(
          find.byKey(AudioEnvelopeLoudnessStrip.copySummaryKey),
        );
        await tester.tap(find.byKey(AudioEnvelopeLoudnessStrip.copySummaryKey));
        await tester.pumpAndSettle();

        expect(copiedText, isNotNull);
        expect(copiedText, contains('Voice B'));
        expect(copiedText, contains('defaultExportUsesLimiter == false'));
        expect(copiedText, contains('syncLockUntouched=true'));
        expect(
          find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);

        // Adjusting master bus resets the inline copied badge.
        await tester.ensureVisible(
          find.byKey(AudioEnvelopeLoudnessStrip.masterGainMinusKey),
        );
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.masterGainMinusKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioEnvelopeLoudnessStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero RenderFlex overflow and >=48x48dp touch targets',
      (tester) async {
        final session = _createSession();
        session.selectClip(_audioClipAId);
        session.selectClip(_audioClipBId, additive: true);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(_wrapHost(session.professional, size: size));
          await tester.pumpAndSettle();

          final copySize = tester.getSize(
            find.byKey(AudioEnvelopeLoudnessStrip.copySummaryKey),
          );
          expect(copySize.width, greaterThanOrEqualTo(48.0));
          expect(copySize.height, greaterThanOrEqualTo(48.0));
          expect(tester.takeException(), isNull);
          expect(find.byType(AlertDialog), findsNothing);
        }
      },
    );

    test(
      'T5: static Web-safe and audio redline guard on audio_envelope_loudness_strip.dart',
      () {
        final source = File('lib/audio_envelope_loudness_strip.dart')
            .readAsStringSync();
        final codeOnly = source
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
          'showDialog(',
          'AlertDialog',
          'showModalBottomSheet(',
          'DateTime.now(',
          'Timer.',
          'LimiterExportAdmission',
        ]) {
          expect(
            codeOnly.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found: $forbidden',
          );
        }

        for (final lock in AudioEnvelopeLoudnessStrip.permanentHonestyLocks) {
          expect(codeOnly, contains(lock));
        }
      },
    );
  });
}
