import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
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
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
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

typedef _NestedChain = ({
  String rootClipA,
  String innerClipB,
  String innerClipC,
  String leafClip,
  String seqA,
  String seqB,
  String seqC,
});

/// Builds root -> A (seq-outer-2) -> B (seq-outer-1) -> C (compound-0) -> clip-v1.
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

/// Builds §3.4 offset fixture:
/// Root compound A at 10-16s, sourceRange.start = 2s (child seqA duration 10s).
/// Inside A, compound B at 3-7s, sourceRange.start = 1s (child seqB duration 8s).
/// So root 12s -> A 4s -> B 2s; B 3s -> A 5s -> root 13s.
({String rootClipA, String innerClipB, String leafClip}) _buildOffsetFixture(
  DesktopWorkbenchSession session,
) {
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
  // Expand placeholder asset stream durations so 16s is valid.
  for (final asset in raw['assets'] as List) {
    for (final st in ((asset as Map)['streams'] as List? ?? const [])) {
      (st as Map)['duration'] = doc.Q.of(60).toJson();
    }
  }
  final seqs = (raw['sequences'] as List).cast<Map<String, dynamic>>();
  final rootSeq = seqs.firstWhere((s) => s['id'] == rootId);
  final seqA = seqs.firstWhere((s) => s['id'] == 'seq-offset-a');
  final seqBId = _findClip(docCur, clipBId)['source']['id'] as String;
  final seqB = seqs.firstWhere((s) => s['id'] == seqBId);

  // seqB: duration 8s, leaf clip-v1 covers 0..8s
  seqB['duration'] = doc.Q.of(8).toJson();
  final bTrack = (seqB['tracks'] as List).first as Map<String, dynamic>;
  final leaf = (bTrack['items'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((i) => i['id'] == 'clip-v1');
  leaf['timelineRange'] = {
    'start': doc.Q.of(0).toJson(),
    'duration': doc.Q.of(8).toJson(),
  };
  leaf['sourceRange'] = {
    'start': doc.Q.of(0).toJson(),
    'duration': doc.Q.of(8).toJson(),
  };
  bTrack['items'] = [leaf];

  // seqA: duration 10s, gap 0..3s, clipB 3..7s (sourceStart=1s, dur=4s), gap 7..10s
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

  // rootSeq: duration 16s; V1 has gap 0..10s, clipA 10..16s (sourceStart=2s, dur=6s); A1 extended to 16s.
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
  return (rootClipA: clipAId, innerClipB: clipBId, leafClip: 'clip-v1');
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

Future<void> _enterVisible(WidgetTester tester, Finder finder, String text) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.enterText(finder, text);
  await tester.pump();
}

void main() {
  group('Group B PEC ②-c2-a: Nested Compound Editing UI', () {
    testWidgets(
      'T1: desktop single-click selects immediately, double-click enters A -> B -> C (4-level breadcrumb), plain media double-click does not enter, undoDepth unchanged',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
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

        final undoBefore = session.undoDepth;
        final docBefore = session.professional.nleDocument.canonicalJson;

        // Double-click plain media clip-v2 should NOT open nested editor.
        final plainClip = find.byKey(const Key('workbench-clip-clip-v2'));
        expect(plainClip, findsOneWidget);
        await _doubleTapCenter(tester, plainClip);
        expect(find.byKey(const Key('nested-editor-surface')), findsNothing);

        // Single-click root compound clip selects immediately.
        final rootClip = find.byKey(Key('workbench-clip-${chain.rootClipA}'));
        expect(rootClip, findsOneWidget);
        await _tapVisible(tester, rootClip);
        expect(session.selected.map((c) => c.id), [chain.rootClipA]);
        expect(find.byKey(const Key('nested-root-entry-bar')), findsOneWidget);

        // Double-click root compound clip A -> enters depth 1.
        await _doubleTapCenter(tester, rootClip);
        expect(find.byKey(const Key('nested-editor-surface')), findsOneWidget);
        expect(find.byKey(const Key('nested-editor-crumb-0')), findsOneWidget);
        expect(find.byKey(const Key('nested-editor-crumb-1')), findsOneWidget);

        // Double-click inner compound B -> enters depth 2.
        await _doubleTapCenter(
          tester,
          find.byKey(Key('nested-editor-clip-${chain.innerClipB}')),
        );
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsOneWidget);

        // Double-click inner compound C -> enters depth 3 (4 breadcrumb nodes).
        await _doubleTapCenter(
          tester,
          find.byKey(Key('nested-editor-clip-${chain.innerClipC}')),
        );
        expect(find.byKey(const Key('nested-editor-crumb-3')), findsOneWidget);
        expect(
          find.byKey(Key('nested-editor-clip-${chain.leafClip}')),
          findsOneWidget,
        );

        expect(session.undoDepth, undoBefore);
        expect(session.professional.nleDocument.canonicalJson, docBefore);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: root enter button and breadcrumb navigation (jump to B, back to A, return to root keeps A selected)',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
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

        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        expect(find.byKey(const Key('nested-editor-surface')), findsOneWidget);
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${chain.innerClipB}')),
        );
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${chain.innerClipC}')),
        );
        expect(find.byKey(const Key('nested-editor-crumb-3')), findsOneWidget);

        // Click B breadcrumb -> crumb 2 is active, crumb 3 gone.
        await _tapVisible(tester, find.byKey(const Key('nested-editor-crumb-2')));
        expect(find.byKey(const Key('nested-editor-crumb-3')), findsNothing);
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsOneWidget);

        // Click back -> arrives at A (crumb 1).
        await _tapVisible(tester, find.byKey(const Key('nested-editor-back')));
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsNothing);
        expect(find.byKey(const Key('nested-editor-crumb-1')), findsOneWidget);

        // Click root crumb 0 -> returns to main timeline with A selected.
        await _tapVisible(tester, find.byKey(const Key('nested-editor-crumb-0')));
        expect(find.byKey(const Key('nested-editor-surface')), findsNothing);
        expect(session.selected.map((c) => c.id), [chain.rootClipA]);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: bidirectional playhead time mapping, frame stepping, invalid/out-of-range rejection, out-of-range entry snaps to start',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final fx = _buildOffsetFixture(session);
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

        // Root playhead at 12s -> A local 4s -> B local 2s.
        session.scrubTo(12000000);
        await tester.pumpAndSettle();
        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        expect(session.playheadUs, 12000000);
        expect(find.textContaining('4.000s'), findsWidgets);

        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${fx.innerClipB}')),
        );
        expect(session.playheadUs, 12000000);
        expect(find.textContaining('2.000s'), findsWidgets);

        // Enter 3 in B -> A 5s -> root 13s.
        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-time-input')),
          '3',
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-time-apply')),
        );
        expect(session.playheadUs, 13000000);

        // Next frame (+1/30s) and prev frame (-1/30s).
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-frame-next')),
        );
        expect(session.playheadUs, closeTo(13033333, 2));
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-frame-prev')),
        );
        expect(session.playheadUs, 13000000);

        // Invalid input and out-of-range input must not move playhead.
        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-time-input')),
          '-1',
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-time-apply')),
        );
        expect(session.playheadUs, 13000000);
        expect(find.byKey(const Key('nested-editor-error')), findsOneWidget);

        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-time-input')),
          '99',
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-time-apply')),
        );
        expect(session.playheadUs, 13000000);

        // Return to root keeps playhead 13s.
        await _tapVisible(tester, find.byKey(const Key('nested-editor-crumb-0')));
        expect(session.playheadUs, 13000000);

        // Out-of-range entry (root 0s < 10s) snaps to compound start (10s).
        session.scrubTo(0);
        await tester.pumpAndSettle();
        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        expect(session.playheadUs, 10000000);
        expect(find.byKey(const Key('nested-editor-notice')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: immediate inner rename writes back without leaving layer, rejects whitespace, cancel discards draft, preserves durations',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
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

        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${chain.innerClipB}')),
        );
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-clip-${chain.innerClipC}')),
        );
        expect(find.byKey(const Key('nested-editor-inspector')), findsOneWidget);

        final undoBefore = session.undoDepth;
        final durBefore = _findClip(
          session.professional.nleDocument,
          chain.innerClipC,
        )['timelineRange']['duration'];

        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-name-input')),
          '片头 🎬',
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-name-apply')),
        );
        expect(
          _findClip(session.professional.nleDocument, chain.innerClipC)['name'],
          '片头 🎬',
        );
        expect(session.undoDepth, undoBefore + 1);
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsOneWidget);
        expect(
          _findClip(
            session.professional.nleDocument,
            chain.innerClipC,
          )['timelineRange']['duration'],
          durBefore,
        );

        // Whitespace-only rejected.
        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-name-input')),
          '   ',
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-name-apply')),
        );
        expect(session.undoDepth, undoBefore + 1);
        expect(find.byKey(const Key('nested-editor-error')), findsOneWidget);

        // Cancel discards draft without committing.
        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-name-input')),
          '临时名称',
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-name-cancel')),
        );
        expect(
          _findClip(session.professional.nleDocument, chain.innerClipC)['name'],
          '片头 🎬',
        );
        expect(session.undoDepth, undoBefore + 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T5: enable/disable at leaf, inner container, and root compound clip preserves child states and increments undoDepth',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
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

        final undo0 = session.undoDepth;
        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${chain.innerClipB}')),
        );
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${chain.innerClipC}')),
        );

        // Disable leaf in C.
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-toggle-${chain.leafClip}')),
        );
        expect(
          _findClip(session.professional.nleDocument, chain.leafClip)['enabled'],
          isFalse,
        );
        expect(session.undoDepth, undo0 + 1);
        expect(find.textContaining('已停用'), findsWidgets);

        // Return to B and disable C.
        await _tapVisible(tester, find.byKey(const Key('nested-editor-back')));
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-toggle-${chain.innerClipC}')),
        );
        expect(
          _findClip(session.professional.nleDocument, chain.innerClipC)['enabled'],
          isFalse,
          reason: 'editMessage=${session.editMessage} err=${session.professional.nestedEditorState.errorKey} code=${session.professional.nestedEditorState.errorCode}',
        );
        expect(
          _findClip(session.professional.nleDocument, chain.leafClip)['enabled'],
          isFalse,
        );
        expect(session.undoDepth, undo0 + 2);

        // Return to root and toggle A off then on.
        await _tapVisible(tester, find.byKey(const Key('nested-editor-crumb-0')));
        await _tapVisible(tester, find.byKey(const Key('nested-root-toggle')));
        expect(
          _findClip(session.professional.nleDocument, chain.rootClipA)['enabled'],
          isFalse,
          reason: 'editMessage=${session.editMessage} undo=${session.undoDepth}',
        );
        expect(session.undoDepth, undo0 + 3);

        await _tapVisible(tester, find.byKey(const Key('nested-root-toggle')));
        expect(
          _findClip(session.professional.nleDocument, chain.rootClipA)['enabled'],
          isTrue,
        );
        expect(session.undoDepth, undo0 + 4);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T6: cross-layer undo/redo restores edits in reverse chronological order and auto-navigates to edited layer',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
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

        final origBName =
            _findClip(session.professional.nleDocument, chain.innerClipB)['name'];

        // Step 1: Rename B inside A.
        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-clip-${chain.innerClipB}')),
        );
        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-name-input')),
          '改名B',
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-name-apply')),
        );

        // Step 2: Enter B and disable C.
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${chain.innerClipB}')),
        );
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-toggle-${chain.innerClipC}')),
        );

        // Return to root, re-enter A, click nested undo -> undoes step 2 and navigates to B.
        await _tapVisible(tester, find.byKey(const Key('nested-editor-crumb-0')));
        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        await _tapVisible(tester, find.byKey(const Key('nested-editor-undo')));
        expect(
          _findClip(session.professional.nleDocument, chain.innerClipC)['enabled'],
          isTrue,
        );
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsOneWidget);

        // Global undo -> undoes step 1 and navigates to A.
        session.undo();
        await tester.pumpAndSettle();
        expect(
          _findClip(session.professional.nleDocument, chain.innerClipB)['name'],
          origBName,
        );
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsNothing);
        expect(find.byKey(const Key('nested-editor-crumb-1')), findsOneWidget);

        // Redo restores step 1.
        await _tapVisible(tester, find.byKey(const Key('nested-editor-redo')));
        expect(
          _findClip(session.professional.nleDocument, chain.innerClipB)['name'],
          '改名B',
        );

        // New edit clears redo branch.
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-toggle-${chain.innerClipB}')),
        );
        expect(session.redoDepth, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T7: locked inner track refuses write, historical pinned version and speed-ramped compound refuse editable entry',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
        final drafts = CreationDraftsController();
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);

        // Lock inner track of seqA.
        final lockedRaw = jsonDecode(
          jsonEncode(session.professional.nleDocument.toJson()),
        ) as Map<String, dynamic>;
        final seqA = (lockedRaw['sequences'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == chain.seqA);
        ((seqA['tracks'] as List).first as Map<String, dynamic>)['locked'] = true;
        session.professional.bindNleDocument(
          doc.ProjectDocument.fromJson(lockedRaw),
        );
        session.selectClip(chain.rootClipA);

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

        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        final undoBefore = session.undoDepth;
        final docBefore = session.professional.nleDocument.canonicalJson;
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-toggle-${chain.innerClipB}')),
        );
        expect(session.undoDepth, undoBefore);
        expect(session.professional.nleDocument.canonicalJson, docBefore);
        expect(find.byKey(const Key('nested-editor-error')), findsOneWidget);

        // Return to root, test speed-ramped compound clip refusal (rate = 2).
        await _tapVisible(tester, find.byKey(const Key('nested-editor-crumb-0')));
        final speedRaw = jsonDecode(
          jsonEncode(session.professional.nleDocument.toJson()),
        ) as Map<String, dynamic>;
        final rootSeq = (speedRaw['sequences'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == speedRaw['rootSequenceId']);
        final v1 = (rootSeq['tracks'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((t) => t['id'] == 'V1');
        final clipA = (v1['items'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((i) => i['id'] == chain.rootClipA);
        clipA['timeMap'] = {'kind': 'linear', 'rate': doc.Q.of(2).toJson()};
        clipA['sourceRange'] = {
          'start': doc.Q.of(0).toJson(),
          'duration': doc.Q.of(8).toJson(),
        };
        final seqA2 = (speedRaw['sequences'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == chain.seqA);
        seqA2['duration'] = doc.Q.of(8).toJson();
        final aTrack2 = (seqA2['tracks'] as List).first as Map<String, dynamic>;
        aTrack2['locked'] = false;
        (aTrack2['items'] as List).add({
          'id': 'gap-speed-pad',
          'trackId': aTrack2['id'],
          'timelineRange': {
            'start': doc.Q.of(4).toJson(),
            'duration': doc.Q.of(4).toJson(),
          },
        });
        session.professional.bindNleDocument(
          doc.ProjectDocument.fromJson(speedRaw),
        );
        session.selectClip(chain.rootClipA);
        await tester.pumpAndSettle();

        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        expect(find.byKey(const Key('nested-editor-surface')), findsNothing);
        expect(session.editMessage, contains('变速'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T8: inner shortcuts guard root clips, Escape returns one layer, draft switch clears nested navigation',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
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

        final rootCountBefore = session.clips.length;
        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${chain.innerClipB}')),
        );
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsOneWidget);

        // Delete shortcut inside nested editor must NOT delete root clips.
        final noSelectionDoc = jsonEncode(session.professional.nleDocument.toJson());
        final undoBefore = session.undoDepth;
        final rootClipsBefore = session.clips.map((c) => c.id).toList();
        final rootSelectionBefore =
            session.clips.where((c) => c.selected).map((c) => c.id).toList();
        session.handleShortcut(DesktopShortcutId.deleteSelection);
        await tester.pumpAndSettle();
        expect(session.clips.length, rootCountBefore);
        expect(session.clips.map((c) => c.id).toList(), rootClipsBefore);
        expect(
          session.professional.nestedEditorState.innerTimelineErrorCode,
          'errNoSelection',
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('nested-inner-error')),
            matching: find.text('请先在内层时间线选中一个片段。'),
          ),
          findsOneWidget,
        );
        expect(
          jsonEncode(session.professional.nleDocument.toJson()),
          noSelectionDoc,
        );
        expect(session.undoDepth, undoBefore);

        // Deleting a selected inner clip affects only that clip and is undoable.
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-enter-${chain.innerClipC}')),
        );
        expect(find.byKey(const Key('nested-editor-crumb-3')), findsOneWidget);
        await _tapVisible(
          tester,
          find.byKey(Key('nested-inner-clip-${chain.leafClip}')),
        );
        final beforeInnerDelete =
            jsonEncode(session.professional.nleDocument.toJson());
        final leafBefore =
            _findClip(session.professional.nleDocument, chain.leafClip);
        session.handleShortcut(DesktopShortcutId.deleteSelection);
        await tester.pumpAndSettle();
        expect(
          () => _findClip(session.professional.nleDocument, chain.leafClip),
          throwsStateError,
        );
        expect(
          find.byKey(Key('nested-inner-clip-${chain.leafClip}')),
          findsNothing,
        );
        expect(
          _findClip(session.professional.nleDocument, chain.innerClipC),
          isNotEmpty,
        );
        expect(session.clips.length, rootCountBefore);
        expect(session.clips.map((c) => c.id).toList(), rootClipsBefore);
        expect(
          session.clips.where((c) => c.selected).map((c) => c.id).toList(),
          rootSelectionBefore,
        );
        expect(session.undoDepth, undoBefore + 1);

        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-undo')),
        );
        expect(
          _findClip(session.professional.nleDocument, chain.leafClip),
          leafBefore,
        );
        expect(
          jsonEncode(session.professional.nleDocument.toJson()),
          beforeInnerDelete,
        );
        expect(
          find.byKey(Key('nested-inner-clip-${chain.leafClip}')),
          findsOneWidget,
        );
        expect(session.undoDepth, undoBefore);
        expect(session.clips.length, rootCountBefore);

        session.handleShortcut(DesktopShortcutId.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nested-editor-crumb-3')), findsNothing);
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsOneWidget);

        // Escape returns one layer (from B to A).
        session.handleShortcut(DesktopShortcutId.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nested-editor-crumb-2')), findsNothing);
        expect(find.byKey(const Key('nested-editor-crumb-1')), findsOneWidget);

        // bindDraft clears nested editor state back to root.
        session.bindDraft(draftId: 'draft-other-t8');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nested-editor-surface')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    for (final target in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets(
        'T9 (${target.name}): mobile 390x844 touch entry, inner edit, undo, return, >=48x48 buttons, zero overflow',
        (tester) async {
          debugDefaultTargetPlatformOverride = target;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          const size = Size(390, 844);
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final chain = _buildThreeLayerChain(session);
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
                kindOverride: StudioPlatformUxKind.mobileCompact,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final enterBtn = find.byKey(const Key('nested-root-enter'));
          expect(enterBtn, findsOneWidget);
          final enterSz = tester.getSize(enterBtn);
          expect(enterSz.width, greaterThanOrEqualTo(48));
          expect(enterSz.height, greaterThanOrEqualTo(48));

          await _tapVisible(tester, enterBtn);
          expect(find.byKey(const Key('nested-editor-surface')), findsOneWidget);

          final backBtn = find.byKey(const Key('nested-editor-back'));
          final backSz = tester.getSize(backBtn);
          expect(backSz.width, greaterThanOrEqualTo(48));
          expect(backSz.height, greaterThanOrEqualTo(48));

          await _tapVisible(
            tester,
            find.byKey(Key('nested-editor-enter-${chain.innerClipB}')),
          );
          await _tapVisible(
            tester,
            find.byKey(Key('nested-editor-toggle-${chain.innerClipC}')),
          );
          expect(
            _findClip(session.professional.nleDocument, chain.innerClipC)['enabled'],
            isFalse,
          );
          await _tapVisible(tester, find.byKey(const Key('nested-editor-undo')));
          expect(
            _findClip(session.professional.nleDocument, chain.innerClipC)['enabled'],
            isTrue,
          );
          await _tapVisible(tester, find.byKey(const Key('nested-editor-crumb-0')));
          expect(find.byKey(const Key('nested-editor-surface')), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'T10: 5 locales + Arabic RTL chrome with LTR time axis & technical ID guard, locale switch preserves depth, no scope defaults to zh-CN',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
        final drafts = CreationDraftsController();
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);
        final localeStore = WorkbenchLocaleStore.shared;
        localeStore.resetForTest();
        addTearDown(localeStore.resetForTest);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: drafts,
            controllers: controllers,
            localeStore: localeStore,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        expect(find.byKey(const Key('nested-editor-surface')), findsOneWidget);
        expect(
          find.byKey(const Key('nested-editor-technical-ltr')),
          findsOneWidget,
        );

        final expectedRootLabel = <StudioUiLocale, String>{
          StudioUiLocale.zhHans: '主时间线',
          StudioUiLocale.en: 'Main Timeline',
          StudioUiLocale.ja: 'メインタイムライン',
          StudioUiLocale.es: 'Línea de tiempo principal',
          StudioUiLocale.ar: 'الخط الزمني الرئيسي',
        };

        for (final entry in expectedRootLabel.entries) {
          localeStore.selectLocale(entry.key);
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(const Key('nested-editor-crumb-0')),
              matching: find.text(entry.value),
            ),
            findsOneWidget,
            reason: 'missing localized root crumb for ${entry.key}',
          );
          expect(find.byKey(const Key('nested-editor-crumb-1')), findsOneWidget);
        }

        // In Arabic, chrome Directionality inside nested-editor-surface is RTL,
        // while slider and technical-ltr guard remain LTR.
        final crumbDir = Directionality.of(
          tester.element(find.byKey(const Key('nested-editor-crumb-0'))),
        );
        expect(crumbDir, TextDirection.rtl);
        final sliderDir = Directionality.of(
          tester.element(find.byKey(const Key('nested-editor-time-slider'))),
        );
        expect(sliderDir, TextDirection.ltr);
        final techDir = Directionality.of(
          tester.element(find.byKey(const Key('nested-editor-technical-ltr'))),
        );
        expect(techDir, TextDirection.ltr);

        // Perform a rename under Arabic locale.
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-clip-${chain.innerClipB}')),
        );
        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-name-input')),
          'مقطع عربي',
        );
        await _tapVisible(
          tester,
          find.byKey(const Key('nested-editor-name-apply')),
        );
        expect(
          _findClip(session.professional.nleDocument, chain.innerClipB)['name'],
          'مقطع عربي',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T11: dynamic skin switching across all 4 modes & accents updates surface color while preserving depth & draft text + static redlines',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
        final drafts = CreationDraftsController();
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _wrapShell(
            size: size,
            session: session,
            drafts: drafts,
            controllers: controllers,
            themeController: theme,
            profile: StudioPlatformUxProfile.resolve(
              kindOverride: StudioPlatformUxKind.linuxDesktop,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _tapVisible(tester, find.byKey(const Key('nested-root-enter')));
        await _tapVisible(
          tester,
          find.byKey(Key('nested-editor-clip-${chain.innerClipB}')),
        );
        await _enterVisible(tester, 
          find.byKey(const Key('nested-editor-name-input')),
          '未提交草稿',
        );

        for (final skin in EditingBaySkinMode.values) {
          for (final accent in [
            EditingBayAccentPreset.iceBlue,
            EditingBayAccentPreset.emerald,
          ]) {
            theme.setSkinMode(skin);
            theme.setAccentPreset(accent);
            await tester.pumpAndSettle();
            final mat = tester.widget<Material>(
              find.byKey(const Key('nested-editor-surface')),
            );
            final expected = EditingBayPalette.resolve(
              skinMode: skin,
              accentPreset: accent,
            ).surfaceColor;
            expect(mat.color, expected, reason: 'skin=$skin accent=$accent themePalette=${theme.palette.skinMode} actualColor=${mat.color}');
            expect(find.byKey(const Key('nested-editor-crumb-1')), findsOneWidget);
            final field = tester.widget<TextField>(
              find.byKey(const Key('nested-editor-name-input')),
            );
            expect(field.controller?.text, '未提交草稿');
          }
        }

        // Static redline audit on the 3 new files.
        final banned = <RegExp>[
          RegExp(r'package:flutter/material\.dart'),
          RegExp(r'dart:(io|ffi|isolate|html)'),
          RegExp(r'Color\(\s*0x'),
          RegExp(r'\bDateTime\.now\b'),
          RegExp(r'\bTimer\.'),
          RegExp(r'\b(showDialog|AlertDialog|SimpleDialog|showModalBottomSheet)\b'),
          RegExp(r'runtimeType\.toString'),
          RegExp(r'剪映式'),
        ];
        for (final rel in [
          'lib/nested_compound_editor_controller.dart',
          'lib/nested_compound_editor_view.dart',
          'lib/nested_compound_editor_i18n.dart',
        ]) {
          final content = File(rel).readAsStringSync();
          for (final pat in banned) {
            expect(
              pat.hasMatch(content),
              isFalse,
              reason: '$rel matched banned pattern ${pat.pattern}',
            );
          }
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T12: horizontal drag on root compound clip does not enter nested editor, legacy readonly nested view still works',
      (tester) async {
        const size = Size(1440, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final chain = _buildThreeLayerChain(session);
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

        expect(find.byKey(const Key('nested-root-entry-bar')), findsOneWidget);

        // Dragging root compound clip horizontally must not open nested editor.
        final rootClip = find.byKey(Key('workbench-clip-${chain.rootClipA}'));
        await tester.ensureVisible(rootClip);
        await tester.pump();
        await tester.drag(rootClip, const Offset(40, 0));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nested-editor-surface')), findsNothing);

        // Restore pre-drag frame-aligned position before legacy openNested check.
        session.undo();
        await tester.pumpAndSettle();
        // Legacy readonly openNested still mounts closed-nested-surface and returns.
        session.professional.enterClosedNestedReadonly(
          nestClipId: chain.rootClipA,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('closed-nested-surface')), findsOneWidget);
        await _tapVisible(
          tester,
          find.byKey(const Key('closed-nested-breadcrumb-parent')),
        );
        expect(find.byKey(const Key('closed-nested-surface')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
