import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

// ---------------------------------------------------------------------------
// Fixture: 30 fps, main video V1 clip-v1 0–4 s + clip-v2 4–12 s (clip-v2 has a
// source head handle so dissolve works cleanly), audio A1 clip-a1, PiP V2
// clip-pip, one manually edited caption and one coloured clip-anchored marker.
// ---------------------------------------------------------------------------

Map<String, dynamic> _clone(Object? o) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(o)) as Map);

ProjectDocument buildFixture({
  bool lockMainTrack = false,
  bool lockPipTrack = false,
  bool lockAudioTrack = false,
  bool lockCaptionTrack = false,
  List<String> lockClipV1Fields = const [],
  List<String> lockClipV2Fields = const [],
  bool withCaptionTrack = true,
}) {
  final session = DesktopWorkbenchSession();
  final port = WorkbenchTimelineEditPort(session);
  final j = _clone(port.current.toJson());
  final seq = (j['sequences'] as List).first as Map;
  final tracks = seq['tracks'] as List;
  final v1 = tracks[0] as Map;
  final items = v1['items'] as List;
  final c1 = _clone(items[0]);
  final c2 = _clone(items[2]);
  c1['lockedFields'] = lockClipV1Fields;
  c2['lockedFields'] = lockClipV2Fields;
  c2['timelineRange'] = {'start': Q.of(4).toJson(), 'duration': Q.of(8).toJson()};
  c2['sourceRange'] = {'start': Q.of(4).toJson(), 'duration': Q.of(8).toJson()};
  v1['items'] = [c1, c2];
  v1['locked'] = lockMainTrack;
  (tracks[1] as Map)['locked'] = lockAudioTrack;
  final pipClip = _clone(c1);
  pipClip['id'] = 'clip-pip';
  pipClip['trackId'] = 'V2';
  pipClip['lockedFields'] = <Object?>[];
  pipClip['timelineRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(4).toJson()};
  pipClip['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(4).toJson()};
  final pip = _clone(v1);
  pip['id'] = 'V2';
  pip['name'] = 'V2';
  pip['order'] = 2;
  pip['locked'] = lockPipTrack;
  pip['items'] = [pipClip];
  tracks.add(pip);
  if (withCaptionTrack) {
    final cap = _clone(v1);
    cap['id'] = 'C1';
    cap['name'] = 'C1';
    cap['kind'] = 'caption';
    cap['order'] = 3;
    cap['locked'] = lockCaptionTrack;
    cap['items'] = <Object?>[];
    tracks.add(cap);
  }
  seq['duration'] = Q.of(12).toJson();
  for (final a in j['assets'] as List) {
    for (final st in (a as Map)['streams'] as List) {
      (st as Map)['duration'] = Q.of(30).toJson();
    }
  }
  j['captions'] = [
    {
      'id': 'cap-manual',
      'version': '1',
      'trackId': withCaptionTrack ? 'C1' : 'pending',
      'timelineRange': {'start': Q.of(5).toJson(), 'duration': Q.of(2).toJson()},
      'text': '手改字幕',
      'language': 'zh',
      'styleEffectId': null,
      'anchor': {
        'kind': 'clipLocal',
        'clipId': 'clip-v2',
        'range': {'start': Q.of(1).toJson(), 'duration': Q.of(2).toJson()},
      },
      'manualFields': ['text'],
      'words': <Object?>[],
      'speakerId': null,
    },
  ];
  j['markers'] = [
    {
      'id': 'm-keep',
      'sequenceId': 'sequence-main',
      'label': '保留点',
      'colorRGBA': [0.2, 0.5, 1, 1],
      'anchor': {'kind': 'clipLocal', 'clipId': 'clip-v2'},
      'time': Q.of(5).toJson(),
      'duration': Q.of(0).toJson(),
      'ripple': false,
    },
  ];
  seq['markerIds'] = ['m-keep'];
  return ProjectDocument.fromJson(j);
}

Map<String, dynamic> docJson(TimelineEditPort port) =>
    Map<String, dynamic>.from(port.current.toJson());

String contentHash(TimelineEditPort port) {
  final j = Map<String, dynamic>.from(port.current.toJson())..['revision'] = '0';
  return ProjectDocument.fromJson(j).canonicalJson;
}

List<Map<String, dynamic>> trackItems(TimelineEditPort port, String trackId) {
  final seq = (docJson(port)['sequences'] as List).first as Map;
  for (final t in seq['tracks'] as List) {
    if ((t as Map)['id'] == trackId) {
      return (t['items'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
  }
  return const [];
}

bool isGap(Map<String, dynamic> item) => item['source'] == null;

List<String> clipIds(TimelineEditPort port, String trackId) => [
      for (final it in trackItems(port, trackId))
        if (!isGap(it)) it['id'] as String,
    ];

Q itemStart(Map<String, dynamic> it) =>
    Q.fromJson(Map<String, dynamic>.from((it['timelineRange'] as Map)['start'] as Map));

List<Map<String, dynamic>> captions(TimelineEditPort port) =>
    (docJson(port)['captions'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

List<Map<String, dynamic>> markers(TimelineEditPort port) =>
    (docJson(port)['markers'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

int undoDepthOf(TimelineEditPort port) {
  if (port is MemoryTimelineEditPort) return port.commandCount;
  if (port is WorkbenchTimelineEditPort) return port.session.undoDepth;
  return -1;
}

class Harness {
  Harness(this.port, {this.session});
  final TimelineEditPort port;
  final DesktopWorkbenchSession? session;
  late final AgentHarness harness = createWorkbenchAgentHarness(port: port);
}

class HostState {
  HostState({
    this.draftId = 'draft-ms',
    this.usesWorkbenchPort = false,
    this.projectGeneration = 0,
    this.hasActivePanelSession = false,
  });
  String? draftId;
  bool usesWorkbenchPort;
  int projectGeneration;
  bool hasActivePanelSession;

  AgentWorkbenchHostContext toContext() => AgentWorkbenchHostContext(
        draftId: draftId,
        usesWorkbenchPort: usesWorkbenchPort,
        projectGeneration: projectGeneration,
        hasActivePanelSession: hasActivePanelSession,
      );
}

Widget wrap(Widget child, {EditingBayPalette? palette}) {
  final base = EditingBayTokens.themeData();
  return MaterialApp(
    theme: palette == null ? base : base.copyWith(extensions: [palette]),
    home: Scaffold(body: child),
  );
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> mountPage(
  WidgetTester tester,
  Harness h, {
  HostState? host,
  bool compact = false,
  EditingBayPalette? palette,
  Size size = const Size(1440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    wrap(
      AgentConversationPage(
        harness: h.harness,
        compact: compact,
        onBack: () {},
        onOpenWorkbench: () {},
        hostContextProvider: host?.toContext,
      ),
      palette: palette,
    ),
  );
  await settle(tester);
}

Future<void> tapKey(WidgetTester tester, String key, {bool warnIfMissed = true}) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 20));
  await tester.tap(finder, warnIfMissed: warnIfMissed);
  await settle(tester);
}

Future<void> stage(WidgetTester tester, String text) async {
  final input = find.byKey(const Key('agent-input'));
  await tester.ensureVisible(input);
  await tester.enterText(input, text);
  await tester.pump(const Duration(milliseconds: 20));
  await tapKey(tester, 'shell-agent-stage-demo');
}

Future<void> addSteps(WidgetTester tester, String text) async {
  final input = find.byKey(const Key('agent-multistep-add-input'));
  await tester.ensureVisible(input);
  await tester.enterText(input, text);
  await tester.pump(const Duration(milliseconds: 20));
  await tapKey(tester, 'agent-multistep-add');
}

bool enabled(WidgetTester tester, String key) {
  final w = tester.widget(find.byKey(Key(key)));
  if (w is ButtonStyleButton) return w.onPressed != null;
  return false;
}

Finder rows() => find.byWidgetPredicate((w) {
      final k = w.key;
      return k is ValueKey<String> && k.value.startsWith('agent-multistep-row-');
    });

List<String> rowKeys(WidgetTester tester) => [
      for (final e in rows().evaluate()) (e.widget.key! as ValueKey<String>).value,
    ];

String panelText(WidgetTester tester) {
  final panel = find.byKey(const Key('agent-multistep-panel'));
  final texts = find.descendant(of: panel, matching: find.byType(Text));
  return [
    for (final e in texts.evaluate())
      (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '',
  ].join('\n');
}

const example = '在 2秒切开并删除右半段；将音频音量设为 -6 dB；添加叠化转场';

void main() {
  tearDown(() {
    WorkbenchLocaleStore.shared.selectLocale(StudioUiLocale.zhHans);
  });

  testWidgets('T1 compound sentence, quotes and single-intent compatibility', (tester) async {
    final port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
    final h = Harness(port);
    await mountPage(tester, h);
    expect(find.byKey(const Key('agent-multistep-toggle')), findsOneWidget);

    final revBefore = port.revision;
    final undoBefore = undoDepthOf(port);
    final hashBefore = contentHash(port);
    await stage(tester, example);
    expect(find.byKey(const Key('agent-multistep-panel')), findsOneWidget);
    expect(rows(), findsNWidgets(4)); // split + delete right + audio gain + dissolve
    expect(find.byKey(const Key('agent-diff-card')), findsNothing);
    expect(port.revision, revBefore);
    expect(contentHash(port), hashBefore);
    expect(undoDepthOf(port), undoBefore);
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));
    expect(enabled(tester, 'shell-agent-confirm'), isTrue);

    // Quoted caption containing separators stays one step.
    await tapKey(tester, 'agent-multistep-discard');
    await stage(tester, '加一条字幕：「先然后；保留」；在 2秒分割');
    expect(rows(), findsNWidgets(2));
    expect(panelText(tester), contains('先然后；保留'));

    // Single legacy instruction still uses the old approval card.
    await tapKey(tester, 'agent-multistep-discard');
    await stage(tester, '加一条字幕：开场字幕');
    expect(find.byKey(const Key('agent-multistep-panel')), findsNothing);
    expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
  });

  testWidgets('T2 left/right linkage, captions and markers preserved', (tester) async {
    final port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
    final h = Harness(port);
    await mountPage(tester, h);
    final manualBefore = captions(port).firstWhere((c) => c['id'] == 'cap-manual');
    final markerBefore = markers(port).firstWhere((m) => m['id'] == 'm-keep');
    await stage(
      tester,
      '在 2秒分割；将左半段不透明度设为 50%；将右半段缩放为 120%；加一条字幕：第一条；加一条字幕：第二条；在播放头打点标记：点一；在播放头打点标记：点二',
    );
    expect(rows(), findsNWidgets(7));
    final text = panelText(tester);
    expect(text, contains('左半段'));
    expect(text, contains('右半段'));
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: text);

    await tapKey(tester, 'agent-multistep-confirm');
    final right = clipIds(port, 'V1').firstWhere((id) => id != 'clip-v1' && id != 'clip-v2');
    final effects = (docJson(port)['effects'] as List).cast<Map>();
    final opacity = effects.where(
      (e) => e['type'] == 'opacity' && (e['owner'] as Map)['id'] == 'clip-v1',
    );
    expect(opacity, isNotEmpty);
    final transform = effects.where(
      (e) => e['type'] == 'transform2d' && (e['owner'] as Map)['id'] == right,
    );
    expect(transform, isNotEmpty);
    expect(
      ((transform.first['parameters'] as Map)['scaleX'] as num).toDouble(),
      closeTo(1.2, 1e-9),
    );
    final caps = captions(port);
    expect(caps.map((c) => c['text']), containsAll(['第一条', '第二条', '手改字幕']));
    final manualAfter = caps.firstWhere((c) => c['id'] == 'cap-manual');
    for (final key in manualBefore.keys) {
      if (key == 'version') continue;
      expect(manualAfter[key], manualBefore[key], reason: 'manual caption field $key');
    }
    final ms = markers(port);
    expect(ms.map((m) => m['label']), containsAll(['点一', '点二', '保留点']));
    final markerAfter = ms.firstWhere((m) => m['id'] == 'm-keep');
    expect(markerAfter['colorRGBA'], markerBefore['colorRGBA']);
    expect(markerAfter['anchor'], markerBefore['anchor']);
  });

  testWidgets('T3 edit, reorder, remove, restore and 8-step limit', (tester) async {
    final port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
    final h = Harness(port);
    await mountPage(tester, h);
    await tapKey(tester, 'agent-multistep-toggle');
    expect(find.byKey(const Key('agent-multistep-panel')), findsOneWidget);

    await addSteps(tester, '在 2秒分割；删除右半段；将音频音量设为 -6 dB');
    expect(rows(), findsNWidgets(3));
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));

    final keys = rowKeys(tester);
    final deleteUid = keys[1].replaceFirst('agent-multistep-row-', '');
    final gainUid = keys[2].replaceFirst('agent-multistep-row-', '');

    // Move delete before split -> dependency invalid, both confirm buttons disabled.
    await tapKey(tester, 'agent-multistep-up-$deleteUid');
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse);
    expect(enabled(tester, 'shell-agent-confirm'), isFalse);

    // Move back -> valid again.
    await tapKey(tester, 'agent-multistep-down-$deleteUid');
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));

    // Inline edit gain step.
    await tapKey(tester, 'agent-multistep-edit-$gainUid');
    await tester.enterText(
      find.byKey(Key('agent-multistep-edit-field-$gainUid')),
      '将音频音量设为 -12 dB',
    );
    await tapKey(tester, 'agent-multistep-edit-save-$gainUid');
    expect(panelText(tester), contains('-12'));

    // Remove and restore step.
    await tapKey(tester, 'agent-multistep-remove-$gainUid');
    expect(rows(), findsNWidgets(2));
    await tapKey(tester, 'agent-multistep-restore');
    expect(rows(), findsNWidgets(3));

    // Fill to 8 steps, then reject 9th step while preserving existing 8.
    await addSteps(
      tester,
      '加一条字幕：一；加一条字幕：二；加一条字幕：三；加一条字幕：四；加一条字幕：五',
    );
    expect(rows(), findsNWidgets(8));
    await addSteps(tester, '加一条字幕：第九条');
    expect(rows(), findsNWidgets(8));
    expect(panelText(tester), contains('8'));
  });

  testWidgets('T4 one apply, whole-group undo/redo, manual edit guard', (tester) async {
    final session = DesktopWorkbenchSession();
    session.playheadUs = 2000000;
    final port = WorkbenchTimelineEditPort(session);
    final h = Harness(port, session: session);
    final host = HostState(usesWorkbenchPort: true);
    await mountPage(tester, h, host: host);

    final undoBefore = session.undoDepth;
    final hashBefore = contentHash(port);
    await stage(
      tester,
      '在播放头分割；将左半段不透明度设为 50%；将音频音量设为 -6 dB；加一条字幕：组合；在播放头打点标记：点',
    );
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));

    await tapKey(tester, 'shell-agent-confirm');
    expect(session.undoDepth, undoBefore + 1);
    final hashAfterApply = contentHash(port);
    expect(hashAfterApply, isNot(hashBefore));

    // Undo whole group in 1 step.
    await tapKey(tester, 'agent-multistep-undo');
    expect(contentHash(port), hashBefore);

    // Redo whole group in 1 step.
    await tapKey(tester, 'agent-multistep-redo');
    expect(contentHash(port), hashAfterApply);

    // Manual edit after apply disables card undo so user's manual edit is safe.
    await port.commit(SetClipOpacity('clip-v2', 0.8), expectedRevision: port.revision);
    await settle(tester);
    expect(enabled(tester, 'agent-multistep-undo'), isFalse);
  });

  testWidgets('T5 locks and invalid input fail closed', (tester) async {
    Future<void> expectRejected(
      TimelineEditPort port,
      String prompt, {
      DesktopWorkbenchSession? session,
    }) async {
      final h = Harness(port, session: session);
      await mountPage(tester, h);
      final rev = port.revision;
      final hash = port.current.hash;
      final undo = undoDepthOf(port);
      await stage(tester, prompt);
      expect(find.byKey(const Key('agent-multistep-panel')), findsOneWidget);
      expect(enabled(tester, 'agent-multistep-confirm'), isFalse, reason: panelText(tester));
      expect(enabled(tester, 'shell-agent-confirm'), isFalse);
      await tapKey(tester, 'shell-agent-confirm', warnIfMissed: false);
      expect(port.revision, rev);
      expect(port.current.hash, hash);
      expect(undoDepthOf(port), undo);
    }

    // 1. Locked doc main track
    await expectRejected(
      MemoryTimelineEditPort(buildFixture(lockMainTrack: true), supportsCompound: true),
      '在 2秒分割；删除右半段',
    );
    // 2. Locked session track
    final lockedSess = DesktopWorkbenchSession()..playheadUs = 2000000;
    lockedSess.setTrack('V1', locked: true);
    await expectRejected(
      WorkbenchTimelineEditPort(lockedSess),
      '在播放头分割；删除右半段',
      session: lockedSess,
    );
    // 3. Locked clip field
    await expectRejected(
      MemoryTimelineEditPort(
        buildFixture(lockClipV1Fields: const ['opacity']),
        supportsCompound: true,
      ),
      '在 2秒分割；将左半段不透明度设为 50%',
    );
    // 4. Locked ripple-affected clip
    await expectRejected(
      MemoryTimelineEditPort(
        buildFixture(lockClipV2Fields: const ['timelineRange']),
        supportsCompound: true,
      ),
      '在 2秒分割；删除右半段',
    );
    // 5. Locked caption track
    await expectRejected(
      MemoryTimelineEditPort(buildFixture(lockCaptionTrack: true), supportsCompound: true),
      '加一条字幕：被锁；在 2秒分割',
    );
    // 6. Unknown command, out-of-range value, endpoint split
    await expectRejected(
      MemoryTimelineEditPort(buildFixture(), supportsCompound: true),
      '在 2秒分割；自动导出成片',
    );
    await expectRejected(
      MemoryTimelineEditPort(buildFixture(), supportsCompound: true),
      '在 2秒分割；将左半段不透明度设为 200%',
    );
    await expectRejected(
      MemoryTimelineEditPort(buildFixture(), supportsCompound: true),
      '在 0秒分割；删除右半段',
    );

    // 7. Post-preview session track lock blocks confirm
    final sess2 = DesktopWorkbenchSession()..playheadUs = 2000000;
    final port2 = WorkbenchTimelineEditPort(sess2);
    final h2 = Harness(port2, session: sess2);
    await mountPage(tester, h2);
    await stage(tester, '在播放头分割；将左半段不透明度设为 50%');
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));
    sess2.setTrack('V1', locked: true);
    await settle(tester);
    final revAfterLock = port2.revision;
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse);
    await tapKey(tester, 'agent-multistep-confirm', warnIfMissed: false);
    expect(port2.revision, revAfterLock);
  });

  testWidgets('T6 conflict, cancel, project switch, panel session, no compound', (tester) async {
    final port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
    final h = Harness(port);
    final host = HostState();
    await mountPage(tester, h, host: host);

    await stage(tester, '在 2秒分割；将左半段不透明度设为 50%');
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));

    // Mutate document externally -> REVISION_CONFLICT on confirm -> repreview works.
    await port.commit(
      SetClipOpacity('clip-v2', 0.8),
      expectedRevision: port.revision,
    );
    await tapKey(tester, 'agent-multistep-confirm', warnIfMissed: false);
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse);
    expect(find.byKey(const Key('agent-multistep-repreview')), findsOneWidget);
    await tapKey(tester, 'agent-multistep-repreview');
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));

    // Project generation switch invalidates old draft.
    host.projectGeneration = 2;
    await tapKey(tester, 'agent-multistep-confirm', warnIfMissed: false);
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse);

    // Discard cleans up draft without writing.
    await tapKey(tester, 'agent-multistep-discard');
    expect(find.byKey(const Key('agent-multistep-panel')), findsNothing);

    // Active panel session disables apply.
    host.projectGeneration = 2;
    host.hasActivePanelSession = true;
    await stage(tester, '在 2秒分割；将左半段不透明度设为 50%');
    expect(find.byKey(const Key('agent-multistep-panel')), findsOneWidget);
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse);

    // Port without compound transaction support refuses with zero partial write.
    final noCompPort = MemoryTimelineEditPort(buildFixture(), supportsCompound: false);
    final noCompH = Harness(noCompPort);
    await mountPage(tester, noCompH);
    final revNoComp = noCompPort.revision;
    await stage(tester, '在 2秒分割；将左半段不透明度设为 50%');
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse);
    expect(noCompPort.revision, revNoComp);
  });

  testWidgets('T7 main track, picture-in-picture and transition boundaries', (tester) async {
    // 1. Main track ripple close + dissolve transition.
    var port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
    var h = Harness(port);
    await mountPage(tester, h);
    await stage(tester, example);
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));
    await tapKey(tester, 'agent-multistep-confirm');
    final v1 = trackItems(port, 'V1');
    final v2clip = v1.firstWhere((it) => it['id'] == 'clip-v2');
    expect(itemStart(v2clip), Q.of(2));
    expect((docJson(port)['transitions'] as List), isNotEmpty);

    // 2. PiP delete leaves gap & preserves main track.
    port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
    h = Harness(port);
    await mountPage(tester, h);
    final mainBefore = clipIds(port, 'V1');
    await stage(tester, '在 2秒分割 [clip-pip]；删除右半段');
    expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));
    await tapKey(tester, 'agent-multistep-confirm');
    expect(clipIds(port, 'V1'), mainBefore);
    final pipItems = trackItems(port, 'V2');
    expect(pipItems.any(isGap), isTrue, reason: 'PiP delete leaves a gap');

    // 3. Keep gap then dissolve fails.
    port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
    h = Harness(port);
    await mountPage(tester, h);
    await stage(tester, '在 2秒分割；删除右半段并保留空隙；添加叠化转场');
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse);

    // 4. Delete right half of last clip then dissolve fails.
    port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
    h = Harness(port);
    await mountPage(tester, h);
    await stage(tester, '在 6秒分割 [clip-v2]；删除右半段；添加叠化转场');
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse, reason: panelText(tester));

    // 5. Multiple selected video clips -> ambiguous.
    final sess = DesktopWorkbenchSession()..playheadUs = 2000000;
    sess.selectClip('clip-v1');
    sess.selectClip('clip-v2', additive: true);
    final wPort = WorkbenchTimelineEditPort(sess);
    h = Harness(wPort, session: sess);
    await mountPage(tester, h);
    await stage(tester, '在播放头分割；删除右半段');
    expect(enabled(tester, 'agent-multistep-confirm'), isFalse);
    final audioTransitions = (docJson(wPort)['transitions'] as List)
        .where((t) => (t as Map)['kind'] != 'dissolve');
    expect(audioTransitions, isEmpty);
  });

  testWidgets('T8 five languages, RTL, skins and three viewports', (tester) async {
    final samples = <StudioUiLocale, String>{
      StudioUiLocale.zhHans: '在 2秒分割；删除右半段',
      StudioUiLocale.en: 'split at 2s; delete right part',
      StudioUiLocale.ja: '2秒で分割；右半分を削除',
      StudioUiLocale.es: 'dividir en 2s; eliminar parte derecha',
      StudioUiLocale.ar: 'قسّم عند 2s؛ احذف الجزء الأيمن',
    };
    final titles = <StudioUiLocale, String>{
      StudioUiLocale.zhHans: '组合剪辑',
      StudioUiLocale.en: 'Combined edit',
      StudioUiLocale.ja: '組み合わせ編集',
      StudioUiLocale.es: 'Edición combinada',
      StudioUiLocale.ar: 'تحرير مركب',
    };
    for (final entry in samples.entries) {
      WorkbenchLocaleStore.shared.selectLocale(entry.key);
      final port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
      final h = Harness(port);
      await mountPage(tester, h);
      await stage(tester, entry.value);
      expect(find.byKey(const Key('agent-multistep-panel')), findsOneWidget, reason: entry.key.name);
      expect(rows(), findsNWidgets(2), reason: '${entry.key.name} ${panelText(tester)}');
      expect(panelText(tester), contains(titles[entry.key]!), reason: entry.key.name);
      expect(enabled(tester, 'agent-multistep-confirm'), isTrue, reason: panelText(tester));
      if (entry.key == StudioUiLocale.ar) {
        final dir = Directionality.of(tester.element(find.byKey(const Key('agent-multistep-panel'))));
        expect(dir, TextDirection.rtl);
      }
    }

    // Locale switch does not mutate draft.
    WorkbenchLocaleStore.shared.selectLocale(StudioUiLocale.en);
    await settle(tester);
    expect(rows(), findsNWidgets(2));
    expect(panelText(tester), contains('Combined edit'));

    for (final size in const [Size(1440, 900), Size(1024, 768), Size(390, 844)]) {
      for (final skin in EditingBaySkinMode.values) {
        final palette = EditingBayPalette.resolve(
          skinMode: skin,
          accentPreset: EditingBayAccentPreset.coral,
        );
        WorkbenchLocaleStore.shared.selectLocale(StudioUiLocale.zhHans);
        final port = MemoryTimelineEditPort(buildFixture(), supportsCompound: true);
        final h = Harness(port);
        await mountPage(
          tester,
          h,
          palette: palette,
          size: size,
          compact: size.width < 600,
        );
        await stage(tester, '在 2秒分割；将左半段不透明度设为 50%');
        expect(tester.takeException(), isNull);
        final container = tester.widget<Container>(
          find.byKey(const Key('agent-multistep-panel')),
        );
        final deco = container.decoration! as BoxDecoration;
        expect(deco.color, Color(palette.surface));
        final btn = find.byKey(const Key('agent-multistep-confirm'));
        final sz = tester.getSize(btn);
        expect(sz.height, greaterThanOrEqualTo(48));
        expect(sz.width, greaterThanOrEqualTo(48));
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(Dialog), findsNothing);
      }
    }
  });
}
