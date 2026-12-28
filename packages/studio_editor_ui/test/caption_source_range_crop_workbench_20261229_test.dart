import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Map<String, dynamic> _buildFixtureProject({
  bool includeClipLocalAndAbsolute = true,
  bool captionTrackLocked = false,
  bool includeExtensions = true,
  bool nonLinearTimeMap = false,
  bool withSpeedCurve = false,
  doc.Q? captionSourceStart,
  doc.Q? captionSourceDuration,
}) {
  final srcStart = captionSourceStart ?? doc.Q.of(2);
  final srcDur = captionSourceDuration ?? doc.Q.of(4);
  final hostRate = doc.Q.of(1);
  final host = <String, dynamic>{
    'candidateId': null,
    'effectIds': <String>[if (withSpeedCurve) 'fx-speed-1'],
    'enabled': true,
    'id': 'clip-1',
    'linkGroupId': null,
    'lockedFields': <String>[],
    'name': 'host.mp4',
    'provenanceId': null,
    'selectionGroupId': null,
    'shotId': null,
    'source': {
      'id': 'asset-1',
      'kind': 'asset',
      'streamId': 'asset-1:stream-0',
      'version': '1',
    },
    'sourceRange': {
      'start': doc.Q.of(0).toJson(),
      'duration': doc.Q.of(20).toJson(),
    },
    'timelineRange': {
      'start': doc.Q.of(0).toJson(),
      'duration': doc.Q.of(20).toJson(),
    },
    'timeMap': nonLinearTimeMap
        ? {
            'kind': 'piecewise',
            'interpolation': 'linear',
            'knots': [
              {'u': doc.Q.of(0).toJson(), 'v': doc.Q.of(0).toJson()},
              {'u': doc.Q.of(20).toJson(), 'v': doc.Q.of(20).toJson()},
            ],
          }
        : {'kind': 'linear', 'rate': hostRate.toJson()},
    'trackId': 'v-track-1',
    'version': '1',
  };

  final projected = nonLinearTimeMap
      ? doc.TimeRange(srcStart, srcDur)
      : doc.projectSourceCaptionTimeline(host, doc.TimeRange(srcStart, srcDur));

  final captions = <Map<String, dynamic>>[
    {
      'id': 'cap-src-1',
      'version': '1',
      'trackId': 'c-track-1',
      'text': 'one two three four',
      'language': 'en',
      'speakerId': null,
      'styleEffectId': null,
      'timelineRange': {
        'start': projected.start.toJson(),
        'duration': projected.duration.toJson(),
      },
      'anchor': {
        'kind': 'source',
        'clipId': 'clip-1',
        'range': {
          'start': srcStart.toJson(),
          'duration': srcDur.toJson(),
        },
      },
      'words': <dynamic>[],
      'manualFields': <String>[],
    },
    if (includeClipLocalAndAbsolute) ...[
      {
        'id': 'cap-local-1',
        'version': '1',
        'trackId': 'c-track-1',
        'text': 'clip local cue',
        'language': 'en',
        'speakerId': null,
        'styleEffectId': null,
        'timelineRange': {
          'start': doc.Q.of(7).toJson(),
          'duration': doc.Q.of(2).toJson(),
        },
        'anchor': {
          'kind': 'clipLocal',
          'clipId': 'clip-1',
          'range': {
            'start': doc.Q.of(7).toJson(),
            'duration': doc.Q.of(2).toJson(),
          },
        },
        'words': <dynamic>[],
        'manualFields': <String>[],
      },
      {
        'id': 'cap-abs-1',
        'version': '1',
        'trackId': 'c-track-1',
        'text': 'absolute cue',
        'language': 'en',
        'speakerId': null,
        'styleEffectId': null,
        'timelineRange': {
          'start': doc.Q.of(10).toJson(),
          'duration': doc.Q.of(2).toJson(),
        },
        'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
        'words': <dynamic>[],
        'manualFields': <String>[],
      },
    ],
  ];

  final extensions = includeExtensions
      ? <String, dynamic>{
          doc.kCaptionMotionExtensionKey: {
            'schema': doc.kCaptionMotionSchemaV2,
            'byCaptionId': {
              'cap-src-1': doc.CaptionMotionSpec(
                enter: doc.CaptionMotionEnter(preset: 'fadeIn', durationMs: 200),
                wordHighlight: doc.CaptionWordHighlight(mode: 'karaoke'),
              ).toJson(),
            },
          },
          doc.kCaptionStyleExtensionKey: {
            'schema': doc.kCaptionStyleExtensionKey,
            'byCaptionId': {
              'cap-src-1': {
                'enabled': true,
                'parameters': {
                  'presetId': 'yellow_outline',
                  'fontSize': 48,
                  'textColor': '#FFE047',
                  'outlineColor': '#000000',
                  'outlineWidth': 3,
                  'backgroundOpacity': 0.0,
                  'bold': true,
                },
              },
            },
          },
          doc.kCaptionWordsExtensionKey: {
            'schema': doc.kCaptionWordsSchemaV1,
            'byCaptionId': {
              'cap-src-1': [
                {'index': 0, 'text': 'one', 'startMs': 0, 'endMs': 1000},
                {'index': 1, 'text': 'two', 'startMs': 1000, 'endMs': 2000},
                {'index': 2, 'text': 'three', 'startMs': 2000, 'endMs': 3000},
                {'index': 3, 'text': 'four', 'startMs': 3000, 'endMs': 4000},
              ],
            },
          },
        }
      : <String, dynamic>{};

  return <String, dynamic>{
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-pro-src-crop',
    'revision': '1',
    'title': 'Pro Source Crop Test',
    'rootSequenceId': 'seq-1',
    'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
    'requiredFeatures': <String>[],
    'defaultFontRef': null,
    'fontRefs': <dynamic>[],
    'assets': [
      {
        'contentFingerprint':
            'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'externalLocator': null,
        'id': 'asset-1',
        'kind': 'video',
        'name': 'host.mp4',
        'originalBlobHash':
            'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'proxyRefs': <dynamic>[],
        'rightsId': 'rights-1',
        'status': 'ready',
        'streams': [
          {
            'channelLayout': null,
            'channels': null,
            'codec': 'h264',
            'color': {
              'alpha': 'none',
              'bitDepth': 8,
              'matrix': 'bt709',
              'primaries': 'bt709',
              'range': 'limited',
              'transfer': 'bt709',
            },
            'duration': doc.Q.of(20).toJson(),
            'height': 180,
            'id': 'asset-1:stream-0',
            'nominalFrameRate': {'d': 1, 'n': 30},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': 320,
          },
        ],
        'version': '1',
      },
    ],
    'blobs': [
      {
        'bytes': '91961',
        'hash':
            'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'mime': 'application/octet-stream',
        'packagePath':
            'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'role': 'original',
      },
    ],
    'rightsRecords': [
      {
        'allowedUses': <String>[],
        'assetIds': ['asset-1'],
        'consentId': null,
        'evidenceBlobHash': null,
        'expiresAt': null,
        'holder': 'unknown',
        'id': 'rights-1',
        'kind': 'license',
        'providerTermsRef': null,
        'statement': 'test',
        'territories': <String>[],
        'verified': false,
      },
    ],
    'audioBuses': [
      {
        'effectIds': <String>[],
        'gainDb': 0,
        'id': 'bus-master',
        'inputBusIds': <String>[],
        'muted': false,
        'name': 'Master',
        'outputBusId': null,
        'pan': 0,
        'solo': false,
      },
    ],
    'sequences': [
      {
        'backgroundRGBA': [0, 0, 0, 1],
        'canvas': {
          'width': 320,
          'height': 180,
          'pixelAspect': {'d': 1, 'n': '1'},
        },
        'duration': doc.Q.of(20).toJson(),
        'frameRate': {'n': 30, 'd': 1},
        'id': 'seq-1',
        'markerIds': <String>[],
        'masterBusId': 'bus-master',
        'name': 'Main',
        'outputColor': 'rec709',
        'sampleRate': 48000,
        'tracks': [
          {
            'busId': null,
            'id': 'v-track-1',
            'items': [host],
            'kind': 'video',
            'locked': false,
            'muted': false,
            'name': 'Video 1',
            'order': 0,
            'sequenceId': 'seq-1',
            'solo': false,
            'syncLock': true,
            'targeted': true,
          },
          {
            'busId': null,
            'id': 'c-track-1',
            'items': <dynamic>[],
            'kind': 'caption',
            'locked': captionTrackLocked,
            'muted': false,
            'name': 'Captions 1',
            'order': 1,
            'sequenceId': 'seq-1',
            'solo': false,
            'syncLock': true,
            'targeted': false,
          },
        ],
        'version': '1',
        'workingColor': 'linear-rec709',
      },
    ],
    'effects': [
      if (withSpeedCurve)
        {
          'id': 'fx-speed-1',
          'version': '1',
          'type': doc.speedCurveEffectType,
          'enabled': true,
          'parameters': {
            'points': [
              {'t': doc.Q.of(0).toJson(), 'rate': doc.Q.of(1, 2).toJson()},
              {'t': doc.Q.of(20).toJson(), 'rate': doc.Q.of(1).toJson()},
            ],
          },
        },
    ],
    'captions': captions,
    'markers': <dynamic>[],
    'briefs': <dynamic>[],
    'characters': <dynamic>[],
    'generationRecords': <dynamic>[],
    'imageDocuments': <dynamic>[],
    'linkGroups': <dynamic>[],
    'modelRefs': <dynamic>[],
    'retainedSources': <dynamic>[],
    'scenes': <dynamic>[],
    'scripts': <dynamic>[],
    'selectionGroups': <dynamic>[],
    'shots': <dynamic>[],
    'transitions': <dynamic>[],
    'extensions': extensions,
  };
}

void _loadProjectIntoSession(
  DesktopWorkbenchSession session,
  Map<String, dynamic> projectJson, {
  double hostGainDb = -3.5,
  bool hostMuted = true,
  double hostRate = 1.0,
}) {
  final raw = jsonDecode(jsonEncode(projectJson)) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map;
  final clips = <WorkbenchClip>[
    WorkbenchClip(
      id: 'clip-1',
      trackId: 'v-track-1',
      label: 'host.mp4',
      startUs: 0,
      durationUs: 20000000,
      sourceInUs: 0,
      rate: hostRate,
      assetId: 'asset-1',
      selected: true,
      muted: hostMuted,
      gainDb: hostGainDb,
    ),
  ];
  final tracks = <WorkbenchTrack>[
    for (final t in (seq['tracks'] as List).cast<Map>())
      WorkbenchTrack(
        id: t['id'] as String,
        locked: t['locked'] as bool,
        muted: t['muted'] as bool,
        solo: t['solo'] as bool,
        syncLock: t['syncLock'] as bool? ?? true,
        visible: true,
        gainDb: 0,
      ),
  ];
  session.commitProfessional(
    {
      ...session.professional.data,
      'nleDocument': raw,
      'trackKinds': {
        for (final t in (seq['tracks'] as List).cast<Map>()) t['id']: t['kind'],
      },
    },
    clips: clips,
    tracks: tracks,
    message: 'fixture ready',
  );
}

DesktopWorkbenchSession _createSession(
  Map<String, dynamic> projectJson, {
  double hostGainDb = -3.5,
  bool hostMuted = true,
  double hostRate = 1.0,
}) {
  final session = DesktopWorkbenchSession();
  _loadProjectIntoSession(
    session,
    projectJson,
    hostGainDb: hostGainDb,
    hostMuted: hostMuted,
    hostRate: hostRate,
  );
  return session;
}

Map<String, dynamic>? _captionById(doc.ProjectDocument d, String id) {
  for (final c in (d.toJson()['captions'] as List).cast<Map>()) {
    if (c['id'] == id) return Map<String, dynamic>.from(c);
  }
  return null;
}

Map<String, dynamic> _hostClipInDoc(doc.ProjectDocument d) {
  final raw = d.toJson();
  final seq = (raw['sequences'] as List).first as Map;
  for (final t in seq['tracks'] as List) {
    for (final item in (t as Map)['items'] as List) {
      if ((item as Map)['id'] == 'clip-1') {
        return Map<String, dynamic>.from(item);
      }
    }
  }
  throw StateError('clip-1 missing');
}

Widget _wrapInspector(DesktopWorkbenchSession session) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      width: 480,
      height: 900,
      child: ListenableBuilder(
        listenable: session,
        builder: (context, _) => ProfessionalInspector(
          controller: session.professional,
          tab: '动态字幕',
        ),
      ),
    ),
  ),
);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'T1 explicit path end-to-end: trimmedStart, trimmedEnd, split, croppedEmpty + 1-step undo/redo & host audio untouched',
    (tester) async {
      final session = _createSession(_buildFixtureProject());
      addTearDown(session.dispose);
      final c = session.professional;

      await tester.pumpWidget(_wrapInspector(session));
      await tester.pumpAndSettle();

      // Panel is mounted in 动态字幕 branch without opening any collapsible section.
      expect(find.byKey(const Key('pro-caption-source-crop-panel')), findsOneWidget);

      final itemFinder = find.byKey(const Key('pro-caption-source-crop-item-cap-src-1'));
      final openFinder = find.byKey(const Key('pro-caption-source-crop-open'));
      expect(itemFinder, findsOneWidget);
      expect(openFinder, findsOneWidget);

      // Touch targets >= 48x48
      final itemSize = tester.getSize(itemFinder);
      expect(itemSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(itemSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

      final openSize = tester.getSize(openFinder);
      expect(openSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(openSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

      // Initially disabled until a source caption is selected.
      expect(tester.widget<FilledButton>(openFinder).onPressed, isNull);

      Future<void> runDialogCrop({
        required String startMs,
        required String durMs,
        required void Function() assertPreview,
      }) async {
        await _tapVisible(tester, itemFinder);
        expect(tester.widget<FilledButton>(openFinder).onPressed, isNotNull);
        await _tapVisible(tester, openFinder);

        expect(find.byKey(const Key('pro-caption-source-crop-dialog')), findsOneWidget);
        expect(find.textContaining('字幕编号：cap-src-1'), findsOneWidget);
        expect(find.textContaining('原文：one two three four'), findsOneWidget);
        expect(find.textContaining('裁切前源区间：'), findsOneWidget);
        expect(find.textContaining('裁切前时间线区间：'), findsOneWidget);
        expect(find.textContaining('拟去掉源区间：'), findsOneWidget);

        final cancelFinder = find.byKey(const Key('pro-caption-crop-cancel'));
        final confirmFinder = find.byKey(const Key('pro-caption-crop-confirm'));
        expect(tester.getSize(cancelFinder).height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(tester.getSize(cancelFinder).width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(tester.getSize(confirmFinder).height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(tester.getSize(confirmFinder).width, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        await tester.enterText(
          find.byKey(const Key('pro-caption-crop-remove-start-ms')),
          startMs,
        );
        await tester.enterText(
          find.byKey(const Key('pro-caption-crop-remove-duration-ms')),
          durMs,
        );
        await tester.pumpAndSettle();

        assertPreview();

        expect(tester.widget<FilledButton>(confirmFinder).onPressed, isNotNull);
        await tester.tap(confirmFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pro-caption-source-crop-dialog')), findsNothing);
      }

      final baselineCanon = c.nleDocument.canonicalJson;
      final baselineHostDoc = _hostClipInDoc(c.nleDocument);

      void expectHostUntouched() {
        final hostSession = session.clips.firstWhere((cl) => cl.id == 'clip-1');
        expect(hostSession.gainDb, -3.5);
        expect(hostSession.muted, isTrue);
        final hostDoc = _hostClipInDoc(c.nleDocument);
        expect(hostDoc['sourceRange'], baselineHostDoc['sourceRange']);
        expect(hostDoc['timelineRange'], baselineHostDoc['timelineRange']);
      }

      // 1) trimmedStart: remove [2000ms, 3000ms) -> remaining [3s, 6s)
      final depthBefore1 = session.undoDepth;
      await runDialogCrop(
        startMs: '2000',
        durMs: '1000',
        assertPreview: () {
          expect(find.byKey(const Key('pro-caption-crop-preview-after')), findsOneWidget);
          expect(find.byKey(const Key('pro-caption-crop-preview-split-warning')), findsNothing);
        },
      );
      expect(session.undoDepth, depthBefore1 + 1, reason: 'editMessage=${session.editMessage}');
      expectHostUntouched();
      final capTrimStart = _captionById(c.nleDocument, 'cap-src-1')!;
      expect(doc.Q.fromJson(capTrimStart['anchor']['range']['start']), doc.Q.of(3));
      expect(doc.Q.fromJson(capTrimStart['anchor']['range']['duration']), doc.Q.of(3));
      final afterTrimStartCanon = c.nleDocument.canonicalJson;

      // Single-step undo & redo
      session.undo();
      await tester.pumpAndSettle();
      expect(c.nleDocument.canonicalJson, baselineCanon);
      expectHostUntouched();
      session.redo();
      await tester.pumpAndSettle();
      expect(c.nleDocument.canonicalJson, afterTrimStartCanon);
      expectHostUntouched();
      // Undo back to baseline for next shape test
      session.undo();
      await tester.pumpAndSettle();
      expect(c.nleDocument.canonicalJson, baselineCanon);

      // 2) trimmedEnd: remove [5000ms, 6000ms) -> remaining [2s, 5s)
      final depthBefore2 = session.undoDepth;
      await runDialogCrop(
        startMs: '5000',
        durMs: '1000',
        assertPreview: () {
          expect(find.byKey(const Key('pro-caption-crop-preview-after')), findsOneWidget);
          expect(find.byKey(const Key('pro-caption-crop-preview-split-warning')), findsNothing);
        },
      );
      expect(session.undoDepth, depthBefore2 + 1);
      expectHostUntouched();
      final capTrimEnd = _captionById(c.nleDocument, 'cap-src-1')!;
      expect(doc.Q.fromJson(capTrimEnd['anchor']['range']['start']), doc.Q.of(2));
      expect(doc.Q.fromJson(capTrimEnd['anchor']['range']['duration']), doc.Q.of(3));
      session.undo();
      await tester.pumpAndSettle();
      expect(c.nleDocument.canonicalJson, baselineCanon);

      // 3) split: remove [3000ms, 5000ms) -> left [2s, 3s), right [5s, 6s)
      final depthBefore3 = session.undoDepth;
      await runDialogCrop(
        startMs: '3000',
        durMs: '2000',
        assertPreview: () {
          expect(find.byKey(const Key('pro-caption-crop-preview-split-warning')), findsOneWidget);
          expect(find.byKey(const Key('pro-caption-crop-preview-after')), findsOneWidget);
        },
      );
      expect(session.undoDepth, depthBefore3 + 1);
      expectHostUntouched();
      final afterSplitJson = c.nleDocument.toJson();
      final splitCaps = (afterSplitJson['captions'] as List)
          .cast<Map>()
          .where((m) => (m['anchor'] as Map)['kind'] == 'source')
          .toList();
      expect(splitCaps.length, 2);
      final rightCap = splitCaps.firstWhere((m) => m['id'] != 'cap-src-1');
      final rightId = rightCap['id'] as String;
      // Right piece inherits motion & style, and words are cropped & reindexed.
      final motionMap =
          (afterSplitJson['extensions'][doc.kCaptionMotionExtensionKey]['byCaptionId'] as Map);
      final styleMap =
          (afterSplitJson['extensions'][doc.kCaptionStyleExtensionKey]['byCaptionId'] as Map);
      final wordsMap =
          (afterSplitJson['extensions'][doc.kCaptionWordsExtensionKey]['byCaptionId'] as Map);
      expect(motionMap.containsKey(rightId), isTrue);
      expect(styleMap.containsKey(rightId), isTrue);
      expect((wordsMap['cap-src-1'] as List).length, 1);
      expect((wordsMap[rightId] as List).length, 1);
      expect(((wordsMap[rightId] as List).first as Map)['index'], 0);
      final afterSplitCanon = c.nleDocument.canonicalJson;

      session.undo();
      await tester.pumpAndSettle();
      expect(c.nleDocument.canonicalJson, baselineCanon);
      expectHostUntouched();
      session.redo();
      await tester.pumpAndSettle();
      expect(c.nleDocument.canonicalJson, afterSplitCanon);
      session.undo();
      await tester.pumpAndSettle();

      // 4) croppedEmpty: remove [2000ms, 6000ms) -> deleted & extensions cleaned
      final depthBefore4 = session.undoDepth;
      await runDialogCrop(
        startMs: '2000',
        durMs: '4000',
        assertPreview: () {
          expect(
            find.text('裁切后：整条字幕裁空删除（撤销可恢复）'),
            findsOneWidget,
          );
        },
      );
      expect(session.undoDepth, depthBefore4 + 1);
      expectHostUntouched();
      expect(_captionById(c.nleDocument, 'cap-src-1'), isNull);
      final afterEmptyJson = c.nleDocument.toJson();
      final extEmpty = afterEmptyJson['extensions'] as Map;
      for (final key in [
        doc.kCaptionMotionExtensionKey,
        doc.kCaptionStyleExtensionKey,
        doc.kCaptionWordsExtensionKey,
      ]) {
        final table = extEmpty[key] as Map?;
        final byId = table?['byCaptionId'] as Map?;
        expect(byId?.containsKey('cap-src-1') ?? false, isFalse, reason: key);
      }
      final afterEmptyCanon = c.nleDocument.canonicalJson;

      session.undo();
      await tester.pumpAndSettle();
      expect(c.nleDocument.canonicalJson, baselineCanon);
      expect(_captionById(c.nleDocument, 'cap-src-1'), isNotNull);
      session.redo();
      await tester.pumpAndSettle();
      expect(c.nleDocument.canonicalJson, afterEmptyCanon);
      expect(_captionById(c.nleDocument, 'cap-src-1'), isNull);
      expectHostUntouched();
    },
  );

  testWidgets('T2 cancel dialog & confirmed:false make zero document/undo changes', (
    tester,
  ) async {
    final session = _createSession(_buildFixtureProject());
    addTearDown(session.dispose);
    final c = session.professional;

    await tester.pumpWidget(_wrapInspector(session));
    await tester.pumpAndSettle();

    final beforeCanon = c.nleDocument.canonicalJson;
    final beforeDepth = session.undoDepth;

    await _tapVisible(
      tester,
      find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
    );
    await _tapVisible(
      tester,
      find.byKey(const Key('pro-caption-source-crop-open')),
    );
    await tester.enterText(
      find.byKey(const Key('pro-caption-crop-remove-start-ms')),
      '2500',
    );
    await tester.enterText(
      find.byKey(const Key('pro-caption-crop-remove-duration-ms')),
      '1000',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pro-caption-crop-cancel')));
    await tester.pumpAndSettle();

    expect(c.nleDocument.canonicalJson, beforeCanon);
    expect(session.undoDepth, beforeDepth);

    // Direct adapter call with confirmed: false
    final res = c.explicitSourceCaptionCrop(
      captionId: 'cap-src-1',
      removeStart: doc.Q.of(2000, 1000),
      removeDuration: doc.Q.of(1000, 1000),
      confirmed: false,
    );
    expect(res.ok, isFalse);
    expect(res.refusal, doc.ExplicitSourceCaptionCropRefusal.notConfirmed);
    expect(res.errorCode, isNull);
    expect(c.nleDocument.canonicalJson, beforeCanon);
    expect(session.undoDepth, beforeDepth);
  });

  testWidgets('T3 non-source captions disable button and refuse notSourceAnchored', (
    tester,
  ) async {
    final session = _createSession(_buildFixtureProject());
    addTearDown(session.dispose);
    final c = session.professional;

    await tester.pumpWidget(_wrapInspector(session));
    await tester.pumpAndSettle();

    final openFinder = find.byKey(const Key('pro-caption-source-crop-open'));
    final beforeCanon = c.nleDocument.canonicalJson;
    final beforeDepth = session.undoDepth;

    for (final id in ['cap-local-1', 'cap-abs-1']) {
      await _tapVisible(
        tester,
        find.byKey(Key('pro-caption-source-crop-item-$id')),
      );
      expect(tester.widget<FilledButton>(openFinder).onPressed, isNull);
      expect(find.byKey(const Key('pro-caption-source-crop-hint')), findsOneWidget);

      final res = c.explicitSourceCaptionCrop(
        captionId: id,
        removeStart: doc.Q.of(0, 1000),
        removeDuration: doc.Q.of(500, 1000),
        confirmed: true,
      );
      expect(res.ok, isFalse);
      expect(res.refusal, doc.ExplicitSourceCaptionCropRefusal.notSourceAnchored);
      expect(res.errorCode, isNull);
      expect(c.nleDocument.canonicalJson, beforeCanon);
      expect(session.undoDepth, beforeDepth);
    }
  });

  testWidgets(
    'T4b non-positive duration in dialog (0 and -1) does not throw INVALID_RANGE, shows INVALID_TIME_RANGE and disables confirm',
    (tester) async {
      final session = _createSession(_buildFixtureProject());
      addTearDown(session.dispose);
      final c = session.professional;

      await tester.pumpWidget(_wrapInspector(session));
      await tester.pumpAndSettle();

      final beforeCanon = c.nleDocument.canonicalJson;
      final beforeDepth = session.undoDepth;

      await _tapVisible(
        tester,
        find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('pro-caption-source-crop-open')),
      );

      final durField = find.byKey(const Key('pro-caption-crop-remove-duration-ms'));
      final confirmFinder = find.byKey(const Key('pro-caption-crop-confirm'));
      final refusalFinder = find.byKey(const Key('pro-caption-crop-preview-refusal'));

      for (final badDur in ['0', '-1']) {
        await tester.enterText(durField, badDur);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(refusalFinder, findsOneWidget);
        final refusalText = tester.widget<Text>(refusalFinder).data ?? '';
        expect(refusalText, contains('INVALID_TIME_RANGE'));
        expect(refusalText, isNot(contains('INVALID_RANGE')));
        expect(tester.widget<FilledButton>(confirmFinder).onPressed, isNull);
      }

      await tester.tap(find.byKey(const Key('pro-caption-crop-cancel')));
      await tester.pumpAndSettle();

      expect(c.nleDocument.canonicalJson, beforeCanon);
      expect(session.undoDepth, beforeDepth);

      // Direct adapter execution still reports INVALID_TIME_RANGE from document layer.
      for (final badMs in [0, -1]) {
        final res = c.explicitSourceCaptionCrop(
          captionId: 'cap-src-1',
          removeStart: doc.Q.of(2000, 1000),
          removeDuration: doc.Q.of(badMs, 1000),
          confirmed: true,
        );
        expect(res.ok, isFalse);
        expect(res.errorCode, 'INVALID_TIME_RANGE');
        expect(res.refusal, isNull);
        expect(c.nleDocument.canonicalJson, beforeCanon);
        expect(session.undoDepth, beforeDepth);
      }
    },
  );

  testWidgets('T4 noSourceIntersection honest refusal in dialog and adapter', (
    tester,
  ) async {
    final session = _createSession(_buildFixtureProject());
    addTearDown(session.dispose);
    final c = session.professional;

    await tester.pumpWidget(_wrapInspector(session));
    await tester.pumpAndSettle();

    final beforeCanon = c.nleDocument.canonicalJson;
    final beforeDepth = session.undoDepth;

    await _tapVisible(
      tester,
      find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
    );
    await _tapVisible(
      tester,
      find.byKey(const Key('pro-caption-source-crop-open')),
    );
    await tester.enterText(
      find.byKey(const Key('pro-caption-crop-remove-start-ms')),
      '12000',
    );
    await tester.enterText(
      find.byKey(const Key('pro-caption-crop-remove-duration-ms')),
      '1000',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pro-caption-crop-preview-refusal')), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('pro-caption-crop-confirm'))).onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('pro-caption-crop-cancel')));
    await tester.pumpAndSettle();

    final res = c.explicitSourceCaptionCrop(
      captionId: 'cap-src-1',
      removeStart: doc.Q.of(12000, 1000),
      removeDuration: doc.Q.of(1000, 1000),
      confirmed: true,
    );
    expect(res.ok, isFalse);
    expect(res.refusal, doc.ExplicitSourceCaptionCropRefusal.noSourceIntersection);
    expect(res.errorCode, isNull);
    expect(c.nleDocument.canonicalJson, beforeCanon);
    expect(session.undoDepth, beforeDepth);
  });

  testWidgets('T5 all 6 coded refusals covered in adapter and preview/dialog', (
    tester,
  ) async {
    // 1) REF_NOT_FOUND
    {
      final session = _createSession(_buildFixtureProject());
      addTearDown(session.dispose);
      final c = session.professional;
      final beforeCanon = c.nleDocument.canonicalJson;
      final beforeDepth = session.undoDepth;
      final prev = c.previewExplicitSourceCaptionCrop(
        captionId: 'no-such-cap',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(500, 1000),
      );
      expect(prev.canApply, isFalse);
      expect(prev.refusalCode, 'REF_NOT_FOUND');

      final res = c.explicitSourceCaptionCrop(
        captionId: 'no-such-cap',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(500, 1000),
        confirmed: true,
      );
      expect(res.ok, isFalse);
      expect(res.errorCode, 'REF_NOT_FOUND');
      expect(c.nleDocument.canonicalJson, beforeCanon);
      expect(session.undoDepth, beforeDepth);
    }

    // 2) INVALID_TIME_RANGE
    {
      final session = _createSession(_buildFixtureProject());
      addTearDown(session.dispose);
      final c = session.professional;
      final beforeCanon = c.nleDocument.canonicalJson;
      final beforeDepth = session.undoDepth;
      final res = c.explicitSourceCaptionCrop(
        captionId: 'cap-src-1',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(0, 1000),
        confirmed: true,
      );
      expect(res.ok, isFalse);
      expect(res.errorCode, 'INVALID_TIME_RANGE');
      expect(c.nleDocument.canonicalJson, beforeCanon);
      expect(session.undoDepth, beforeDepth);
    }

    // 3) FIELD_LOCKED (with dialog confirm disabled check)
    {
      final session = _createSession(
        _buildFixtureProject(captionTrackLocked: true),
      );
      addTearDown(session.dispose);
      final c = session.professional;
      final beforeCanon = c.nleDocument.canonicalJson;
      final beforeDepth = session.undoDepth;

      final prev = c.previewExplicitSourceCaptionCrop(
        captionId: 'cap-src-1',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(1000, 1000),
      );
      expect(prev.canApply, isFalse);
      expect(prev.refusalCode, 'FIELD_LOCKED');

      await tester.pumpWidget(_wrapInspector(session));
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('pro-caption-source-crop-open')),
      );
      expect(
        tester.widget<FilledButton>(find.byKey(const Key('pro-caption-crop-confirm'))).onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const Key('pro-caption-crop-cancel')));
      await tester.pumpAndSettle();

      final res = c.explicitSourceCaptionCrop(
        captionId: 'cap-src-1',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(1000, 1000),
        confirmed: true,
      );
      expect(res.ok, isFalse);
      expect(res.errorCode, 'FIELD_LOCKED');
      expect(c.nleDocument.canonicalJson, beforeCanon);
      expect(session.undoDepth, beforeDepth);
    }

    // 4) TIME_MAP_MISMATCH (with dialog confirm disabled check)
    {
      final session = _createSession(
        _buildFixtureProject(nonLinearTimeMap: true),
      );
      addTearDown(session.dispose);
      final c = session.professional;
      final beforeCanon = c.nleDocument.canonicalJson;
      final beforeDepth = session.undoDepth;

      final prev = c.previewExplicitSourceCaptionCrop(
        captionId: 'cap-src-1',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(1000, 1000),
      );
      expect(prev.canApply, isFalse);
      expect(prev.refusalCode, 'TIME_MAP_MISMATCH');

      await tester.pumpWidget(_wrapInspector(session));
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('pro-caption-source-crop-open')),
      );
      expect(
        tester.widget<FilledButton>(find.byKey(const Key('pro-caption-crop-confirm'))).onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const Key('pro-caption-crop-cancel')));
      await tester.pumpAndSettle();

      final res = c.explicitSourceCaptionCrop(
        captionId: 'cap-src-1',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(1000, 1000),
        confirmed: true,
      );
      expect(res.ok, isFalse);
      expect(res.errorCode, 'TIME_MAP_MISMATCH');
      expect(c.nleDocument.canonicalJson, beforeCanon);
      expect(session.undoDepth, beforeDepth);
    }

    // 5) SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE (with dialog confirm disabled check)
    {
      final baseDoc = doc.ProjectDocument.fromJson(
        _buildFixtureProject(includeExtensions: false),
      );
      final withCurve = doc.applyEdit(
        baseDoc,
        doc.SetSpeedCurve('clip-1', [
          doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1, 2)),
          doc.SpeedCurvePoint(doc.Q.of(20), doc.Q.of(1)),
        ]),
        nextVersion: (_) => '2',
        newId: () => 'fx-speed-1',
      );
      final session = _createSession(withCurve.toJson());
      addTearDown(session.dispose);
      final c = session.professional;
      final beforeCanon = c.nleDocument.canonicalJson;
      final beforeDepth = session.undoDepth;

      final prev = c.previewExplicitSourceCaptionCrop(
        captionId: 'cap-src-1',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(1000, 1000),
      );
      expect(prev.canApply, isFalse);
      expect(prev.refusalCode, doc.speedCurveEditRequiresConstantRate);

      await tester.pumpWidget(_wrapInspector(session));
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('pro-caption-source-crop-open')),
      );
      expect(
        tester.widget<FilledButton>(find.byKey(const Key('pro-caption-crop-confirm'))).onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const Key('pro-caption-crop-cancel')));
      await tester.pumpAndSettle();

      final res = c.explicitSourceCaptionCrop(
        captionId: 'cap-src-1',
        removeStart: doc.Q.of(2000, 1000),
        removeDuration: doc.Q.of(1000, 1000),
        confirmed: true,
      );
      expect(res.ok, isFalse);
      expect(res.errorCode, doc.speedCurveEditRequiresConstantRate);
      expect(c.nleDocument.canonicalJson, beforeCanon);
      expect(session.undoDepth, beforeDepth);
    }

    // 6) DUPLICATE_ID (middle split colliding with existing caption id)
    {
      final session = _createSession(_buildFixtureProject());
      addTearDown(session.dispose);
      final c = session.professional;
      final beforeCanon = c.nleDocument.canonicalJson;
      final beforeDepth = session.undoDepth;

      final res = c.explicitSourceCaptionCrop(
        captionId: 'cap-src-1',
        removeStart: doc.Q.of(3000, 1000),
        removeDuration: doc.Q.of(2000, 1000),
        confirmed: true,
        newId: () => 'cap-abs-1',
      );
      expect(res.ok, isFalse);
      expect(res.errorCode, 'DUPLICATE_ID');
      expect(c.nleDocument.canonicalJson, beforeCanon);
      expect(session.undoDepth, beforeDepth);
    }
  });

  test('T6 non-explicit edits keep refusing ANCHOR_OUT_OF_RANGE; SetClipCrop leaves source caption untouched', () {
    final session = _createSession(_buildFixtureProject(includeExtensions: false));
    addTearDown(session.dispose);
    final c = session.professional;
    final beforeCanon = c.nleDocument.canonicalJson;
    final beforeCap = _captionById(c.nleDocument, 'cap-src-1');

    // Non-explicit RippleDeleteClips crossing source caption window [2s, 6s)
    final splitOut = c.applyDocumentEditOperation(
      doc.RippleDeleteClips(
        const [],
        range: doc.TimeRange(doc.Q.of(3), doc.Q.of(1)),
      ),
    );
    expect(splitOut.ok, isFalse);
    expect(splitOut.code, 'ANCHOR_OUT_OF_RANGE');
    expect(c.nleDocument.canonicalJson, beforeCanon);

    // Picture crop SetClipCrop only updates crop effect, never touches source caption.
    final cropOut = c.applyInspectorClipCrop(
      'clip-1',
      left: 0.1,
      top: 0.05,
      right: 0.9,
      bottom: 0.95,
    );
    expect(cropOut.ok, isTrue, reason: 'cropOut=${cropOut.code}:${cropOut.message}');
    expect(_captionById(c.nleDocument, 'cap-src-1'), beforeCap);
  });

  testWidgets(
    'T7 stale selection cleanup & document mutation while dialog is open (REF_NOT_FOUND / FIELD_LOCKED)',
    (tester) async {
      // Case A: caption deleted while dialog is open -> confirm refuses REF_NOT_FOUND
      {
        final session = _createSession(_buildFixtureProject());
        addTearDown(session.dispose);
        final c = session.professional;

        await tester.pumpWidget(_wrapInspector(session));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('pro-caption-source-crop-open')),
        );

        // Delete cap-src-1 externally while dialog is open.
        final mutated = c.nleDocument.toJson();
        (mutated['captions'] as List).removeWhere((m) => (m as Map)['id'] == 'cap-src-1');
        _loadProjectIntoSession(session, mutated);
        final mutatedCanon = c.nleDocument.canonicalJson;

        await tester.tap(find.byKey(const Key('pro-caption-crop-confirm')));
        await tester.pumpAndSettle();

        expect(c.nleDocument.canonicalJson, mutatedCanon);
        expect(session.editMessage, contains('REF_NOT_FOUND'));
        // Stale selection is cleared so open button is disabled.
        expect(
          tester.widget<FilledButton>(find.byKey(const Key('pro-caption-source-crop-open'))).onPressed,
          isNull,
        );
      }

      // Case B: caption track locked while dialog is open -> confirm refuses FIELD_LOCKED
      {
        final session = _createSession(_buildFixtureProject());
        addTearDown(session.dispose);
        final c = session.professional;

        await tester.pumpWidget(_wrapInspector(session));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('pro-caption-source-crop-open')),
        );

        final lockedJson = _buildFixtureProject(captionTrackLocked: true);
        _loadProjectIntoSession(session, lockedJson);
        final lockedCanon = c.nleDocument.canonicalJson;

        await tester.tap(find.byKey(const Key('pro-caption-crop-confirm')));
        await tester.pumpAndSettle();

        expect(c.nleDocument.canonicalJson, lockedCanon);
        expect(session.editMessage, contains('FIELD_LOCKED'));
      }

      // Case C: draft switch / restore removing selected caption auto-clears stale selection
      {
        final session = _createSession(_buildFixtureProject());
        addTearDown(session.dispose);

        await tester.pumpWidget(_wrapInspector(session));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(const Key('pro-caption-source-crop-item-cap-src-1')),
        );
        final openFinder = find.byKey(const Key('pro-caption-source-crop-open'));
        expect(tester.widget<FilledButton>(openFinder).onPressed, isNotNull);

        final emptyCapJson = _buildFixtureProject(includeClipLocalAndAbsolute: false);
        (emptyCapJson['captions'] as List).clear();
        _loadProjectIntoSession(session, emptyCapJson);
        await tester.pumpAndSettle();

        expect(tester.widget<FilledButton>(openFinder).onPressed, isNull);
      }
    },
  );

  test('T8 Web safety & barrel import guard on all 3 touched product files', () {
    final files = [
      'lib/caption_source_range_crop_panel.dart',
      'lib/professional_nle_adapter.dart',
      'lib/professional_workbench_panels.dart',
    ];
    for (final rel in files) {
      final f = File(rel);
      expect(f.existsSync(), isTrue, reason: 'Expected $rel to exist');
      final text = f.readAsStringSync();
      expect(text, isNot(contains("import 'dart:io'")), reason: rel);
      expect(text, isNot(contains('import "dart:io"')), reason: rel);
      expect(
        text,
        isNot(contains('package:studio_editor_ui/studio_editor_ui.dart')),
        reason: rel,
      );
      expect(
        text,
        isNot(contains('package:studio_sdk/studio_sdk.dart')),
        reason: rel,
      );
    }
  });
}
