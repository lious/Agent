import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_audio_gain_keyframe_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _buildDocument({
  bool includeAudioTrack = true,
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
  seq['frameRate'] = {'n': 30, 'd': 1};
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final videoTemplate =
      jsonDecode(jsonEncode((videoTrack['items'] as List).first))
          as Map<String, dynamic>;
  videoTemplate['id'] = 'clip-v1';
  videoTrack['items'] = [videoTemplate];

  if (!includeAudioTrack) {
    return doc.ProjectDocument.fromJson(raw);
  }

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
    c['timelineRange'] = {
      'start': {'n': '$startSec', 'd': 1},
      'duration': {'n': '$durationSec', 'd': 1},
    };
    c['sourceRange'] = {
      'start': {'n': '0', 'd': 1},
      'duration': {'n': '$durationSec', 'd': 1},
    };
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

void _selectAudioClips(DesktopWorkbenchSession session, List<String> ids) {
  for (var i = 0; i < ids.length; i++) {
    session.selectClip(ids[i], additive: i > 0);
  }
}

void main() {
  group('Slice A25: InspectorAudioGainKeyframeControls CapCut polish', () {
    testWidgets(
      'T1: 5-state liveRegion statusBadgeKey, compatible keys, and Fail-Closed copy hide',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final semanticsHandle = tester.ensureSemantics();
        try {
          // 1. Empty audio state (no audio clip)
          final session = DesktopWorkbenchSession();
          session.professional.bindNleDocument(
            _buildDocument(includeAudioTrack: false),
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

          expect(
            find.byKey(InspectorAudioGainKeyframeControls.panelKey),
            findsOneWidget,
          );
          expect(
            find.byKey(InspectorAudioGainKeyframeControls.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(InspectorAudioGainKeyframeControls.statusBadgeKey),
              matching: find.textContaining('无可用音频片段'),
            ),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
          // Fail-Closed: hide copySummaryKey when no audio clip
          expect(
            find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
            findsNothing,
          );

          // 2. Ready (0 keyframes) state
          session.professional.bindNleDocument(
            _buildDocument(),
          );
          session.scrubTo(250000);
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: find.byKey(InspectorAudioGainKeyframeControls.statusBadgeKey),
              matching: find.textContaining('待打点（就绪）'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
            findsOneWidget,
          );

          // 3. Ready (with >=1 keyframe) state
          await tester.tap(
            find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
          );
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: find.byKey(InspectorAudioGainKeyframeControls.statusBadgeKey),
              matching: find.textContaining('已打点 1 个（就绪）'),
            ),
            findsOneWidget,
          );

          // 4. Out-of-clip playhead state
          session.scrubTo(3500000);
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: find.byKey(InspectorAudioGainKeyframeControls.statusBadgeKey),
              matching: find.textContaining('播放头超出片段范围'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
            findsOneWidget,
          );

          // 5. Ambiguous multi-select state
          session.commitProfessional(
            const {},
            clips: const [
              WorkbenchClip(
                id: 'clip-a1',
                label: 'A1-1',
                trackId: 'track-a1',
                startUs: 0,
                durationUs: 2000000,
              ),
              WorkbenchClip(
                id: 'clip-a2',
                label: 'A1-2',
                trackId: 'track-a1',
                startUs: 2000000,
                durationUs: 2000000,
              ),
            ],
          );
          session.professional.bindNleDocument(
            _buildDocument(twoAudioClips: true),
          );
          _selectAudioClips(session, const ['clip-a1', 'clip-a2']);
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: find.byKey(InspectorAudioGainKeyframeControls.statusBadgeKey),
              matching: find.textContaining('多选歧义'),
            ),
            findsOneWidget,
          );
          // Fail-Closed: hide copySummaryKey on ambiguous multi-selection
          expect(
            find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
            findsNothing,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T2: all 9 buttons expose MergeSemantics + Semantics(button, selected, enabled) and liveRegion feedback',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final semanticsHandle = tester.ensureSemantics();
        try {
          final session = DesktopWorkbenchSession();
          session.professional.bindNleDocument(_buildDocument());
          session.scrubTo(500000);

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

          const allButtonKeys = <Key>[
            InspectorAudioGainKeyframeControls.preset0Key,
            InspectorAudioGainKeyframeControls.presetNeg6Key,
            InspectorAudioGainKeyframeControls.presetNeg12Key,
            InspectorAudioGainKeyframeControls.presetNeg96Key,
            InspectorAudioGainKeyframeControls.interpLinearKey,
            InspectorAudioGainKeyframeControls.interpHoldKey,
            InspectorAudioGainKeyframeControls.addButtonKey,
            InspectorAudioGainKeyframeControls.removeButtonKey,
            InspectorAudioGainKeyframeControls.copySummaryKey,
          ];

          for (final key in allButtonKeys) {
            final node = tester.getSemantics(find.byKey(key));
            expect(
              node.flagsCollection.isButton,
              isTrue,
              reason: 'Button $key must expose Semantics(button: true)',
            );
          }

          // Default: -6 dB preset and linear interpolation selected
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.presetNeg6Key),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.presetNeg12Key),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.interpLinearKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.interpHoldKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          // Toggle preset and interpolation
          await tester.tap(
            find.byKey(InspectorAudioGainKeyframeControls.presetNeg12Key),
          );
          await tester.tap(
            find.byKey(InspectorAudioGainKeyframeControls.interpHoldKey),
          );
          await tester.pumpAndSettle();

          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.presetNeg12Key),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.presetNeg6Key),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.interpHoldKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.interpLinearKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          // summaryKey exposes liveRegion
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.summaryKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // Copy button selected toggles on tap
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
          await tester.tap(
            find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    InspectorAudioGainKeyframeControls.copiedNoticeKey,
                  ),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock buildDeterministicGainSummary, clipboard copy, and 3-path timerless reset',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? clipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final doc1 = _buildDocument();
        final s1 =
            InspectorAudioGainKeyframeControls.buildDeterministicGainSummary(
          doc1,
          selectedClipIds: const ['clip-a1'],
          playheadUs: 500000,
          gainDb: -6.0,
          interpolation: 'linear',
        );
        final s2 =
            InspectorAudioGainKeyframeControls.buildDeterministicGainSummary(
          doc1,
          selectedClipIds: const ['clip-a1'],
          playheadUs: 500000,
          gainDb: -6.0,
          interpolation: 'linear',
        );
        expect(s1, equals(s2));
        for (final lock
            in InspectorAudioGainKeyframeControls.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        final sessionA = DesktopWorkbenchSession();
        sessionA.professional.bindNleDocument(_buildDocument());
        sessionA.scrubTo(500000);

        final sessionB = DesktopWorkbenchSession();
        sessionB.professional.bindNleDocument(_buildDocument());
        sessionB.scrubTo(1000000);

        String? callbackCopied;
        var activeController = sessionA.professional;
        late StateSetter outerSetState;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  outerSetState = setState;
                  return SingleChildScrollView(
                    child: InspectorAudioGainKeyframeControls(
                      controller: activeController,
                      onSummaryCopied: (text) => callbackCopied = text,
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger inline feedback first
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('已写入音频音量关键帧'), findsOneWidget);

        // Copy summary
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
        );
        await tester.pumpAndSettle();
        expect(clipboardText, isNotNull);
        expect(callbackCopied, equals(clipboardText));
        expect(
          find.byKey(InspectorAudioGainKeyframeControls.copiedNoticeKey),
          findsOneWidget,
        );

        // Path 1: preset switch resets copiedNoticeKey without Timer
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.preset0Key),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(InspectorAudioGainKeyframeControls.copiedNoticeKey),
          findsNothing,
        );

        // Copy again, then Path 2: session playhead change resets copiedNoticeKey
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(InspectorAudioGainKeyframeControls.copiedNoticeKey),
          findsOneWidget,
        );
        sessionA.scrubTo(1000000);
        await tester.pumpAndSettle();
        expect(
          find.byKey(InspectorAudioGainKeyframeControls.copiedNoticeKey),
          findsNothing,
        );

        // Copy again, then Path 3: didUpdateWidget controller swap resets both copiedNoticeKey and stale inline feedback
        await tester.tap(
          find.byKey(InspectorAudioGainKeyframeControls.copySummaryKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(InspectorAudioGainKeyframeControls.copiedNoticeKey),
          findsOneWidget,
        );
        outerSetState(() {
          activeController = sessionB.professional;
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(InspectorAudioGainKeyframeControls.copiedNoticeKey),
          findsNothing,
        );
        expect(find.textContaining('已写入音频音量关键帧'), findsNothing);
      },
    );

    testWidgets(
      'T4: zero overflow and >=48x48dp touch targets across 1280x800, 390x844, and 844x390',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        const interactiveKeys = <Key>[
          InspectorAudioGainKeyframeControls.preset0Key,
          InspectorAudioGainKeyframeControls.presetNeg6Key,
          InspectorAudioGainKeyframeControls.presetNeg12Key,
          InspectorAudioGainKeyframeControls.presetNeg96Key,
          InspectorAudioGainKeyframeControls.interpLinearKey,
          InspectorAudioGainKeyframeControls.interpHoldKey,
          InspectorAudioGainKeyframeControls.addButtonKey,
          InspectorAudioGainKeyframeControls.removeButtonKey,
          InspectorAudioGainKeyframeControls.copySummaryKey,
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final session = DesktopWorkbenchSession();
          session.professional.bindNleDocument(_buildDocument());
          session.scrubTo(500000);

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
          expect(tester.takeException(), isNull);

          for (final key in interactiveKeys) {
            final rect = tester.getRect(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width < 48dp at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height < 48dp at $size',
            );
          }
        }
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      },
    );

    test(
      'T5: static Web-safe, redline & 6 permanentHonestyLocks guard',
      () {
        expect(
          InspectorAudioGainKeyframeControls.permanentHonestyLocks,
          equals(const <String>[
            'audioSampleGrid48kHz=true',
            'trackMuteSoloUntouched=true',
            'syncModeUntouched=true',
            'i023Closed=false',
            'defaultExportUsesLimiter=false',
            'verifiedOnCloudLinuxOnly=true',
          ]),
        );

        final source = File('lib/inspector_audio_gain_keyframe_controls.dart')
            .readAsStringSync();
        final codeOnly = source
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('///'))
            .join('\n');

        const forbidden = <String>[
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
        ];
        for (final token in forbidden) {
          expect(
            codeOnly.contains(token),
            isFalse,
            reason: 'Forbidden token $token found in code',
          );
        }
      },
    );
  });
}
