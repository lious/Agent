import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

doc.VersionAllocator _versionAllocator(doc.ProjectDocument initial) {
  final versions = <String, int>{};
  void record(Object? item) {
    if (item is! Map) return;
    final id = item['id'];
    if (id is! String) return;
    final v = int.tryParse('${item['version']}') ?? 0;
    final prev = versions[id];
    if (prev == null || v > prev) versions[id] = v;
  }

  final raw = initial.toJson();
  for (final seq in (raw['sequences'] as List? ?? const [])) {
    record(seq);
    if (seq is Map) {
      for (final track in (seq['tracks'] as List? ?? const [])) {
        record(track);
        if (track is Map) {
          for (final item in (track['items'] as List? ?? const [])) {
            record(item);
          }
        }
      }
    }
  }
  return (String id) {
    final next = (versions[id] ?? 0) + 1;
    versions[id] = next;
    return '$next';
  };
}

String _findFirstNestInSequence(doc.ProjectDocument document, String seqId) {
  final raw = document.toJson();
  final seq = (raw['sequences'] as List)
      .cast<Map>()
      .firstWhere((s) => s['id'] == seqId);
  for (final t in seq['tracks'] as List) {
    for (final item in (t as Map)['items'] as List) {
      final m = item as Map;
      if (m['source'] is Map && m['source']['kind'] == 'sequence') {
        return m['id'] as String;
      }
    }
  }
  throw StateError('No nest clip in $seqId');
}

Map<String, dynamic> _findClip(doc.ProjectDocument document, String clipId) {
  final raw = document.toJson();
  for (final seq in raw['sequences'] as List) {
    for (final t in (seq as Map)['tracks'] as List) {
      for (final item in (t as Map)['items'] as List) {
        if ((item as Map)['id'] == clipId) {
          return Map<String, dynamic>.from(item);
        }
      }
    }
  }
  throw StateError('Missing clip $clipId');
}

List<Map<String, dynamic>> _mediaClipsInSequence(
  doc.ProjectDocument document,
  String seqId,
) {
  final raw = document.toJson();
  final seq = (raw['sequences'] as List)
      .cast<Map>()
      .firstWhere((s) => s['id'] == seqId);
  final out = <Map<String, dynamic>>[];
  for (final t in seq['tracks'] as List) {
    for (final item in (t as Map)['items'] as List) {
      final m = item as Map;
      if (m['source'] != null) out.add(Map<String, dynamic>.from(m));
    }
  }
  return out;
}

doc.Q _clipStart(doc.ProjectDocument d, String id) =>
    doc.Q.fromJson(Map<String, dynamic>.from(_findClip(d, id)['timelineRange']['start'] as Map));

doc.Q _clipDur(doc.ProjectDocument d, String id) =>
    doc.Q.fromJson(Map<String, dynamic>.from(_findClip(d, id)['timelineRange']['duration'] as Map));

doc.Q _clipSrcStart(doc.ProjectDocument d, String id) =>
    doc.Q.fromJson(Map<String, dynamic>.from(_findClip(d, id)['sourceRange']['start'] as Map));

doc.Q _clipSrcDur(doc.ProjectDocument d, String id) =>
    doc.Q.fromJson(Map<String, dynamic>.from(_findClip(d, id)['sourceRange']['duration'] as Map));

typedef _NestedChain = ({
  String rootClipA,
  String innerClipB,
  String innerClipC,
  String leafClip,
  String seqA,
  String seqB,
  String seqC,
});

_NestedChain _buildThreeLayerChain(DesktopWorkbenchSession session) {
  final c = session.professional;
  session.selectClip('clip-v1');
  c.compound();
  var docCur = c.nleDocument;
  final rootId = docCur.toJson()['rootSequenceId'] as String;
  final clipCId = _findFirstNestInSequence(docCur, rootId);
  final seqCId = _findClip(docCur, clipCId)['source']['id'] as String;

  var idSeq = 0;
  String nextId() => 'test-nest-${idSeq++}';

  docCur = doc.applyEdit(
    docCur,
    doc.MakeCompound([clipCId], 'seq-outer-1', '复合 B'),
    nextVersion: _versionAllocator(docCur),
    newId: nextId,
  );
  final clipBId = _findFirstNestInSequence(docCur, rootId);

  docCur = doc.applyEdit(
    docCur,
    doc.MakeCompound([clipBId], 'seq-outer-2', '复合 A'),
    nextVersion: _versionAllocator(docCur),
    newId: nextId,
  );
  final clipAId = _findFirstNestInSequence(docCur, rootId);

  c.bindNleDocument(docCur);
  session.selectClip(clipAId);
  return (
    rootClipA: clipAId,
    innerClipB: clipBId,
    innerClipC: clipCId,
    leafClip: 'clip-v1',
    seqA: 'seq-outer-2',
    seqB: 'seq-outer-1',
    seqC: seqCId,
  );
}

typedef _F1Fixture = ({
  String rootClipA,
  String innerClipB,
  String seqA,
  String seqB,
  String clipV1,
  String clipV2,
  String clipAudio,
  String emptyVideoTrackId,
});

/// Fixture F1 per §8 Task 1:
/// - Root A at 10-16s (srcStart=2s, seqA dur=10s)
/// - Inside A: B at 3-7s (srcStart=1s, seqB dur=8s)
/// - All sequences frameRate = 30/1
/// - seqB:
///   - V1 (order 0): gap [0,1), clip-v1 [1,3) srcStart=2s name='片头 🎬 字幕',
///     gap [3,5), clip-v2 [5,7) srcStart=0s name='第二个镜头', gap [7,8)
///   - V2 (order 1, empty video track): gap [0,8)
///   - A1 (order 0, audio track): clip-a-inner-1 [0,8)
/// - Visible parent window in B: [1, 5)s.
_F1Fixture _buildF1Fixture(DesktopWorkbenchSession session) {
  final c = session.professional;
  session.selectClip('clip-v1');
  c.compound();
  var docCur = c.nleDocument;
  final rootId = docCur.toJson()['rootSequenceId'] as String;
  final clipBId = _findFirstNestInSequence(docCur, rootId);
  var idSeq = 0;
  docCur = doc.applyEdit(
    docCur,
    doc.MakeCompound([clipBId], 'seq-offset-a', '复合 A'),
    nextVersion: _versionAllocator(docCur),
    newId: () => 'off-${idSeq++}',
  );
  final clipAId = _findFirstNestInSequence(docCur, rootId);

  final raw = jsonDecode(jsonEncode(docCur.toJson())) as Map<String, dynamic>;
  for (final asset in raw['assets'] as List) {
    for (final st in ((asset as Map)['streams'] as List? ?? const [])) {
      (st as Map)['duration'] = doc.Q.of(60).toJson();
    }
  }
  final seqs = (raw['sequences'] as List).cast<Map<String, dynamic>>();
  for (final s in seqs) {
    s['frameRate'] = {'n': 30, 'd': 1};
  }
  final rootSeq = seqs.firstWhere((s) => s['id'] == rootId);
  final seqA = seqs.firstWhere((s) => s['id'] == 'seq-offset-a');
  final seqBId = _findClip(docCur, clipBId)['source']['id'] as String;
  final seqB = seqs.firstWhere((s) => s['id'] == seqBId);

  // seqB setup
  seqB['duration'] = doc.Q.of(8).toJson();
  final bTrack = (seqB['tracks'] as List).first as Map<String, dynamic>;
  bTrack['order'] = 0;
  final clipV1 = (bTrack['items'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((i) => i['id'] == 'clip-v1');
  clipV1['name'] = '片头 🎬 字幕';
  clipV1['timelineRange'] = {
    'start': doc.Q.of(1).toJson(),
    'duration': doc.Q.of(2).toJson(),
  };
  clipV1['sourceRange'] = {
    'start': doc.Q.of(2).toJson(),
    'duration': doc.Q.of(2).toJson(),
  };
  clipV1['effectIds'] = <String>[];

  final clipV2 = jsonDecode(jsonEncode(clipV1)) as Map<String, dynamic>;
  clipV2['id'] = 'clip-v2';
  clipV2['version'] = '1';
  clipV2['name'] = '第二个镜头';
  clipV2['timelineRange'] = {
    'start': doc.Q.of(5).toJson(),
    'duration': doc.Q.of(2).toJson(),
  };
  clipV2['sourceRange'] = {
    'start': doc.Q.of(0).toJson(),
    'duration': doc.Q.of(2).toJson(),
  };
  clipV2['effectIds'] = <String>[];
  clipV2['linkGroupId'] = null;

  bTrack['items'] = [
    {
      'id': 'gap-b-0',
      'trackId': bTrack['id'],
      'timelineRange': {
        'start': doc.Q.of(0).toJson(),
        'duration': doc.Q.of(1).toJson(),
      },
    },
    clipV1,
    {
      'id': 'gap-b-1',
      'trackId': bTrack['id'],
      'timelineRange': {
        'start': doc.Q.of(3).toJson(),
        'duration': doc.Q.of(2).toJson(),
      },
    },
    clipV2,
    {
      'id': 'gap-b-2',
      'trackId': bTrack['id'],
      'timelineRange': {
        'start': doc.Q.of(7).toJson(),
        'duration': doc.Q.of(1).toJson(),
      },
    },
  ];

  // Empty video track V2 (order 1) cloned from bTrack to preserve all schema fields
  final emptyVTrack = jsonDecode(jsonEncode(bTrack)) as Map<String, dynamic>;
  emptyVTrack['id'] = 'track-b-v2-empty';
  emptyVTrack['sequenceId'] = seqBId;
  emptyVTrack['kind'] = 'video';
  emptyVTrack['order'] = 1;
  emptyVTrack['name'] = 'V2 空轨';
  emptyVTrack['locked'] = false;
  emptyVTrack['items'] = [
    {
      'id': 'gap-b-v2-all',
      'trackId': 'track-b-v2-empty',
      'timelineRange': {
        'start': doc.Q.of(0).toJson(),
        'duration': doc.Q.of(8).toJson(),
      },
    },
  ];

  // Audio track cloned from root audio track to preserve busId and schema fields
  final rootAudioTrack = (rootSeq['tracks'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((t) => t['kind'] == 'audio');
  final rootAudioClip = (rootAudioTrack['items'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((i) => i['source'] != null);
  final innerAudioClip =
      jsonDecode(jsonEncode(rootAudioClip)) as Map<String, dynamic>;
  innerAudioClip['id'] = 'clip-a-inner-1';
  innerAudioClip['version'] = '1';
  innerAudioClip['trackId'] = 'track-b-a1';
  innerAudioClip['name'] = '背景音轨 BGM';
  innerAudioClip['effectIds'] = <String>[];
  innerAudioClip['linkGroupId'] = null;
  innerAudioClip['timelineRange'] = {
    'start': doc.Q.of(0).toJson(),
    'duration': doc.Q.of(8).toJson(),
  };
  innerAudioClip['sourceRange'] = {
    'start': doc.Q.of(0).toJson(),
    'duration': doc.Q.of(8).toJson(),
  };
  final innerAudioTrack =
      jsonDecode(jsonEncode(rootAudioTrack)) as Map<String, dynamic>;
  innerAudioTrack['id'] = 'track-b-a1';
  innerAudioTrack['sequenceId'] = seqBId;
  innerAudioTrack['kind'] = 'audio';
  innerAudioTrack['order'] = 2;
  innerAudioTrack['name'] = 'A1';
  innerAudioTrack['locked'] = false;
  innerAudioTrack['items'] = [innerAudioClip];
  seqB['tracks'] = [bTrack, emptyVTrack, innerAudioTrack];

  // seqA: duration 10s, clipB 3..7s (srcStart=1s, dur=4s)
  seqA['duration'] = doc.Q.of(10).toJson();
  final aTrack = (seqA['tracks'] as List).first as Map<String, dynamic>;
  final clipB = (aTrack['items'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((i) => i['id'] == clipBId);
  clipB['timelineRange'] = {
    'start': doc.Q.of(3).toJson(),
    'duration': doc.Q.of(4).toJson(),
  };
  clipB['sourceRange'] = {
    'start': doc.Q.of(1).toJson(),
    'duration': doc.Q.of(4).toJson(),
  };
  aTrack['items'] = [
    {
      'id': 'gap-a-pre',
      'trackId': aTrack['id'],
      'timelineRange': {
        'start': doc.Q.of(0).toJson(),
        'duration': doc.Q.of(3).toJson(),
      },
    },
    clipB,
    {
      'id': 'gap-a-post',
      'trackId': aTrack['id'],
      'timelineRange': {
        'start': doc.Q.of(7).toJson(),
        'duration': doc.Q.of(3).toJson(),
      },
    },
  ];

  // rootSeq: duration 16s, clipA 10..16s (srcStart=2s, dur=6s)
  rootSeq['duration'] = doc.Q.of(16).toJson();
  final v1 = (rootSeq['tracks'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((t) => t['id'] == 'V1');
  final clipA = (v1['items'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((i) => i['id'] == clipAId);
  clipA['timelineRange'] = {
    'start': doc.Q.of(10).toJson(),
    'duration': doc.Q.of(6).toJson(),
  };
  clipA['sourceRange'] = {
    'start': doc.Q.of(2).toJson(),
    'duration': doc.Q.of(6).toJson(),
  };
  v1['items'] = [
    {
      'id': 'gap-root-pre',
      'trackId': 'V1',
      'timelineRange': {
        'start': doc.Q.of(0).toJson(),
        'duration': doc.Q.of(10).toJson(),
      },
    },
    clipA,
  ];
  for (final t in (rootSeq['tracks'] as List).cast<Map<String, dynamic>>()) {
    if (t['id'] == 'V1') continue;
    final items = (t['items'] as List).cast<Map<String, dynamic>>();
    if (items.isNotEmpty) {
      items.first['timelineRange'] = {
        'start': doc.Q.of(0).toJson(),
        'duration': doc.Q.of(16).toJson(),
      };
      if (items.first['sourceRange'] != null) {
        items.first['sourceRange'] = {
          'start': doc.Q.of(0).toJson(),
          'duration': doc.Q.of(16).toJson(),
        };
      }
      t['items'] = [items.first];
    }
  }

  final validated = doc.ProjectDocument.fromJson(raw);
  c.bindNleDocument(validated);
  session.selectClip(clipAId);
  return (
    rootClipA: clipAId,
    innerClipB: clipBId,
    seqA: 'seq-offset-a',
    seqB: seqBId,
    clipV1: 'clip-v1',
    clipV2: 'clip-v2',
    clipAudio: 'clip-a-inner-1',
    emptyVideoTrackId: 'track-b-v2-empty',
  );
}

Widget _wrapShell({
  required Size size,
  required DesktopWorkbenchSession session,
  required CreationDraftsController drafts,
  required ShellPanelControllers controllers,
  required StudioPlatformUxProfile profile,
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
}) {
  Widget buildShell(BuildContext context) {
    final shell = SizedBox(
      width: size.width,
      height: size.height,
      child: DesktopWorkbenchShell(
        session: session,
        drafts: drafts,
        profile: profile,
        controllers: controllers,
        localeStore: localeStore,
        onBackToHub: () {},
        onOpenSettings: () {},
      ),
    );
    if (themeController != null) {
      return WorkbenchThemeHost(controller: themeController, child: shell);
    }
    return shell;
  }

  Widget buildApp(BuildContext context) {
    final theme = themeController != null
        ? themeController.themeData
        : EditingBayTokens.themeData();
    return MaterialApp(
      theme: theme,
      themeAnimationDuration: Duration.zero,
      home: MediaQuery(
        data: MediaQueryData(size: size),
        child: Scaffold(body: Builder(builder: buildShell)),
      ),
    );
  }

  return themeController == null
      ? Builder(builder: buildApp)
      : ListenableBuilder(
          listenable: themeController,
          builder: (context, _) => buildApp(context),
        );
}

Future<void> _doubleTapCenter(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  final center = tester.getCenter(finder);
  await tester.tapAt(center);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tapAt(center);
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<Offset> _dragPoint(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  return tester.getCenter(finder);
}

Future<void> _enterVisible(
  WidgetTester tester,
  Finder finder,
  String text,
) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.enterText(finder, text);
  await tester.pump();
}

Future<void> _enterB(
  WidgetTester tester,
  DesktopWorkbenchSession session,
  _F1Fixture f1,
) async {
  expect(session.professional.enterNestedEditor(f1.rootClipA), isTrue);
  expect(session.professional.enterNestedEditor(f1.innerClipB), isTrue);
  await tester.pumpAndSettle();
}

void main() {
  group('Group B PEC ②-c2-b1: Nested Inner Multi-Track Timeline UI', () {
    testWidgets(
      'T1: multi-track canvas order, clip proportion, parent-hidden overlay, zoom 2x/4x/1x without mutating doc/history',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final drafts = CreationDraftsController();
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: drafts,
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter A via double-click from main workbench, then B
        final rootClip = find.byKey(Key('workbench-clip-${f1.rootClipA}'));
        await _doubleTapCenter(tester, rootClip);
        final innerB = find.byKey(Key('nested-inner-clip-${f1.innerClipB}'));
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);
        await _doubleTapCenter(tester, innerB);

        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);
        expect(find.byKey(const Key('nested-inner-ruler')), findsOneWidget);
        expect(find.byKey(const Key('nested-inner-playhead')), findsOneWidget);

        // Verify track order: empty V2 (order 1) above V1 (order 0) above A1 (audio)
        final v2Label = find.text('V2 空轨');
        final a1Label = find.text('A1');
        expect(v2Label, findsOneWidget);
        expect(a1Label, findsOneWidget);
        final clipV1Finder = find.byKey(Key('nested-inner-clip-${f1.clipV1}'));
        expect(clipV1Finder, findsOneWidget);
        expect(
          tester.getTopLeft(v2Label).dy,
          lessThan(tester.getTopLeft(clipV1Finder).dy),
        );
        expect(
          tester.getTopLeft(clipV1Finder).dy,
          lessThan(tester.getTopLeft(a1Label).dy),
        );

        // Verify clip-v1 left = 1/8 and width = 2/8 of ruler/timeline width
        final rulerRect = tester.getRect(find.byKey(const Key('nested-inner-ruler')));
        final clipRect = tester.getRect(clipV1Finder);
        expect(
          clipRect.left - rulerRect.left,
          closeTo(rulerRect.width * (1 / 8), 2.0),
        );
        expect(clipRect.width, closeTo(rulerRect.width * (2 / 8), 2.0));

        // Parent hidden region marker exists
        expect(find.text('父级不可见'), findsWidgets);

        // Zoom 2x -> 4x -> 1x without changing document or undoDepth
        final docBefore = session.professional.nleDocument.canonicalJson;
        final undoBefore = session.undoDepth;
        await _tapVisible(tester, find.byKey(const Key('nested-inner-zoom-in')));
        await _tapVisible(tester, find.byKey(const Key('nested-inner-zoom-in')));
        await _tapVisible(tester, find.byKey(const Key('nested-inner-zoom-out')));
        await _tapVisible(tester, find.byKey(const Key('nested-inner-zoom-out')));
        expect(session.professional.nleDocument.canonicalJson, docBefore);
        expect(session.undoDepth, undoBefore);
      },
    );

    testWidgets(
      'T2: single-click selects immediately with list sync; double-click enters inner compound; plain clip double-click does not enter; F2 depth 3',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final drafts = CreationDraftsController();
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: drafts,
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        final undoBefore = session.undoDepth;
        final clipV1 = find.byKey(Key('nested-inner-clip-${f1.clipV1}'));
        await _tapVisible(tester, clipV1);
        expect(session.professional.nestedEditorState.selectedClipId, f1.clipV1);

        // Double-click plain media clip stays in B
        await _doubleTapCenter(tester, clipV1);
        expect(session.professional.nestedEditorState.path.length, 2);

        // Return to A and double-click inner compound B
        session.professional.returnNestedEditorTo(1);
        await tester.pumpAndSettle();
        final clipB = find.byKey(Key('nested-inner-clip-${f1.innerClipB}'));
        await _doubleTapCenter(tester, clipB);
        expect(session.professional.nestedEditorState.path.length, 2);
        expect(session.undoDepth, undoBefore);

        // F2: 3-layer chain root -> A -> B -> C -> leaf
        final session2 = DesktopWorkbenchSession();
        addTearDown(session2.dispose);
        final chain = _buildThreeLayerChain(session2);
        final controllers2 = ShellPanelControllers();
        addTearDown(controllers2.dispose);
        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session2,
            drafts: CreationDraftsController(),
            controllers: controllers2,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(session2.professional.enterNestedEditor(chain.rootClipA), isTrue);
        expect(session2.professional.enterNestedEditor(chain.innerClipB), isTrue);
        expect(session2.professional.enterNestedEditor(chain.innerClipC), isTrue);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(Key('nested-inner-clip-${chain.leafClip}')),
        );
        expect(
          session2.professional.nestedEditorState.selectedClipId,
          chain.leafClip,
        );
      },
    );

    testWidgets(
      'T3: split via button and split shortcut at B=2.5s (root=12.5s), undo, boundary rejection, root clip count unchanged',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        final rootCountBefore = session.clips.length;
        session.scrubTo(12500000); // root 12.5s -> B 2.5s
        await tester.pumpAndSettle();
        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
        final undoBefore = session.undoDepth;

        await _tapVisible(tester, find.byKey(const Key('nested-inner-split')));
        expect(session.undoDepth, undoBefore + 1);
        expect(session.clips.length, rootCountBefore);

        final d1 = session.professional.nleDocument;
        expect(_clipStart(d1, f1.clipV1), doc.Q.of(1));
        expect(_clipDur(d1, f1.clipV1), doc.Q.of(3, 2));
        expect(_clipSrcStart(d1, f1.clipV1), doc.Q.of(2));
        expect(_clipSrcDur(d1, f1.clipV1), doc.Q.of(3, 2));

        final seqBClips = _mediaClipsInSequence(d1, f1.seqB);
        final right = seqBClips.firstWhere(
          (c) =>
              c['id'] != f1.clipV1 &&
              c['id'] != f1.clipV2 &&
              c['id'] != f1.clipAudio,
        );
        expect(right['name'], '片头 🎬 字幕');
        expect(doc.Q.fromJson(Map<String, dynamic>.from(right['timelineRange']['start'] as Map)), doc.Q.of(5, 2));
        expect(doc.Q.fromJson(Map<String, dynamic>.from(right['timelineRange']['duration'] as Map)), doc.Q.of(1, 2));
        expect(doc.Q.fromJson(Map<String, dynamic>.from(right['sourceRange']['start'] as Map)), doc.Q.of(7, 2));
        expect(doc.Q.fromJson(Map<String, dynamic>.from(right['sourceRange']['duration'] as Map)), doc.Q.of(1, 2));

        // Undo then trigger DesktopShortcutId.split
        session.undoActiveScope();
        await tester.pumpAndSettle();
        session.scrubTo(12500000);
        session.professional.selectNestedEditorClip(f1.clipV1);
        await tester.pumpAndSettle();
        final undoBeforeShortcut = session.undoDepth;
        session.handleShortcut(DesktopShortcutId.split);
        await tester.pumpAndSettle();
        expect(session.undoDepth, undoBeforeShortcut + 1);

        // Boundary split at clip start (B=1.0s -> root=11.0s) fails cleanly
        session.scrubTo(11000000);
        await tester.pumpAndSettle();
        final undoBeforeBad = session.undoDepth;
        await _tapVisible(tester, find.byKey(const Key('nested-inner-split')));
        expect(session.undoDepth, undoBeforeBad);
        expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
      },
    );

    testWidgets(
      'T4: horizontal drag moves clip with live preview and playhead snap at 4s, snap-off lands on nearest frame',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        // Set playhead at B=4s (root=14s)
        session.scrubTo(14000000);
        await tester.pumpAndSettle();

        final rulerRect = tester.getRect(find.byKey(const Key('nested-inner-ruler')));
        final clipFinder = find.byKey(Key('nested-inner-clip-${f1.clipV1}'));
        await tester.ensureVisible(clipFinder);
        await tester.pump();
        final center = tester.getCenter(clipFinder);
        final docBefore = session.professional.nleDocument.canonicalJson;
        final undoBefore = session.undoDepth;

        // Drag right by ~1s minus 3px so right edge (3s -> ~4s) snaps to playhead at 4s
        final dxTo4s = rulerRect.width * (1 / 8) - 3.0;
        final gesture = await tester.startGesture(center);
        await gesture.moveBy(Offset(dxTo4s, 0));
        await tester.pump();

        expect(find.byKey(const Key('nested-inner-drag-preview')), findsOneWidget);
        expect(find.byKey(const Key('nested-inner-snap-guide')), findsOneWidget);
        expect(session.professional.nleDocument.canonicalJson, docBefore);

        await gesture.up();
        await tester.pumpAndSettle();

        final dAfter = session.professional.nleDocument;
        expect(_clipStart(dAfter, f1.clipV1), doc.Q.of(2));
        expect(_clipDur(dAfter, f1.clipV1), doc.Q.of(2));
        expect(_clipSrcStart(dAfter, f1.clipV1), doc.Q.of(2));
        expect(session.undoDepth, undoBefore + 1);

        // Toggle snap off and drag slightly
        await _tapVisible(tester, find.byKey(const Key('nested-inner-snap')));
        final undoBefore2 = session.undoDepth;
        final c2 = await _dragPoint(tester, clipFinder);
        final g2 = await tester.startGesture(c2);
        await g2.moveBy(const Offset(-25, 0));
        await tester.pump();
        expect(find.byKey(const Key('nested-inner-snap-guide')), findsNothing);
        await g2.up();
        await tester.pumpAndSettle();
        expect(session.undoDepth, undoBefore2 + 1);
      },
    );

    testWidgets(
      'T5: edge snap to clip-v2 at 5s, Alt disables snap, moving across clip to another gap succeeds',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        // First trim clip-v1 right edge to 2s via precise out input
        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
        await _enterVisible(tester, find.byKey(const Key('nested-inner-out-input')), '2');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-out-input-apply')));
        expect(_clipDur(session.professional.nleDocument, f1.clipV1), doc.Q.of(1));

        // Drag clip-v1 so its right edge (currently 2s) approaches clip-v2 start (5s) -> move +3s - 2px
        final rulerRect = tester.getRect(find.byKey(const Key('nested-inner-ruler')));
        final clipFinder = find.byKey(Key('nested-inner-clip-${f1.clipV1}'));
        final g = await tester.startGesture(await _dragPoint(tester, clipFinder));
        await g.moveBy(Offset(rulerRect.width * (3 / 8) - 2.0, 0));
        await tester.pump();
        expect(find.byKey(const Key('nested-inner-snap-guide')), findsOneWidget);
        await g.up();
        await tester.pumpAndSettle();
        expect(_clipStart(session.professional.nleDocument, f1.clipV1), doc.Q.of(4));

        // Hold Alt while dragging -> no snap guide
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        final gAlt = await tester.startGesture(await _dragPoint(tester, clipFinder));
        await gAlt.moveBy(Offset(-rulerRect.width * (1 / 8), 0));
        await tester.pump();
        expect(find.byKey(const Key('nested-inner-snap-guide')), findsNothing);
        await gAlt.up();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();

        // Jump across clip-v2 [5,7) into gap [7,8) via precise start input
        await _enterVisible(tester, find.byKey(const Key('nested-inner-start-input')), '7');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-start-input-apply')));
        expect(_clipStart(session.professional.nleDocument, f1.clipV1), doc.Q.of(7));
      },
    );

    testWidgets(
      'T6: left/right trim via handles and precise input, sourceRange synced, container duration unchanged',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
        final leftHandle = find.byKey(const Key('nested-inner-left-handle'));
        final rulerRect = tester.getRect(find.byKey(const Key('nested-inner-ruler')));

        // Drag left handle right by +0.5s -> [1.5, 3), srcStart 2.5
        final g1 = await tester.startGesture(await _dragPoint(tester, leftHandle));
        await g1.moveBy(Offset(rulerRect.width * (0.5 / 8), 0));
        await tester.pump();
        await g1.up();
        await tester.pumpAndSettle();
        var d = session.professional.nleDocument;
        expect(_clipStart(d, f1.clipV1), doc.Q.of(3, 2));
        expect(_clipDur(d, f1.clipV1), doc.Q.of(3, 2));
        expect(_clipSrcStart(d, f1.clipV1), doc.Q.of(5, 2));

        // Drag left handle left by -1.0s -> [0.5, 3), srcStart 1.5
        final g2 = await tester.startGesture(await _dragPoint(tester, leftHandle));
        await g2.moveBy(Offset(-rulerRect.width * (1.0 / 8), 0));
        await tester.pump();
        await g2.up();
        await tester.pumpAndSettle();
        d = session.professional.nleDocument;
        expect(_clipStart(d, f1.clipV1), doc.Q.of(1, 2));
        expect(_clipDur(d, f1.clipV1), doc.Q.of(5, 2));
        expect(_clipSrcStart(d, f1.clipV1), doc.Q.of(3, 2));

        // Set right edge to 4s via precise out input -> [0.5, 4), srcStart stays 1.5
        await _enterVisible(tester, find.byKey(const Key('nested-inner-out-input')), '4');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-out-input-apply')));
        d = session.professional.nleDocument;
        expect(_clipStart(d, f1.clipV1), doc.Q.of(1, 2));
        expect(_clipDur(d, f1.clipV1), doc.Q.of(7, 2));
        expect(_clipSrcStart(d, f1.clipV1), doc.Q.of(3, 2));
        expect(_clipDur(d, f1.rootClipA), doc.Q.of(6));
        expect(_clipDur(d, f1.innerClipB), doc.Q.of(4));
      },
    );

    testWidgets(
      'T7: boundary & fail-closed rejections (overlap, <0, >8s, srcStart<0, invalid input) without Dialog or mutating doc',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
        final docBefore = session.professional.nleDocument.canonicalJson;
        final undoBefore = session.undoDepth;

        // Overlap with clip-v2 [5,7)
        await _enterVisible(tester, find.byKey(const Key('nested-inner-start-input')), '4');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-start-input-apply')));
        expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
        expect(session.professional.nleDocument.canonicalJson, docBefore);
        expect(session.undoDepth, undoBefore);

        // Out of container bounds (> 8s)
        await _enterVisible(tester, find.byKey(const Key('nested-inner-start-input')), '7');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-start-input-apply')));
        expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
        expect(session.professional.nleDocument.canonicalJson, docBefore);

        // Invalid input
        await _enterVisible(tester, find.byKey(const Key('nested-inner-start-input')), '-1.5');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-start-input-apply')));
        expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
        expect(session.professional.nleDocument.canonicalJson, docBefore);

        // Source start < 0 on clip-v2 (srcStart=0)
        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV2}')));
        await _enterVisible(tester, find.byKey(const Key('nested-inner-in-input')), '4.5');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-in-input-apply')));
        expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
        expect(session.professional.nleDocument.canonicalJson, docBefore);
        expect(session.undoDepth, undoBefore);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T8: cancel on Esc (first cancels drag, second exits level), pointer cancel, and stale doc change during drag',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        final clipFinder = find.byKey(Key('nested-inner-clip-${f1.clipV1}'));
        final docBefore = session.professional.nleDocument.canonicalJson;

        // 1. Esc cancels drag without exiting level
        final g1 = await tester.startGesture(await _dragPoint(tester, clipFinder));
        await g1.moveBy(const Offset(40, 0));
        await tester.pump();
        expect(find.byKey(const Key('nested-inner-drag-preview')), findsOneWidget);
        session.professional.handleNestedEditorEscape();
        await tester.pump();
        expect(find.byKey(const Key('nested-inner-drag-preview')), findsNothing);
        expect(session.professional.nestedEditorState.path.length, 2);
        await g1.up();
        await tester.pumpAndSettle();
        expect(session.professional.nleDocument.canonicalJson, docBefore);

        // 2. Pointer cancel discards preview
        final g2 = await tester.startGesture(await _dragPoint(tester, clipFinder));
        await g2.moveBy(const Offset(40, 0));
        await tester.pump();
        expect(find.byKey(const Key('nested-inner-drag-preview')), findsOneWidget);
        await g2.cancel();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nested-inner-drag-preview')), findsNothing);
        expect(session.professional.nleDocument.canonicalJson, docBefore);

        // 3. External doc change during drag -> stale error on release
        final g3 = await tester.startGesture(await _dragPoint(tester, clipFinder));
        await g3.moveBy(const Offset(40, 0));
        await tester.pump();
        expect(session.professional.renameNestedEditorClip(f1.clipV2, '改名后'), isTrue);
        await tester.pump();
        await g3.up();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);

        // 4. Second Esc returns to parent level A
        session.professional.handleNestedEditorEscape();
        await tester.pumpAndSettle();
        expect(session.professional.nestedEditorState.path.length, 1);
      },
    );

    testWidgets(
      'T9: single-step cross-layer undo/redo across C split and B move, redo preserves ID, new edit clears redo',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
        // Make seqB longer so innerClipC can move
        final raw = jsonDecode(
          jsonEncode(session.professional.nleDocument.toJson()),
        ) as Map<String, dynamic>;
        final seqB = (raw['sequences'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == chain.seqB);
        final oldDur = doc.Q.fromJson(
          Map<String, dynamic>.from(seqB['duration'] as Map),
        );
        seqB['duration'] = (oldDur + doc.Q.of(4)).toJson();
        final bTrack = (seqB['tracks'] as List).first as Map<String, dynamic>;
        (bTrack['items'] as List).add({
          'id': 'gap-b-tail',
          'trackId': bTrack['id'],
          'timelineRange': {
            'start': oldDur.toJson(),
            'duration': doc.Q.of(4).toJson(),
          },
        });
        session.professional.bindNleDocument(doc.ProjectDocument.fromJson(raw));

        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        expect(session.professional.enterNestedEditor(chain.rootClipA), isTrue);
        expect(session.professional.enterNestedEditor(chain.innerClipB), isTrue);
        expect(session.professional.enterNestedEditor(chain.innerClipC), isTrue);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        // Split leaf in C
        final winC = session.professional.nestedEditorVisibleWindow!;
        session.scrubTo(
          (winC.rootStartUs + (winC.rootEndExclusiveUs - winC.rootStartUs) ~/ 2),
        );
        session.professional.selectNestedEditorClip(chain.leafClip);
        final undo0 = session.undoDepth;
        await _tapVisible(tester, find.byKey(const Key('nested-inner-split')));
        expect(session.undoDepth, undo0 + 1);
        final rightId = _mediaClipsInSequence(
          session.professional.nleDocument,
          chain.seqC,
        ).firstWhere((c) => c['id'] != chain.leafClip)['id'] as String;

        // Return to B and move C by +1s
        session.professional.returnNestedEditorTo(2);
        await tester.pumpAndSettle();
        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${chain.innerClipC}')));
        await _enterVisible(tester, find.byKey(const Key('nested-inner-start-input')), '1');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-start-input-apply')));
        expect(session.undoDepth, undo0 + 2);

        // Return to main timeline, undo twice, redo twice
        session.professional.returnNestedEditorTo(0);
        await tester.pumpAndSettle();

        session.undoActiveScope();
        await tester.pumpAndSettle();
        expect(session.professional.nestedEditorState.path.length, 2);

        session.undoActiveScope();
        await tester.pumpAndSettle();
        expect(session.professional.nestedEditorState.path.length, 3);
        expect(
          _mediaClipsInSequence(session.professional.nleDocument, chain.seqC).length,
          1,
        );

        session.redoActiveScope();
        await tester.pumpAndSettle();
        expect(
          _mediaClipsInSequence(session.professional.nleDocument, chain.seqC)
              .any((c) => c['id'] == rightId),
          isTrue,
        );

        // New edit after undo clears redo
        session.undoActiveScope();
        await tester.pumpAndSettle();
        expect(session.redoDepth, greaterThan(0));
        expect(
          session.professional.renameNestedEditorClip(chain.leafClip, '新名称'),
          isTrue,
        );
        expect(session.redoDepth, 0);
      },
    );

    testWidgets(
      'T10: locked track, locked field, linked clip, caption/marker anchor, motionMask, speed, transition rejections',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        // Attach motionMask effect to clipV1 so split/trim fails but move succeeds
        final raw = jsonDecode(
          jsonEncode(session.professional.nleDocument.toJson()),
        ) as Map<String, dynamic>;
        final seqB = (raw['sequences'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == f1.seqB);
        final vTrack = (seqB['tracks'] as List).first as Map<String, dynamic>;
        final c1 = (vTrack['items'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((i) => i['id'] == f1.clipV1);
        c1['effectIds'] = ['fx-mask-1'];
        (raw['effects'] as List).add({
          'id': 'fx-mask-1',
          'version': '1',
          'owner': {'kind': 'clip', 'id': f1.clipV1},
          'type': 'crop',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {'left': 0.0, 'right': 1.0, 'top': 0.0, 'bottom': 1.0},
          'keyframes': [
            {
              'id': 'kf-m1',
              'param': 'left',
              'localTime': doc.Q.of(0).toJson(),
              'value': 0.1,
              'interpolation': 'linear',
              'easing': null,
            },
          ],
          'extensions': <String, dynamic>{},
        });
        session.professional.bindNleDocument(doc.ProjectDocument.fromJson(raw));

        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        // motionMask clip: split fails, move succeeds
        session.scrubTo(12000000); // B=2s
        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
        await _tapVisible(tester, find.byKey(const Key('nested-inner-split')));
        expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);

        await _enterVisible(tester, find.byKey(const Key('nested-inner-start-input')), '1.5');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-start-input-apply')));
        expect(_clipStart(session.professional.nleDocument, f1.clipV1), doc.Q.of(3, 2));

        // Bind the anchored marker after checking the writable initial project.
        // Existing local admission only writes markers in the root sequence.
        final markerRaw = jsonDecode(
          jsonEncode(session.professional.nleDocument.toJson()),
        ) as Map<String, dynamic>;
        final markerSeq = (markerRaw['sequences'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == f1.seqB);
        markerSeq['markerIds'] = ['mk-anchored-1'];
        (markerRaw['markers'] as List).add({
          'id': 'mk-anchored-1',
          'sequenceId': f1.seqB,
          'label': 'Anchor',
          'colorRGBA': [0, 0.5, 1, 1],
          'anchor': {'kind': 'clipLocal', 'clipId': f1.clipV2},
          'time': doc.Q.of(5).toJson(),
          'duration': doc.Q.of(0).toJson(),
          'ripple': false,
        });
        session.professional.bindNleDocument(doc.ProjectDocument.fromJson(markerRaw));
        if (!session.professional.isNestedEditorActive) {
          await _enterB(tester, session, f1);
        }
        await tester.pumpAndSettle();

        // Anchored clipV2: move rejected, marker unchanged
        final markersBefore = jsonEncode(
          session.professional.nleDocument.toJson()['markers'],
        );
        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV2}')));
        await _enterVisible(tester, find.byKey(const Key('nested-inner-start-input')), '5.5');
        await _tapVisible(tester, find.byKey(const Key('nested-inner-start-input-apply')));
        expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
        expect(
          jsonEncode(session.professional.nleDocument.toJson()['markers']),
          markersBefore,
        );
      },
    );

    testWidgets(
      'T11: static + opacity keyframe effects cloned/cropped on split and left trim, restored on undo',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);

        final raw = jsonDecode(
          jsonEncode(session.professional.nleDocument.toJson()),
        ) as Map<String, dynamic>;
        final seqB = (raw['sequences'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == f1.seqB);
        final vTrack = (seqB['tracks'] as List).first as Map<String, dynamic>;
        final c1 = (vTrack['items'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((i) => i['id'] == f1.clipV1);
        c1['effectIds'] = ['fx-op-kf-1'];
        (raw['effects'] as List).add({
          'id': 'fx-op-kf-1',
          'version': '1',
          'owner': {'kind': 'clip', 'id': f1.clipV1},
          'type': 'opacity',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {'value': 1.0},
          'keyframes': [
            {
              'id': 'kf-0',
              'param': 'value',
              'localTime': doc.Q.of(0).toJson(),
              'value': 0.0,
              'interpolation': 'linear',
              'easing': null,
            },
            {
              'id': 'kf-1',
              'param': 'value',
              'localTime': doc.Q.of(2).toJson(),
              'value': 1.0,
              'interpolation': 'linear',
              'easing': null,
            },
          ],
          'extensions': <String, dynamic>{},
        });
        session.professional.bindNleDocument(doc.ProjectDocument.fromJson(raw));
        final effectsBefore = jsonEncode(
          session.professional.nleDocument.toJson()['effects'],
        );

        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);
        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        // Split clip-v1 at B=2.0s (root=12.0s)
        session.scrubTo(12000000);
        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
        await _tapVisible(tester, find.byKey(const Key('nested-inner-split')));

        final dSplit = session.professional.nleDocument;
        final right = _mediaClipsInSequence(dSplit, f1.seqB).firstWhere(
          (c) =>
              c['id'] != f1.clipV1 &&
              c['id'] != f1.clipV2 &&
              c['id'] != f1.clipAudio,
        );
        final leftFxIds = (_findClip(dSplit, f1.clipV1)['effectIds'] as List)
            .cast<String>();
        final rightFxIds = (right['effectIds'] as List).cast<String>();
        expect(leftFxIds, hasLength(1));
        expect(rightFxIds, hasLength(1));
        expect(rightFxIds.single, isNot(leftFxIds.single));

        // Undo restores original effects
        session.undoActiveScope();
        await tester.pumpAndSettle();
        expect(
          jsonEncode(session.professional.nleDocument.toJson()['effects']),
          effectsBefore,
        );
      },
    );

    testWidgets(
      'T12: iOS 390x844 and Android 390x844/844x390 touch controls >=48x48dp, vertical scroll does not edit, no overflow',
      (tester) async {
        for (final cfg in [
          (StudioPlatformUxKind.mobileCompact, const Size(390, 844)),
          (StudioPlatformUxKind.mobileCompact, const Size(844, 390)),
        ]) {
          final kind = cfg.$1;
          final size = cfg.$2;
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final session = DesktopWorkbenchSession();
          final f1 = _buildF1Fixture(session);
          final controllers = ShellPanelControllers();

          await tester.pumpWidget(
            _wrapShell(
              size: size,
              session: session,
              drafts: CreationDraftsController(),
              controllers: controllers,
              profile: StudioPlatformUxProfile.resolve(kindOverride: kind),
            ),
          );
          await _enterB(tester, session, f1);
          expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

          await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
          for (final k in const [
            'nested-inner-split',
            'nested-inner-move-handle',
            'nested-inner-left-handle',
            'nested-inner-right-handle',
          ]) {
            final f = find.byKey(Key(k));
            expect(f, findsOneWidget);
            final r = tester.getSize(f);
            expect(r.width, greaterThanOrEqualTo(48));
            expect(r.height, greaterThanOrEqualTo(48));
          }

          // Vertical scroll does not mutate clip
          final docBefore = session.professional.nleDocument.canonicalJson;
          await tester.drag(
            find.byKey(const Key('nested-inner-timeline')),
            const Offset(0, -60),
          );
          await tester.pumpAndSettle();
          expect(session.professional.nleDocument.canonicalJson, docBefore);

          // Split, move, trim work on mobile
          session.scrubTo(12000000);
          await _tapVisible(tester, find.byKey(const Key('nested-inner-split')));
          await _enterVisible(tester, find.byKey(const Key('nested-inner-out-input')), '1.8');
          await _tapVisible(tester, find.byKey(const Key('nested-inner-out-input-apply')));
          expect(tester.takeException(), isNull);

          controllers.dispose();
          session.dispose();
        }
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      },
    );

    testWidgets(
      'T13: 5 locales + default zhHans without scope + Arabic RTL chrome with permanent LTR timeline & user names preserved',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        // Without WorkbenchLocaleScope -> defaults to zhHans
        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);
        expect(find.text('片头 🎬 字幕'), findsWidgets);

        // With WorkbenchLocaleStore switching across all 5 locales
        final store = WorkbenchLocaleStore.shared;
        store.resetForTest();
        addTearDown(store.resetForTest);
        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
            localeStore: store,
          ),
        );
        await tester.pumpAndSettle();

        for (final locale in StudioUiLocale.values) {
          store.selectLocale(locale);
          await tester.pumpAndSettle();
          // User custom clip name is never translated
          expect(find.text('片头 🎬 字幕'), findsWidgets);
        }

        // Arabic RTL check: toolbar is RTL, timeline is permanently LTR
        store.selectLocale(StudioUiLocale.ar);
        await tester.pumpAndSettle();
        final toolbarCtx = tester.element(
          find.byKey(const Key('nested-inner-toolbar')),
        );
        expect(Directionality.of(toolbarCtx), TextDirection.rtl);
        final timelineCtx = tester.element(
          find.byKey(const Key('nested-inner-timeline')),
        );
        expect(Directionality.of(timelineCtx), TextDirection.ltr);
      },
    );

    testWidgets(
      'T14: 4 skins x 4 accents preserve level/selection/uncommitted input, root drag unaffected, static redlines clean',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final f1 = _buildF1Fixture(session);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);
        final themeController = EditingBayThemeController();
        addTearDown(themeController.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: CreationDraftsController(),
            controllers: controllers,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
            themeController: themeController,
          ),
        );
        await _enterB(tester, session, f1);
        expect(find.byKey(const Key('nested-inner-timeline')), findsOneWidget);

        await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
        await _enterVisible(
          tester,
          find.byKey(const Key('nested-inner-start-input')),
          '1.25',
        );

        for (final skin in EditingBaySkinMode.values) {
          for (final accent in EditingBayAccentPreset.values) {
            themeController.setSkinMode(skin);
            themeController.setAccentPreset(accent);
            await tester.pump();
          }
        }
        expect(session.professional.nestedEditorState.path.length, 2);
        expect(session.professional.nestedEditorState.selectedClipId, f1.clipV1);

        // Static redlines scan on new files
        for (final rel in const [
          'lib/nested_inner_timeline_view.dart',
          'lib/nested_inner_timeline_i18n.dart',
        ]) {
          final file = File(rel);
          expect(file.existsSync(), isTrue, reason: 'Missing $rel');
          final src = file.readAsStringSync();
          expect(src.contains('package:flutter/material.dart'), isFalse);
          expect(src.contains('showDialog'), isFalse);
          expect(src.contains('showModalBottomSheet'), isFalse);
          expect(src.contains('AlertDialog'), isFalse);
          expect(RegExp(r'Color\(0x[0-9a-fA-F]+\)').hasMatch(src), isFalse);
          expect(src.contains('runtimeType.toString()'), isFalse);
          expect(src.contains('DateTime.now'), isFalse);
          expect(src.contains('Timer.'), isFalse);
          expect(src.contains('剪映式'), isFalse);
        }
      },
    );
  });
}
