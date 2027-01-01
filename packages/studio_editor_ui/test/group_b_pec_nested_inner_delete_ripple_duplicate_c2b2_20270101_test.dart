import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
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

bool _hasClip(doc.ProjectDocument document, String clipId) {
  final raw = document.toJson();
  for (final seq in raw['sequences'] as List) {
    for (final t in (seq as Map)['tracks'] as List) {
      for (final item in (t as Map)['items'] as List) {
        if ((item as Map)['id'] == clipId) return true;
      }
    }
  }
  return false;
}

doc.Q _seqDuration(doc.ProjectDocument d, String seqId) {
  final raw = d.toJson();
  final seq = (raw['sequences'] as List)
      .cast<Map>()
      .firstWhere((s) => s['id'] == seqId);
  return doc.Q.fromJson(Map<String, dynamic>.from(seq['duration'] as Map));
}

doc.Q _clipStart(doc.ProjectDocument d, String id) => doc.Q.fromJson(
  Map<String, dynamic>.from(_findClip(d, id)['timelineRange']['start'] as Map),
);

doc.Q _clipDur(doc.ProjectDocument d, String id) => doc.Q.fromJson(
  Map<String, dynamic>.from(
    _findClip(d, id)['timelineRange']['duration'] as Map,
  ),
);

doc.Q _clipSrcStart(doc.ProjectDocument d, String id) => doc.Q.fromJson(
  Map<String, dynamic>.from(_findClip(d, id)['sourceRange']['start'] as Map),
);

doc.Q _clipSrcDur(doc.ProjectDocument d, String id) => doc.Q.fromJson(
  Map<String, dynamic>.from(_findClip(d, id)['sourceRange']['duration'] as Map),
);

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

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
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

Future<({
  DesktopWorkbenchSession session,
  _F1Fixture f1,
  CreationDraftsController drafts,
  ShellPanelControllers controllers,
})> _pumpF1B(
  WidgetTester tester, {
  Size size = const Size(1440, 1000),
  StudioPlatformUxKind platform = StudioPlatformUxKind.linuxDesktop,
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
  bool selectV1 = true,
}) async {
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
      profile: StudioPlatformUxProfile.resolve(kindOverride: platform),
      localeStore: localeStore,
      themeController: themeController,
    ),
  );
  await tester.pumpAndSettle();
  await _enterB(tester, session, f1);
  if (selectV1) {
    await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${f1.clipV1}')));
  }
  return (session: session, f1: f1, drafts: drafts, controllers: controllers);
}

void main() {
  group('Group B PEC ②-c2-b2: Nested Inner Delete / Ripple Delete / Duplicate', () {
    testWidgets('T1: delete leaves gap, preserves other clips and sequence duration, clears selection', (tester) async {
      final env = await _pumpF1B(tester);
      final undoBefore = env.session.undoDepth;

      await _tapVisible(tester, find.byKey(const Key('nested-inner-delete')));

      final d = env.session.professional.nleDocument;
      expect(_hasClip(d, env.f1.clipV1), isFalse);
      expect(_clipStart(d, env.f1.clipV2), doc.Q.of(5));
      expect(_clipDur(d, env.f1.clipV2), doc.Q.of(2));
      expect(_seqDuration(d, env.f1.seqB), doc.Q.of(8));
      expect(env.session.undoDepth, undoBefore + 1);
      expect(env.session.professional.nestedEditorState.selectedClipId, isNull);
    });

    testWidgets('T2: Delete and Backspace shortcuts delete inner clip without changing root selection', (tester) async {
      final env = await _pumpF1B(tester);
      final rootSelBefore = env.session.clips.where((c) => c.selected).map((c) => c.id).toList();
      final undoBefore = env.session.undoDepth;

      // Delete key -> resolveDesktopShortcut -> DesktopShortcutId.deleteSelection
      final delId = const DesktopKeyRouter().resolve(key: LogicalKeyboardKey.delete, platform: DesktopInteractionPlatform.linux);
      expect(delId, DesktopShortcutId.deleteSelection);
      env.session.handleShortcut(delId!);
      await tester.pumpAndSettle();
      expect(_hasClip(env.session.professional.nleDocument, env.f1.clipV1), isFalse);
      expect(env.session.undoDepth, undoBefore + 1);
      expect(env.session.clips.where((c) => c.selected).map((c) => c.id).toList(), rootSelBefore);

      // Undo, re-select, and test Backspace key -> DesktopShortcutId.deleteSelection
      env.session.undoActiveScope();
      await tester.pumpAndSettle();
      expect(_hasClip(env.session.professional.nleDocument, env.f1.clipV1), isTrue);
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.clipV1}')));
      final bsId = const DesktopKeyRouter().resolve(key: LogicalKeyboardKey.backspace, platform: DesktopInteractionPlatform.linux);
      expect(bsId, DesktopShortcutId.deleteSelection);
      env.session.handleShortcut(bsId!);
      await tester.pumpAndSettle();
      expect(_hasClip(env.session.professional.nleDocument, env.f1.clipV1), isFalse);
      expect(env.session.undoDepth, undoBefore + 1);
      expect(env.session.clips.where((c) => c.selected).map((c) => c.id).toList(), rootSelBefore);
    });

    testWidgets('T3: ripple delete button and Shift+Delete close gap on same track only', (tester) async {
      final env = await _pumpF1B(tester);
      await _tapVisible(tester, find.byKey(const Key('nested-inner-ripple-delete')));

      var d = env.session.professional.nleDocument;
      expect(_hasClip(d, env.f1.clipV1), isFalse);
      expect(_clipStart(d, env.f1.clipV2), doc.Q.of(3));
      expect(_clipDur(d, env.f1.clipV2), doc.Q.of(2));
      expect(_clipStart(d, env.f1.clipAudio), doc.Q.of(0));
      expect(_seqDuration(d, env.f1.seqB), doc.Q.of(8));

      // Undo, re-select, test extractSelection (Shift+Delete).
      env.session.undoActiveScope();
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.clipV1}')));
      env.session.handleShortcut(DesktopShortcutId.extractSelection);
      await tester.pumpAndSettle();
      d = env.session.professional.nleDocument;
      expect(_hasClip(d, env.f1.clipV1), isFalse);
      expect(_clipStart(d, env.f1.clipV2), doc.Q.of(3));
      expect(_seqDuration(d, env.f1.seqB), doc.Q.of(8));
    });

    testWidgets('T4: duplicate button and Ctrl/Cmd+D place copy immediately after source and select copy', (tester) async {
      final env = await _pumpF1B(tester);
      await _tapVisible(tester, find.byKey(const Key('nested-inner-duplicate')));

      var d = env.session.professional.nleDocument;
      final dupId = env.session.professional.nestedEditorState.selectedClipId;
      expect(dupId, isNotNull);
      expect(dupId, isNot(env.f1.clipV1));
      expect(_clipStart(d, dupId!), doc.Q.of(3));
      expect(_clipDur(d, dupId), doc.Q.of(2));
      expect(_clipSrcStart(d, dupId), _clipSrcStart(d, env.f1.clipV1));
      expect(_clipSrcDur(d, dupId), _clipSrcDur(d, env.f1.clipV1));
      expect(_findClip(d, dupId)['name'], _findClip(d, env.f1.clipV1)['name']);
      expect(_clipStart(d, env.f1.clipV2), doc.Q.of(5));
      expect(_seqDuration(d, env.f1.seqB), doc.Q.of(8));

      // Undo and test duplicateSelection shortcut (Ctrl/Cmd+D).
      env.session.undoActiveScope();
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.clipV1}')));
      env.session.handleShortcut(DesktopShortcutId.duplicateSelection);
      await tester.pumpAndSettle();
      d = env.session.professional.nleDocument;
      final dupId2 = env.session.professional.nestedEditorState.selectedClipId;
      expect(dupId2, isNotNull);
      expect(_clipStart(d, dupId2!), doc.Q.of(3));
    });

    testWidgets('T5: duplicate falls back to next fitting gap, and fails closed with errNoRoomForDuplicate when full', (tester) async {
      final env = await _pumpF1B(tester);
      // Move clip-v2 to [3, 5), leaving [5, 8) free.
      expect(
        env.session.professional.moveNestedEditorClip(env.f1.clipV2, doc.Q.of(3)),
        isTrue,
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.clipV1}')));
      await _tapVisible(tester, find.byKey(const Key('nested-inner-duplicate')));

      var d = env.session.professional.nleDocument;
      final dupId = env.session.professional.nestedEditorState.selectedClipId!;
      expect(_clipStart(d, dupId), doc.Q.of(5));
      expect(_clipDur(d, dupId), doc.Q.of(2));

      // Now [1,3), [3,5), [5,7) occupied; only [7,8) (1s) left -> cannot fit 2s copy.
      final beforeJson = jsonEncode(d.toJson());
      final undoBefore = env.session.undoDepth;
      await _tapVisible(tester, find.byKey(const Key('nested-inner-duplicate')));
      expect(env.session.professional.nestedEditorState.innerTimelineErrorCode, 'errNoRoomForDuplicate');
      expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
      expect(jsonEncode(env.session.professional.nleDocument.toJson()), beforeJson);
      expect(env.session.undoDepth, undoBefore);
    });

    testWidgets('T6: static and opacity keyframe effects are removed on delete, deep-copied on duplicate, restored on undo', (tester) async {
      final env = await _pumpF1B(tester);
      final raw = jsonDecode(jsonEncode(env.session.professional.nleDocument.toJson())) as Map<String, dynamic>;
      final seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == env.f1.seqB);
      final vt = (seqB['tracks'] as List).first as Map<String, dynamic>;
      final v1 = (vt['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == env.f1.clipV1);
      v1['effectIds'] = ['fx-s', 'fx-op'];
      raw['effects'] = [
        {
          'id': 'fx-s',
          'version': '1',
          'owner': {'kind': 'clip', 'id': env.f1.clipV1},
          'type': 'crop',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {'left': 0.0, 'top': 0.0, 'right': 1.0, 'bottom': 1.0},
          'keyframes': <Map<String, dynamic>>[],
          'extensions': <String, dynamic>{},
        },
        {
          'id': 'fx-op',
          'version': '1',
          'owner': {'kind': 'clip', 'id': env.f1.clipV1},
          'type': 'opacity',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {'value': 1.0},
          'keyframes': [
            {'id': 'k1', 'param': 'value', 'localTime': doc.Q.of(0).toJson(), 'value': 0.9, 'interpolation': 'linear', 'easing': null},
            {'id': 'k2', 'param': 'value', 'localTime': doc.Q.of(1).toJson(), 'value': 0.4, 'interpolation': 'linear', 'easing': null},
          ],
          'extensions': <String, dynamic>{},
        },
      ];
      env.session.professional.returnNestedEditorTo(0);
      env.session.professional.bindNleDocument(doc.ProjectDocument.fromJson(raw));
      await tester.pumpAndSettle();
      await _enterB(tester, env.session, env.f1);
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.clipV1}')));

      // Duplicate first.
      await _tapVisible(tester, find.byKey(const Key('nested-inner-duplicate')));
      var d = env.session.professional.nleDocument;
      final dupId = env.session.professional.nestedEditorState.selectedClipId!;
      final dupFxIds = (_findClip(d, dupId)['effectIds'] as List).cast<String>();
      expect(dupFxIds.length, 2);
      expect(dupFxIds.toSet().intersection({'fx-s', 'fx-op'}), isEmpty);
      final effects = (d.toJson()['effects'] as List).cast<Map<String, dynamic>>();
      final dupOp = effects.singleWhere((e) => dupFxIds.contains(e['id']) && e['type'] == 'opacity');
      final dupKfs = (dupOp['keyframes'] as List).cast<Map<String, dynamic>>();
      expect(dupKfs.map((k) => k['id']).toSet().intersection({'k1', 'k2'}), isEmpty);
      expect(dupKfs[0]['value'], 0.9);
      expect(dupKfs[1]['value'], 0.4);

      // Undo duplicate, then delete clip-v1.
      env.session.undoActiveScope();
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.clipV1}')));
      await _tapVisible(tester, find.byKey(const Key('nested-inner-delete')));
      d = env.session.professional.nleDocument;
      expect((d.toJson()['effects'] as List), isEmpty);
      expect(doc.ProjectDocument.fromJson(d.toJson()), isNotNull);

      // Undo delete restores clip and effects.
      env.session.undoActiveScope();
      await tester.pumpAndSettle();
      d = env.session.professional.nleDocument;
      expect(_hasClip(d, env.f1.clipV1), isTrue);
      expect((d.toJson()['effects'] as List).length, 2);
    });

    testWidgets('T7: fail-closed matrix shows inline error without mutating doc, professionalData, undoDepth, or opening Dialog', (tester) async {
      final env = await _pumpF1B(tester, selectV1: false);
      final c = env.session.professional;

      // 1. No selection -> buttons disabled, shortcut fails closed with errNoSelection.
      final delBtn = tester.widget<OutlinedButton>(find.byKey(const Key('nested-inner-delete')));
      expect(delBtn.onPressed, isNull);
      final beforeNoSel = jsonEncode(c.nleDocument.toJson());
      final undoNoSel = env.session.undoDepth;
      env.session.handleShortcut(DesktopShortcutId.deleteSelection);
      await tester.pumpAndSettle();
      expect(c.nestedEditorState.innerTimelineErrorCode, 'errNoSelection');
      expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
      expect(jsonEncode(c.nleDocument.toJson()), beforeNoSel);
      expect(env.session.undoDepth, undoNoSel);
      expect(find.byType(Dialog), findsNothing);

      final baseRaw = jsonDecode(jsonEncode(c.nleDocument.toJson())) as Map<String, dynamic>;
      final baseProf = jsonDecode(jsonEncode(c.data)) as Map<String, dynamic>;

      // Helper to run fail-closed check after mutating raw doc or prof data.
      Future<void> verifyFailClosed(
        void Function(Map<String, dynamic> raw, Map<String, dynamic> prof) mutate, {
        required String targetClip,
        bool ripple = false,
        bool expectAll = true,
        bool selectByTap = true,
        String? expected,
      }) async {
        final raw = jsonDecode(jsonEncode(baseRaw)) as Map<String, dynamic>;
        final prof = jsonDecode(jsonEncode(baseProf)) as Map<String, dynamic>;
        mutate(raw, prof);
        c.returnNestedEditorTo(0);
        c.bindNleDocument(doc.ProjectDocument.fromJson(raw));
        final liveProf = env.session.professionalPanelPreview;
        if (jsonEncode(prof) != jsonEncode(baseProf)) {
          liveProf['clips'] = jsonDecode(jsonEncode(prof['clips']));
        } else if (liveProf['clips'] is Map &&
            (liveProf['clips'] as Map)['clip-v1'] is Map &&
            ((liveProf['clips'] as Map)['clip-v1'] as Map)['mask'] is Map) {
          (liveProf['clips'] as Map).remove('clip-v1');
        }
        await tester.pumpAndSettle();
        await _enterB(tester, env.session, env.f1);
        if (selectByTap) {
          await _tapVisible(tester, find.byKey(Key('nested-inner-clip-$targetClip')));
        } else {
          expect(find.byKey(Key('nested-inner-clip-$targetClip')), findsNothing);
          c.nestedEditorState.selectedClipId = targetClip;
          c.session.bumpClosedItems();
          await tester.pumpAndSettle();
        }
        final storedClips = prof['clips'];
        if (storedClips is Map && storedClips[targetClip] != null) {
          expect(
            jsonEncode((c.data['clips'] as Map?)?[targetClip]),
            jsonEncode(storedClips[targetClip]),
          );
        }
        final snapDoc = jsonEncode(c.nleDocument.toJson());
        final snapProf = jsonEncode(c.data);
        final snapUndo = env.session.undoDepth;
        if (selectByTap) {
          await _tapVisible(
            tester,
            find.byKey(Key(ripple ? 'nested-inner-ripple-delete' : 'nested-inner-delete')),
          );
        } else {
          c.nestedEditorState.selectedClipId = targetClip;
          env.session.handleShortcut(DesktopShortcutId.deleteSelection);
          await tester.pumpAndSettle();
        }
        expect(jsonEncode(c.nleDocument.toJson()) == snapDoc, isTrue, reason: 'snapDoc changed for $targetClip');
        expect(jsonEncode(c.data) == snapProf, isTrue, reason: 'snapProf changed for $targetClip');
        expect(env.session.undoDepth, snapUndo);
        expect(find.byType(Dialog), findsNothing);
        final err = c.nestedEditorState.innerTimelineErrorCode ??
            c.nestedEditorState.errorCode ??
            c.nestedEditorState.errorKey?.name;
        expect(err, isNotNull, reason: 'Expected an error for $targetClip');
        if (expected != null) expect(err, expected);
        for (final kind in [
          doc.NestedStructuralEditKind.delete,
          doc.NestedStructuralEditKind.rippleDelete,
          doc.NestedStructuralEditKind.duplicate,
        ]) {
          if (expectAll) {
            final result = c.editNestedEditorStructure(
              NestedInnerEditRequest(clipId: targetClip, kind: kind, time: doc.Q.of(0)),
            );
            expect(result.ok, isFalse);
            expect(jsonEncode(c.nleDocument.toJson()) == snapDoc, isTrue, reason: 'snapDoc changed for $targetClip');
            expect(jsonEncode(c.data) == snapProf, isTrue, reason: 'snapProf changed for $targetClip');
            expect(env.session.undoDepth, snapUndo);
          }
        }
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      }

      // 2. Locked track
      await verifyFailClosed((raw, _) {
        final seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == env.f1.seqB);
        ((seqB['tracks'] as List).first as Map)['locked'] = true;
      }, targetClip: 'clip-v1');

      // 3. Field lock on clip timelineRange
      await verifyFailClosed((raw, _) {
        final seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == env.f1.seqB);
        final v1 = (((seqB['tracks'] as List).first as Map)['items'] as List).cast<Map>().firstWhere((i) => i['id'] == 'clip-v1');
        v1['lockedFields'] = ['timelineRange'];
      }, targetClip: 'clip-v1');

      // 4. Linked clip
      await verifyFailClosed((raw, _) {
        final seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == env.f1.seqB);
        final v1 = (((seqB['tracks'] as List).first as Map)['items'] as List).cast<Map>().firstWhere((i) => i['id'] == 'clip-v1');
        v1['linkGroupId'] = 'lg-1';
        raw['linkGroups'] = [
          {
            'id': 'lg-1',
            'anchorClipId': 'clip-v1',
            'syncPolicy': 'allowOutOfSync',
            'members': [
              {'clipId': 'clip-v1', 'offset': doc.Q.of(0).toJson()},
              {'clipId': 'clip-a-inner-1', 'offset': doc.Q.of(1).toJson()},
            ],
          },
        ];
        final a1 = (((seqB['tracks'] as List).last as Map)['items'] as List).cast<Map>().firstWhere((i) => i['id'] == 'clip-a-inner-1');
        a1['linkGroupId'] = 'lg-1';
      }, targetClip: 'clip-v1', expected: 'errLinked');

      Map<String, dynamic> captionTrack(Map<String, dynamic> template) => {
        ...template,
        'id': 'track-root-caption',
        'sequenceId': template['sequenceId'],
        'kind': 'caption',
        'name': 'C1',
        'order': 3,
        'locked': false,
        'busId': null,
        'items': <dynamic>[],
      };

      // 5. Caption anchor on target
      await verifyFailClosed((raw, _) {
        final seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == raw['rootSequenceId']);
        final tracks = seqB['tracks'] as List;
        final template = jsonDecode(jsonEncode(tracks.first)) as Map<String, dynamic>;
        template['sequenceId'] = seqB['id'];
        tracks.add(captionTrack(template));
        raw['captions'] = [
          {
            'id': 'cap-1',
            'trackId': 'track-root-caption',
            'version': seqB['version'],
            'language': 'zh-CN',
            'text': 'hi',
            'anchor': {
              'kind': 'clipLocal',
              'clipId': 'clip-v1',
              'range': {
                'start': doc.Q.of(0).toJson(),
                'duration': doc.Q.of(1).toJson(),
              },
            },
            'timelineRange': {
              'start': doc.Q.of(1).toJson(),
              'duration': doc.Q.of(1).toJson(),
            },
            'styleEffectId': null,
            'manualFields': <String>[],
            'words': <Object>[],
            'speakerId': null,
          },
        ];
      }, targetClip: 'clip-v1', expected: 'errAnchored');

      void addMarker(Map<String, dynamic> raw, String clipId, int time) {
        final seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == env.f1.seqB);
        seqB['markerIds'] = ['mk-anchored-1'];
        (raw['markers'] as List).add({
          'id': 'mk-anchored-1',
          'sequenceId': env.f1.seqB,
          'label': 'Anchor',
          'colorRGBA': [0, 0.5, 1, 1],
          'anchor': {'kind': 'clipLocal', 'clipId': clipId},
          'time': doc.Q.of(time).toJson(),
          'duration': doc.Q.of(0).toJson(),
          'ripple': false,
        });
      }

      // 6. Marker anchor on target
      await verifyFailClosed((raw, _) {
        addMarker(raw, 'clip-v1', 1);
      }, targetClip: 'clip-v1', expected: 'errAnchored');

      // 7. Non-empty professionalData
      await verifyFailClosed((_, prof) {
        prof['clips'] = {'clip-v1': {'mask': {'shape': 'rect'}}};
      }, targetClip: 'clip-v1', expected: 'errProfessional');

      // 8. Caption track: the document stores captions separately and rejects
      // media items on caption tracks. A caption id cannot be selected as an
      // inner clip, and attempting any of the three edits leaves it unchanged.
      {
        final raw = jsonDecode(jsonEncode(baseRaw)) as Map<String, dynamic>;
        final seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == env.f1.seqB);
        final tracks = seqB['tracks'] as List;
        final capTrack = captionTrack(
          jsonDecode(jsonEncode(tracks[1])) as Map<String, dynamic>,
        );
        capTrack['sequenceId'] = env.f1.seqB;
        tracks.add(capTrack);
        raw['captions'] = [
          {
            'id': 'cap-track-1',
            'trackId': capTrack['id'],
            'version': seqB['version'],
            'language': 'zh-CN',
            'text': 'caption',
            'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
            'timelineRange': {
              'start': doc.Q.of(1).toJson(),
              'duration': doc.Q.of(1).toJson(),
            },
            'styleEffectId': null,
            'manualFields': <String>[],
            'words': <Object>[],
            'speakerId': null,
          },
        ];
        final invalid = jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;
        final invalidSeq = (invalid['sequences'] as List).cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == env.f1.seqB);
        ((invalidSeq['tracks'] as List).last as Map)['items'] = [
          {
            'id': 'gap-caption-invalid',
            'trackId': capTrack['id'],
            'timelineRange': {
              'start': doc.Q.of(0).toJson(),
              'duration': doc.Q.of(8).toJson(),
            },
          },
        ];
        expect(
          () => doc.ProjectDocument.fromJson(invalid),
          throwsA(isA<Exception>().having(
            (e) => e.toString(),
            'error',
            contains('CAPTION_TRACK_ITEMS'),
          )),
        );
      }
      await verifyFailClosed((raw, _) {
        final root = (raw['sequences'] as List).cast<Map<String, dynamic>>()
            .firstWhere((s) => s['id'] == raw['rootSequenceId']);
        final tracks = root['tracks'] as List;
        final capTrack = captionTrack(
          jsonDecode(jsonEncode(tracks.first)) as Map<String, dynamic>,
        );
        capTrack['sequenceId'] = root['id'];
        tracks.add(capTrack);
        raw['captions'] = [
          {
            'id': 'cap-track-1',
            'trackId': capTrack['id'],
            'version': root['version'],
            'language': 'zh-CN',
            'text': 'caption',
            'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
            'timelineRange': {
              'start': doc.Q.of(1).toJson(),
              'duration': doc.Q.of(1).toJson(),
            },
            'styleEffectId': null,
            'manualFields': <String>[],
            'words': <Object>[],
            'speakerId': null,
          },
        ];
      }, targetClip: 'cap-track-1', selectByTap: false);

      // 9. Transition: existing local-editing admission rejects nested transitions
      await verifyFailClosed((raw, _) {
        final seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == env.f1.seqB);
        final vt = (seqB['tracks'] as List).first as Map<String, dynamic>;
        final items = (vt['items'] as List).cast<Map<String, dynamic>>();
        items.firstWhere((i) => i['id'] == 'clip-v2')['timelineRange'] = {
          'start': doc.Q.of(3).toJson(),
          'duration': doc.Q.of(2).toJson(),
        };
        items.firstWhere((i) => i['id'] == 'clip-v2')['sourceRange'] = {'start': doc.Q.of(1).toJson(), 'duration': doc.Q.of(2).toJson()};
        items.removeWhere((i) => i['id'] == 'gap-b-1');
        items.firstWhere((i) => i['id'] == 'gap-b-2')['timelineRange'] = {
          'start': doc.Q.of(5).toJson(),
          'duration': doc.Q.of(3).toJson(),
        };
        raw['transitions'] = [
          {
            'after': doc.Q.of(1, 2).toJson(),
            'before': doc.Q.of(1, 2).toJson(),
            'curve': 'linear',
            'cut': doc.Q.of(3).toJson(),
            'enabled': true,
            'id': 'tr-b-1',
            'kind': 'dissolve',
            'leftClipId': 'clip-v1',
            'missingHandlePolicy': 'reject',
            'rightClipId': 'clip-v2',
            'sequenceId': env.f1.seqB,
            'trackId': vt['id'],
            'version': '1',
          },
        ];
      }, targetClip: 'clip-v1', expected: 'TRANSITION_PROFILE_UNSUPPORTED');

      // 10. Ripple delete where following clip (clip-v2) has marker anchor.
      // Existing local admission rejects inner-sequence markers before editing.
      await verifyFailClosed((raw, _) {
        addMarker(raw, 'clip-v2', 5);
      }, targetClip: 'clip-v1', ripple: true, expectAll: false, expected: 'MARKER_IDS_MISMATCH');
    });

    testWidgets('T8: single-step cross-layer undo/redo restores clips, gaps, effects, selection groups, and clears redo on new edit', (tester) async {
      final env = await _pumpF1B(tester);
      final beforeAll = jsonEncode(env.session.professional.nleDocument.toJson());

      // Step 1: inside B (depth 2), delete clip-v1.
      await _tapVisible(tester, find.byKey(const Key('nested-inner-delete')));
      expect(_hasClip(env.session.professional.nleDocument, env.f1.clipV1), isFalse);

      // Step 2: go up to A (depth 1), select clipB, duplicate clipB (A has [0,3), B=[3,7), [7,10) -> B is 4s so move B to [0,4) first or check space; instead duplicate clip-v2 in B then go up).
      // Return to A and move B to [0,4) so [4,10) has 6s room for 4s duplicate of B!
      env.session.professional.returnNestedEditorTo(1);
      await tester.pumpAndSettle();
      expect(
        env.session.professional.moveNestedEditorClip(env.f1.innerClipB, doc.Q.of(0)),
        isTrue,
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.innerClipB}')));
      await _tapVisible(tester, find.byKey(const Key('nested-inner-duplicate')));
      final dupBId = env.session.professional.nestedEditorState.selectedClipId!;
      expect(_clipStart(env.session.professional.nleDocument, dupBId), doc.Q.of(4));

      // Return to root timeline.
      env.session.professional.returnNestedEditorTo(0);
      await tester.pumpAndSettle();
      expect(env.session.professional.isNestedEditorActive, isFalse);

      // Undo 1 -> returns to layer A and removes dupBId.
      env.session.undoActiveScope();
      await tester.pumpAndSettle();
      expect(env.session.professional.isNestedEditorActive, isTrue);
      expect(env.session.professional.nestedEditorState.path.length, 1);
      expect(_hasClip(env.session.professional.nleDocument, dupBId), isFalse);

      // Undo 2 -> undoes move of B in layer A.
      env.session.undoActiveScope();
      await tester.pumpAndSettle();

      // Undo 3 -> returns to layer B (depth 2) and restores clip-v1!
      env.session.undoActiveScope();
      await tester.pumpAndSettle();
      expect(env.session.professional.nestedEditorState.path.length, 2);
      expect(_hasClip(env.session.professional.nleDocument, env.f1.clipV1), isTrue);
      expect(jsonEncode(env.session.professional.nleDocument.toJson()), beforeAll);

      // Redo 3 steps restores exact same dupBId.
      env.session.redoActiveScope();
      env.session.redoActiveScope();
      env.session.redoActiveScope();
      await tester.pumpAndSettle();
      expect(_hasClip(env.session.professional.nleDocument, dupBId), isTrue);

      // Undo once, then perform a new edit -> redo stack is cleared.
      env.session.undoActiveScope();
      await tester.pumpAndSettle();
      expect(env.session.canRedo, isTrue);
      env.session.professional.selectNestedEditorClip(env.f1.innerClipB);
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(const Key('nested-inner-delete')));
      expect(env.session.canRedo, isFalse);
    });

    testWidgets('T9: speed-ramped clip delete, historical inner compound duplicate & delete preserve child sequence', (tester) async {
      final env = await _pumpF1B(tester);
      // 1. Add speed timeMap to clip-v1 and delete it.
      var raw = jsonDecode(jsonEncode(env.session.professional.nleDocument.toJson())) as Map<String, dynamic>;
      var seqB = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == env.f1.seqB);
      var v1 = (((seqB['tracks'] as List).first as Map)['items'] as List).cast<Map>().firstWhere((i) => i['id'] == env.f1.clipV1);
      v1['timeMap'] = {
        'kind': 'linear',
        'rate': doc.Q.of(2).toJson(),
      };
      v1['sourceRange'] = {
        'start': doc.Q.of(2).toJson(),
        'duration': doc.Q.of(4).toJson(),
      };
      env.session.professional.returnNestedEditorTo(0);
      env.session.professional.bindNleDocument(doc.ProjectDocument.fromJson(raw));
      await tester.pumpAndSettle();
      await _enterB(tester, env.session, env.f1);
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.clipV1}')));
      await _tapVisible(tester, find.byKey(const Key('nested-inner-delete')));
      expect(_hasClip(env.session.professional.nleDocument, env.f1.clipV1), isFalse);

      // 2. Exit to A (depth 1): pin clipB to a historical version, duplicate it, then delete clipB -> seqB definition remains!
      env.session.professional.returnNestedEditorTo(1);
      await tester.pumpAndSettle();
      raw = jsonDecode(jsonEncode(env.session.professional.nleDocument.toJson())) as Map<String, dynamic>;
      final seqA = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == env.f1.seqA);
      final aTrack = (seqA['tracks'] as List).first as Map<String, dynamic>;
      final clipB = (aTrack['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == env.f1.innerClipB);
      final origPinnedVer = clipB['source']['version'] as String;
      // Place clipB at [0, 4) so [4, 8) fits duplicate.
      clipB['timelineRange'] = {'start': doc.Q.of(0).toJson(), 'duration': doc.Q.of(4).toJson()};
      aTrack['items'] = [
        clipB,
        {'id': 'gap-a-end', 'trackId': aTrack['id'], 'timelineRange': {'start': doc.Q.of(4).toJson(), 'duration': doc.Q.of(6).toJson()}},
      ];
      env.session.professional.returnNestedEditorTo(0);
      env.session.professional.bindNleDocument(doc.ProjectDocument.fromJson(raw));
      await tester.pumpAndSettle();
      expect(env.session.professional.enterNestedEditor(env.f1.rootClipA), isTrue);
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.innerClipB}')));
      await _tapVisible(tester, find.byKey(const Key('nested-inner-duplicate')));
      final dupBId = env.session.professional.nestedEditorState.selectedClipId!;
      expect(_findClip(env.session.professional.nleDocument, dupBId)['source']['version'], origPinnedVer);

      // Delete original inner compound clipB -> seqB definition is still in sequences!
      // Tap the adjacent duplicate first to separate this selection from the
      // earlier tap on the original compound clip (two taps enter the compound).
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-$dupBId')));
      await _tapVisible(tester, find.byKey(Key('nested-inner-clip-${env.f1.innerClipB}')));
      await _tapVisible(tester, find.byKey(const Key('nested-inner-delete')));
      expect(_hasClip(env.session.professional.nleDocument, env.f1.innerClipB), isFalse);
      final seqIds = (env.session.professional.nleDocument.toJson()['sequences'] as List)
          .cast<Map>()
          .map((s) => s['id'])
          .toSet();
      expect(seqIds.contains(env.f1.seqB), isTrue);
    });

    testWidgets('T10: iOS 390x844 and Android 390x844 / 844x390 touch targets >= 48x48dp without overflow', (tester) async {
      for (final cfg in [
        (TargetPlatform.iOS, const Size(390, 844)),
        (TargetPlatform.android, const Size(390, 844)),
        (TargetPlatform.android, const Size(844, 390)),
      ]) {
        debugDefaultTargetPlatformOverride = cfg.$1;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final env = await _pumpF1B(
          tester,
          size: cfg.$2,
          platform: StudioPlatformUxKind.mobileCompact,
        );
        for (final keyStr in [
          'nested-inner-delete',
          'nested-inner-ripple-delete',
          'nested-inner-duplicate',
        ]) {
          final finder = find.byKey(Key(keyStr));
          expect(finder, findsOneWidget);
          await tester.ensureVisible(finder);
          await tester.pump();
          final sz = tester.getSize(finder);
          expect(sz.width, greaterThanOrEqualTo(48.0));
          expect(sz.height, greaterThanOrEqualTo(48.0));
        }
        // Vertical drag on timeline does not trigger delete/duplicate.
        final before = jsonEncode(env.session.professional.nleDocument.toJson());
        await tester.drag(find.byKey(const Key('nested-inner-timeline')), const Offset(0, -40), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(jsonEncode(env.session.professional.nleDocument.toJson()), before);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('T11: 5 locales + default zhHans without scope + Arabic RTL toolbar with LTR timeline', (tester) async {
      // Without WorkbenchLocaleScope -> defaults to zhHans.
      await _pumpF1B(tester);
      expect(find.text('删除'), findsWidgets);
      expect(find.text('波纹删除'), findsWidgets);
      expect(find.text('复制'), findsWidgets);

      final store = WorkbenchLocaleStore(initial: StudioUiLocale.en);
      final env = await _pumpF1B(tester, localeStore: store);
      expect(find.text('Delete'), findsWidgets);
      expect(find.text('Ripple Delete'), findsWidgets);
      expect(find.text('Duplicate'), findsWidgets);

      store.selectLocale(StudioUiLocale.ja);
      await tester.pumpAndSettle();
      expect(find.text('削除'), findsWidgets);
      expect(find.text('リップル削除'), findsWidgets);
      expect(find.text('複製'), findsWidgets);

      store.selectLocale(StudioUiLocale.es);
      await tester.pumpAndSettle();
      expect(find.text('Eliminar'), findsWidgets);
      expect(find.text('Eliminar con rizo'), findsWidgets);
      expect(find.text('Duplicar'), findsWidgets);

      store.selectLocale(StudioUiLocale.ar);
      await tester.pumpAndSettle();
      expect(find.text('حذف'), findsWidgets);
      expect(find.text('حذف متتابع'), findsWidgets);
      expect(find.text('تكرار'), findsWidgets);

      // Verify Arabic toolbar is RTL and timeline canvas stays LTR.
      final toolbarDir = Directionality.of(
        tester.element(find.byKey(const Key('nested-inner-toolbar'))),
      );
      expect(toolbarDir, TextDirection.rtl);
      final rulerDir = Directionality.of(
        tester.element(find.byKey(const Key('nested-inner-ruler'))),
      );
      expect(rulerDir, TextDirection.ltr);
      // Verify no-selection error in Arabic.
      env.session.professional.selectNestedEditorClip(null);
      env.session.handleShortcut(DesktopShortcutId.deleteSelection);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('nested-inner-error')), findsOneWidget);
    });

    testWidgets('T12: 4 skins x 4 accents use EditingBayPalette and static redline scan passes', (tester) async {
      final themeController = EditingBayThemeController();
      addTearDown(themeController.dispose);
      final env = await _pumpF1B(tester, themeController: themeController);

      for (final skin in EditingBaySkinMode.values) {
        for (final accent in EditingBayAccentPreset.values) {
          themeController.setSkinMode(skin);
          themeController.setAccentPreset(accent);
          await tester.pumpAndSettle();
          final ctx = tester.element(find.byKey(const Key('nested-inner-delete')));
          final palette = EditingBayPalette.of(ctx);
          final btn = tester.widget<OutlinedButton>(find.byKey(const Key('nested-inner-delete')));
          final fg = btn.style?.foregroundColor?.resolve(<WidgetState>{});
          expect(fg, palette.textPrimaryColor);
        }
      }
      // Execute duplicate under last skin/accent, verify depth preserved.
      await _tapVisible(tester, find.byKey(const Key('nested-inner-duplicate')));
      expect(env.session.professional.nestedEditorState.path.length, 2);

      // Static redline scan on touched UI files.
      final files = [
        'lib/nested_compound_editor_controller.dart',
        'lib/nested_inner_timeline_view.dart',
        'lib/nested_inner_timeline_i18n.dart',
      ];
      for (final rel in files) {
        final content = File(rel).readAsStringSync();
        expect(content.contains('package:flutter/material.dart'), isFalse, reason: rel);
        expect(content.contains('showDialog'), isFalse, reason: rel);
        expect(content.contains('showModalBottomSheet'), isFalse, reason: rel);
        expect(content.contains('AlertDialog'), isFalse, reason: rel);
        expect(content.contains('Color(0x'), isFalse, reason: rel);
        expect(content.contains('runtimeType.toString()'), isFalse, reason: rel);
        expect(content.contains('剪映式'), isFalse, reason: rel);
        expect(content.contains("import 'dart:io'"), isFalse, reason: rel);
        expect(content.contains("import 'dart:ffi'"), isFalse, reason: rel);
        expect(content.contains("import 'dart:isolate'"), isFalse, reason: rel);
        expect(content.contains("import 'dart:html'"), isFalse, reason: rel);
      }
    });
  });
}
