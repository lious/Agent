import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_audio_gain_keyframe_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _clipLongId = 'clip-a38-long';
const _clipShortId = 'clip-a38-short';
const _clipLockedGainId = 'clip-a38-locked-gain';
const _clipLockedTrackId = 'clip-a38-locked-track';

doc.ProjectDocument _buildDocument({
  bool includeLockedTrack = false,
  bool includeLockedGainClip = false,
}) {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((tr) => tr['kind'] == 'video');
  final baseClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a38';
  ((raw['assets'] as List).first['streams'] as List).add({
    'channelLayout': 'stereo',
    'channels': 2,
    'codec': 'aac',
    'color': null,
    'duration': {'d': 1, 'n': '10'},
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
    List<String> lockedFields = const [],
  }) {
    final c = jsonDecode(jsonEncode(baseClip)) as Map<String, dynamic>;
    c['id'] = id;
    c['trackId'] = trackId;
    c['name'] = name;
    c['effectIds'] = <String>[];
    if (lockedFields.isNotEmpty) {
      c['lockedFields'] = lockedFields;
    }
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
    'id': 'track-a38-1',
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': '音频轨 1',
    'order': 2,
    'locked': false,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [
      makeAudioClip(
        id: _clipLongId,
        trackId: 'track-a38-1',
        name: '长音频片段',
        startSec: 0,
        durationSec: 4,
      ),
      makeAudioClip(
        id: _clipShortId,
        trackId: 'track-a38-1',
        name: '短音频片段',
        startSec: 4,
        durationSec: 2,
      ),
      if (includeLockedGainClip)
        makeAudioClip(
          id: _clipLockedGainId,
          trackId: 'track-a38-1',
          name: '锁定增益片段',
          startSec: 6,
          durationSec: 2,
          lockedFields: const ['gain'],
        ),
    ],
  });

  if (includeLockedTrack) {
    tracks.add({
      'id': 'track-a38-locked',
      'sequenceId': seq['id'],
      'kind': 'audio',
      'name': '锁定音频轨',
      'order': 3,
      'locked': true,
      'targeted': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'busId': seq['masterBusId'],
      'items': [
        makeAudioClip(
          id: _clipLockedTrackId,
          trackId: 'track-a38-locked',
          name: '锁定轨片段',
          startSec: 0,
          durationSec: 2,
        ),
      ],
    });
  }

  seq['duration'] = {'n': includeLockedGainClip ? '8' : '6', 'd': 1};
  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _createSession({
  bool includeLockedTrack = false,
  bool includeLockedGainClip = false,
}) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(
    _buildDocument(
      includeLockedTrack: includeLockedTrack,
      includeLockedGainClip: includeLockedGainClip,
    ),
  );
  return session;
}

List<Map<String, dynamic>> _gainKeyframesOf(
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

Widget _wrapControls(
  DesktopWorkbenchSession session, {
  Size viewport = const Size(1280, 800),
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: viewport),
      child: Scaffold(
        body: SingleChildScrollView(
          child: InspectorAudioGainKeyframeControls(
            controller: session.professional,
          ),
        ),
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

void main() {
  setUp(() {
    AudioGainEnvelopeClipboard.shared.resetForTest();
  });

  tearDown(() {
    AudioGainEnvelopeClipboard.shared.resetForTest();
  });

  group('Slice A38: InspectorAudioGainKeyframeControls envelope copy/paste & dynamic skin', () {
    test('T1: clipboard & planEnvelopePaste preserve exact decimals, clamp time/gain & deduplicate', () {
      final clipboard = AudioGainEnvelopeClipboard.shared;
      expect(clipboard.hasSnapshot, isFalse);

      final samples = <AudioEnvelopeKeyframeEntry>[
        AudioEnvelopeKeyframeEntry(
          localTime: doc.Q.of(0),
          valueDb: -80.0,
          interpolation: 'linear',
        ),
        AudioEnvelopeKeyframeEntry(
          localTime: doc.Q.of(1),
          valueDb: -6.25,
          interpolation: 'hold',
        ),
        AudioEnvelopeKeyframeEntry(
          localTime: doc.Q.of(3),
          valueDb: -3.14,
          interpolation: 'linear',
        ),
        AudioEnvelopeKeyframeEntry(
          localTime: doc.Q.of(4),
          valueDb: 18.0,
          interpolation: 'hold',
        ),
      ];
      clipboard.copy(sourceClipId: _clipLongId, keyframes: samples);
      expect(clipboard.hasSnapshot, isTrue);
      expect(clipboard.sourceClipId, _clipLongId);
      expect(clipboard.keyframes.length, 4);

      // Paste onto a shorter 2s clip: 3s & 4s both clamp to 2s and deduplicate (keeping last).
      final plan = InspectorAudioGainKeyframeControls.planEnvelopePaste(
        clipboard.keyframes,
        targetClipDuration: doc.Q.of(2),
      );
      expect(plan.clampedTimeCount, 2);
      expect(plan.clampedGainCount, 1);
      expect(plan.deduplicatedCount, 1);
      expect(plan.keyframes.length, 3);
      expect(plan.keyframes[0].valueDb, closeTo(-80.0, 1e-9));
      expect(plan.keyframes[1].valueDb, closeTo(-6.25, 1e-9));
      expect(plan.keyframes[1].interpolation, 'hold');
      expect(plan.keyframes[2].localTime, doc.Q.of(2));
      expect(plan.keyframes[2].valueDb, 12.0);
      expect(plan.keyframes[2].interpolation, 'hold');

      clipboard.clear();
      expect(clipboard.hasSnapshot, isFalse);
    });

    testWidgets(
      'T2: cross-clip copy & paste preserves exact decimals, reports short-clip clamp & supports 1-step Undo/Redo',
      (tester) async {
        final session = _createSession();
        addTearDown(session.dispose);

        // Seed 3 precise keyframes on 4s long clip (one at 3s exceeds 2s short clip).
        session.professional.applyDocumentEditOperation(
          doc.CompoundEditOperation(
            <doc.EditOperation>[
              doc.SetGainKeyframe(_clipLongId, doc.Q.of(0), -80.0, interpolation: 'linear'),
              doc.SetGainKeyframe(_clipLongId, doc.Q.of(1), -6.25, interpolation: 'hold'),
              doc.SetGainKeyframe(_clipLongId, doc.Q.of(3), -3.14, interpolation: 'linear'),
            ],
            label: 'seed-long-clip',
          ),
        );
        // Seed 1 existing keyframe on short clip to prove replacement + 1-step Undo restores it.
        session.professional.applyDocumentEditOperation(
          doc.SetGainKeyframe(_clipShortId, doc.Q(BigInt.from(1), BigInt.from(2)), -12.0),
        );

        session.selectClip(_clipLongId);
        await tester.pumpWidget(_wrapControls(session));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.copyEnvelopeKey),
        );
        expect(AudioGainEnvelopeClipboard.shared.hasSnapshot, isTrue);

        // Switch to 2s short clip and paste.
        session.selectClip(_clipShortId);
        await tester.pumpAndSettle();
        final undoBeforePaste = session.undoDepth;

        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.pasteEnvelopeKey),
        );
        expect(session.undoDepth, undoBeforePaste + 1);

        var shortKfs = _gainKeyframesOf(session.professional.nleDocument, _clipShortId);
        expect(shortKfs.length, 3);
        expect((shortKfs[0]['value'] as num).toDouble(), closeTo(-80.0, 1e-9));
        expect((shortKfs[1]['value'] as num).toDouble(), closeTo(-6.25, 1e-9));
        expect(shortKfs[1]['interpolation'], 'hold');
        expect((shortKfs[2]['value'] as num).toDouble(), closeTo(-3.14, 1e-9));

        final feedbackText = tester.widget<Text>(
          find.byKey(InspectorAudioGainKeyframeControls.inlineFeedbackKey),
        );
        expect(feedbackText.data, contains('1 枚超出片段时长'));

        // 1-step Undo restores original single -12.0 dB keyframe.
        session.undo();
        await tester.pumpAndSettle();
        shortKfs = _gainKeyframesOf(session.professional.nleDocument, _clipShortId);
        expect(shortKfs.length, 1);
        expect((shortKfs[0]['value'] as num).toDouble(), closeTo(-12.0, 1e-9));

        // 1-step Redo restores pasted envelope.
        session.redo();
        await tester.pumpAndSettle();
        shortKfs = _gainKeyframesOf(session.professional.nleDocument, _clipShortId);
        expect(shortKfs.length, 3);
        expect((shortKfs[0]['value'] as num).toDouble(), closeTo(-80.0, 1e-9));
      },
    );

    testWidgets(
      'T3: fail-closed on empty keyframes, empty clipboard, multi-select ambiguity, locked track & locked gain field',
      (tester) async {
        final session = _createSession(
          includeLockedTrack: true,
          includeLockedGainClip: true,
        );
        addTearDown(session.dispose);

        session.selectClip(_clipLongId);
        await tester.pumpWidget(_wrapControls(session));
        await tester.pumpAndSettle();

        final initialUndo = session.undoDepth;

        // Copy on 0-keyframe clip does not populate clipboard or write undo.
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.copyEnvelopeKey),
        );
        expect(AudioGainEnvelopeClipboard.shared.hasSnapshot, isFalse);
        expect(session.undoDepth, initialUndo);

        // Paste with empty clipboard writes nothing.
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.pasteEnvelopeKey),
        );
        expect(session.undoDepth, initialUndo);

        // Populate clipboard cleanly.
        AudioGainEnvelopeClipboard.shared.copy(
          sourceClipId: _clipLongId,
          keyframes: <AudioEnvelopeKeyframeEntry>[
            AudioEnvelopeKeyframeEntry(
              localTime: doc.Q.of(0),
              valueDb: -6.0,
              interpolation: 'linear',
            ),
          ],
        );

        // Multi-select ambiguity refuses paste.
        session.selectClip(_clipLongId);
        session.selectClip(_clipShortId, additive: true);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.pasteEnvelopeKey),
        );
        expect(session.undoDepth, initialUndo);
        expect(
          tester
              .widget<Text>(
                find.byKey(InspectorAudioGainKeyframeControls.inlineFeedbackKey),
              )
              .data,
          contains('AMBIGUOUS_AUDIO_SELECTION'),
        );

        // Locked audio track refuses paste with FIELD_LOCKED.
        session.selectClip(_clipLockedTrackId);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.pasteEnvelopeKey),
        );
        expect(session.undoDepth, initialUndo);
        expect(
          _gainKeyframesOf(session.professional.nleDocument, _clipLockedTrackId),
          isEmpty,
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(InspectorAudioGainKeyframeControls.inlineFeedbackKey),
              )
              .data,
          contains('FIELD_LOCKED'),
        );

        // Locked gain field refuses paste with FIELD_LOCKED.
        session.selectClip(_clipLockedGainId);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.pasteEnvelopeKey),
        );
        expect(session.undoDepth, initialUndo);
        expect(
          _gainKeyframesOf(session.professional.nleDocument, _clipLockedGainId),
          isEmpty,
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(InspectorAudioGainKeyframeControls.inlineFeedbackKey),
              )
              .data,
          contains('FIELD_LOCKED'),
        );
      },
    );

    testWidgets(
      'T3b: unselected audio clip paste fails closed & identical repeat paste is zero-net-change preserving Redo stack',
      (tester) async {
        final session = _createSession();
        addTearDown(session.dispose);

        // Seed 2 keyframes on long clip, copy them to clipboard.
        session.professional.applyDocumentEditOperation(
          doc.CompoundEditOperation(
            <doc.EditOperation>[
              doc.SetGainKeyframe(_clipLongId, doc.Q.of(0), -6.25, interpolation: 'linear'),
              doc.SetGainKeyframe(_clipLongId, doc.Q.of(1), -3.14, interpolation: 'hold'),
            ],
            label: 'seed-t3b',
          ),
        );
        // Put 1 different keyframe on short clip, then undo it so Redo stack is non-empty!
        session.professional.applyDocumentEditOperation(
          doc.SetGainKeyframe(_clipShortId, doc.Q.of(0), -18.0),
        );
        session.undo();
        expect(session.canRedo, isTrue);

        session.selectClip(_clipLongId);
        await tester.pumpWidget(_wrapControls(session));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.copyEnvelopeKey),
        );
        expect(AudioGainEnvelopeClipboard.shared.hasSnapshot, isTrue);

        // Case 1: Identical repeat paste on _clipLongId must be zero-net-change and preserve Redo stack!
        final undoBeforeRepeat = session.undoDepth;
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.pasteEnvelopeKey),
        );
        expect(session.undoDepth, undoBeforeRepeat);
        expect(session.canRedo, isTrue);
        expect(
          tester
              .widget<Text>(
                find.byKey(InspectorAudioGainKeyframeControls.inlineFeedbackKey),
              )
              .data,
          contains('目标片段包络已一致'),
        );

        // Case 2: Clear selection (no audio clip selected -> fallback-to-first).
        // Pasting must fail closed and NOT overwrite the first audio clip.
        session.clearSelection();
        await tester.pumpAndSettle();
        final kfsBeforeUnselected = _gainKeyframesOf(
          session.professional.nleDocument,
          _clipLongId,
        );
        final undoBeforeUnselected = session.undoDepth;
        AudioGainEnvelopeClipboard.shared.copy(
          sourceClipId: _clipShortId,
          keyframes: <AudioEnvelopeKeyframeEntry>[
            AudioEnvelopeKeyframeEntry(
              localTime: doc.Q.of(0),
              valueDb: -42.0,
              interpolation: 'linear',
            ),
          ],
        );
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.pasteEnvelopeKey),
        );
        expect(session.undoDepth, undoBeforeUnselected);
        expect(session.canRedo, isTrue);
        expect(
          _gainKeyframesOf(session.professional.nleDocument, _clipLongId),
          kfsBeforeUnselected,
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(InspectorAudioGainKeyframeControls.inlineFeedbackKey),
              )
              .data,
          contains('请先选中要粘贴的目标音频片段'),
        );
      },
    );

    testWidgets(
      'T4: EditingBayPalette dynamic skins update panel chrome & keep default darkPro identical',
      (tester) async {
        final session = _createSession();
        addTearDown(session.dispose);
        session.selectClip(_clipLongId);

        // Default darkPro theme.
        await tester.pumpWidget(_wrapControls(session));
        await tester.pumpAndSettle();
        final darkContainer = tester.widget<Container>(
          find.byKey(InspectorAudioGainKeyframeControls.panelKey),
        );
        final darkDecoration = darkContainer.decoration! as BoxDecoration;
        expect(darkDecoration.color, const Color(EditingBayTokens.canvas));

        // Light studio + emerald accent.
        final lightTheme = EditingBayTokens.themeDataFor(
          skinMode: EditingBaySkinMode.lightStudio,
          accentPreset: EditingBayAccentPreset.emerald,
        );
        await tester.pumpWidget(_wrapControls(session, theme: lightTheme));
        await tester.pumpAndSettle();
        final lightContainer = tester.widget<Container>(
          find.byKey(InspectorAudioGainKeyframeControls.panelKey),
        );
        final lightDecoration = lightContainer.decoration! as BoxDecoration;
        expect(
          lightDecoration.color,
          isNot(const Color(EditingBayTokens.canvas)),
        );
        expect(
          lightDecoration.color,
          Color(
            EditingBayPalette.resolve(
              skinMode: EditingBaySkinMode.lightStudio,
              accentPreset: EditingBayAccentPreset.emerald,
            ).canvas,
          ),
        );

        // High contrast light.
        final hcTheme = EditingBayTokens.themeDataFor(
          skinMode: EditingBaySkinMode.highContrastLight,
          accentPreset: EditingBayAccentPreset.amber,
        );
        await tester.pumpWidget(_wrapControls(session, theme: hcTheme));
        await tester.pumpAndSettle();
        final hcContainer = tester.widget<Container>(
          find.byKey(InspectorAudioGainKeyframeControls.panelKey),
        );
        final hcDecoration = hcContainer.decoration! as BoxDecoration;
        expect(
          hcDecoration.color,
          Color(
            EditingBayPalette.resolve(
              skinMode: EditingBaySkinMode.highContrastLight,
              accentPreset: EditingBayAccentPreset.amber,
            ).canvas,
          ),
        );
      },
    );

    testWidgets(
      'T5: 3-viewport zero overflow, >=48dp targets, semantics & static Web-safe redlines',
      (tester) async {
        final session = _createSession();
        addTearDown(session.dispose);
        session.selectClip(_clipLongId);

        final handle = tester.ensureSemantics();
        try {
          for (final size in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(_wrapControls(session, viewport: size));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            for (final key in const <Key>[
              InspectorAudioGainKeyframeControls.copyEnvelopeKey,
              InspectorAudioGainKeyframeControls.pasteEnvelopeKey,
            ]) {
              final finder = find.byKey(key);
              expect(finder, findsOneWidget);
              final box = tester.getSize(finder);
              expect(box.width, greaterThanOrEqualTo(48.0));
              expect(box.height, greaterThanOrEqualTo(48.0));
              final node = tester.getSemantics(finder);
              expect(node.flagsCollection.isButton, isTrue);
              expect(node.flagsCollection.isEnabled, Tristate.isTrue);
            }
          }
        } finally {
          handle.dispose();
        }

        final src = File('lib/inspector_audio_gain_keyframe_controls.dart')
            .readAsStringSync();
        for (final banned in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'showDialog(',
          'AlertDialog(',
          'showModalBottomSheet(',
          'DateTime.now(',
          'Timer.',
          'Color(0x',
          'syncLock',
          '剪映式',
        ]) {
          expect(src.contains(banned), isFalse, reason: 'Found banned: $banned');
        }
        expect(src.contains('EditingBayPalette.of(context)'), isTrue);
      },
    );
  });
}
