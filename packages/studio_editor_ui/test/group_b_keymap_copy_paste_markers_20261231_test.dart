import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/os_clipboard.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_keymaps.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _linux = DesktopInteractionPlatform.linux;
const _mac = DesktopInteractionPlatform.macOS;
const _entries = <String>[
  'default',
  'defaultStudio',
  'jianyingStyle',
  'premiereStyle',
  'resolveStyle',
];

final class _Clipboard implements StudioOsClipboardAdapter {
  String? text;
  int reads = 0;
  int writes = 0;
  Completer<String?>? pendingRead;

  @override
  Future<String?> readPlainText() async {
    reads++;
    final pending = pendingRead;
    if (pending != null) return pending.future;
    return text;
  }

  @override
  Future<void> writePlainText(String value) async {
    writes++;
    text = value;
  }
}

class _Fixture {
  _Fixture(this.t, this.entry, this.platform) {
    session = DesktopWorkbenchSession(osClipboardAdapter: clip);
    session.bindDraft(draftId: 'draft-keymap-$entry');
    session.commitProfessional(
      const {},
      clips: const [
        WorkbenchClip(
          id: 'clip-a',
          trackId: 'V1',
          label: '镜头 A',
          startUs: 0,
          durationUs: 4000000,
          sourceInUs: 0,
          rate: 1,
          assetId: 'media-a',
          gainDb: -7.5,
          muted: true,
        ),
      ],
      tracks: session.tracks,
      message: 'seed',
    );
    if (entry != 'default') {
      session.commitProfessional({
        ...session.professional.data,
        'keymap': entry,
      });
    }
    session.selectClip('clip-a');
  }

  final WidgetTester t;
  final String entry;
  final DesktopInteractionPlatform platform;
  final _Clipboard clip = _Clipboard();
  late final DesktopWorkbenchSession session;
  bool closed = false;

  LogicalKeyboardKey get primary => usesMetaModifier(platform)
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;

  String get label => '$entry / $platform';

  StudioDesktopShellAppState get shell =>
      t.state<StudioDesktopShellAppState>(find.byType(StudioDesktopShellApp));

  Future<void> mount({Size size = const Size(1600, 1100)}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        session: session,
        initialWidth: size.width,
        initialRoute: StudioDesktopRoute.workbench,
        interactionOverride: platform,
      ),
    );
    await settle();
    await focusShell();
  }

  Future<void> settle() async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
  }

  Future<void> focusShell() async {
    t
        .widget<Focus>(find.byKey(const Key('desktop-shell-focus')))
        .focusNode!
        .requestFocus();
    await settle();
  }

  Future<void> key(
    LogicalKeyboardKey k, {
    List<LogicalKeyboardKey> mods = const [],
  }) async {
    for (final m in mods) {
      await t.sendKeyDownEvent(m);
    }
    await t.sendKeyEvent(k);
    for (final m in mods.reversed) {
      await t.sendKeyUpEvent(m);
    }
    await settle();
  }

  Future<void> copy() => key(LogicalKeyboardKey.keyC, mods: [primary]);
  Future<void> paste() => key(LogicalKeyboardKey.keyV, mods: [primary]);

  Future<void> previous() {
    final p = entry == 'premiereStyle' || entry == 'resolveStyle';
    return key(
      LogicalKeyboardKey.keyM,
      mods: [p ? LogicalKeyboardKey.shiftLeft : LogicalKeyboardKey.altLeft],
    );
  }

  Future<void> next() {
    final mods = switch (entry) {
      'premiereStyle' => [primary, LogicalKeyboardKey.shiftLeft],
      'resolveStyle' => [LogicalKeyboardKey.altLeft],
      _ => [LogicalKeyboardKey.shiftLeft],
    };
    return key(LogicalKeyboardKey.keyM, mods: mods);
  }

  String snapshot() => [
    for (final c in session.clips)
      [c.id, c.trackId, c.startUs, c.durationUs, c.assetId].join('|'),
  ].join(';');

  Future<TestGesture> pressTimeline() async {
    final surface = find.byKey(const Key('pro-timeline-pinch-surface'));
    expect(surface, findsOneWidget);
    await t.ensureVisible(surface);
    final box = t.getRect(surface);
    final g = await t.startGesture(Offset(box.left + 320, box.top + 30));
    await t.pump();
    return g;
  }

  Future<void> close() async {
    if (closed) return;
    closed = true;
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    session.dispose();
  }
}

void main() {
  final fixtures = <_Fixture>[];
  final failures = <String>[];

  void check(bool ok, String why) {
    if (!ok) failures.add(why);
  }

  Future<_Fixture> open(
    WidgetTester t, {
    String entry = 'default',
    DesktopInteractionPlatform platform = _linux,
    Size size = const Size(1600, 1100),
  }) async {
    final f = _Fixture(t, entry, platform);
    fixtures.add(f);
    await f.mount(size: size);
    return f;
  }

  void scenario(String name, Future<void> Function(WidgetTester t) body) {
    testWidgets(name, (t) async {
      fixtures.clear();
      failures.clear();
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      try {
        await body(t);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        for (final f in fixtures) {
          final pending = f.clip.pendingRead;
          if (pending != null && !pending.isCompleted) {
            pending.complete(f.clip.text);
          }
          await f.close();
        }
      }
    });
  }

  void expectNoFailures() {
    expect(List<String>.of(failures), isEmpty, reason: failures.join('\n'));
  }

  scenario('T1 copy selected clips through every entry without editing', (
    t,
  ) async {
    final runs = <(String, DesktopInteractionPlatform)>[
      for (final e in _entries) (e, _linux),
      ('default', _mac),
      ('jianyingStyle', _mac),
    ];
    for (final (entry, platform) in runs) {
      final f = await open(t, entry: entry, platform: platform);
      final s = f.session;
      final l = f.label;
      final before = f.snapshot();
      final version = s.editVersion;

      final wrong = platform == _mac
          ? LogicalKeyboardKey.controlLeft
          : LogicalKeyboardKey.metaLeft;
      await f.key(LogicalKeyboardKey.keyC, mods: [wrong]);
      check(!s.hasClipboard && f.clip.writes == 0, '$l wrong modifier');
      for (final extra in [
        [f.primary, LogicalKeyboardKey.shiftLeft],
        [f.primary, LogicalKeyboardKey.altLeft],
        [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.metaLeft],
      ]) {
        await f.key(LogicalKeyboardKey.keyC, mods: extra);
      }
      check(f.clip.writes == 0, '$l extra modifiers copied');

      await t.sendKeyDownEvent(f.primary);
      await t.sendKeyDownEvent(LogicalKeyboardKey.keyC);
      await f.settle();
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.keyC);
      await f.settle();
      await t.sendKeyUpEvent(LogicalKeyboardKey.keyC);
      await t.sendKeyUpEvent(f.primary);
      await f.settle();

      final writes = f.clip.writes;
      final message = s.editMessage;
      check(s.hasClipboard, '$l hasClipboard');
      check(writes == 1, '$l writes=$writes');
      check(
        (f.clip.text ?? '').contains('studio.clip.v1'),
        '$l payload format; message=$message',
      );
      final envelope = StudioOsClipboardEnvelope.tryDecode(f.clip.text ?? '');
      check(
        envelope?.projectId == s.professional.nleDocument.projectId &&
            envelope?.clipIds.join(',') == 'clip-a',
        '$l envelope',
      );
      check(
        f.snapshot() == before && s.editVersion == version,
        '$l copy changed project',
      );

      final saved = f.clip.text;
      s.clearSelection();
      await f.copy();
      final empty = s.editMessage;
      check(empty == '未选中可复制的片段', '$l empty selection message=$empty');
      check(
        f.clip.text == saved && f.clip.writes == writes,
        '$l empty selection changed clipboard',
      );
      await f.close();
    }
    expectNoFailures();
  });

  scenario('T2 paste at playhead is one undo step and failures write nothing', (
    t,
  ) async {
    for (final entry in _entries) {
      final f = await open(
        t,
        entry: entry,
        platform: entry == 'jianyingStyle' ? _mac : _linux,
      );
      final s = f.session;
      final l = f.label;
      final original = f.snapshot();
      await f.copy();
      s.scrubTo(10000000);
      await f.settle();

      await f.key(
        LogicalKeyboardKey.keyV,
        mods: [f.primary, LogicalKeyboardKey.shiftLeft],
      );
      check(f.snapshot() == original, '$l shift paste changed clips');

      await f.paste();
      final added = s.clips.where((c) => c.id != 'clip-a').toList();
      final count = added.length;
      final msg = s.editMessage;
      check(count == 1, '$l pasted count=$count message=$msg');
      if (count == 1) {
        final pasted = added.single;
        final start = pasted.startUs;
        check(start == 10000000, '$l start=$start');
        check(pasted.assetId == 'media-a', '$l asset');
        check(pasted.gainDb == -7.5 && pasted.muted, '$l audio');
      }
      final after = f.snapshot();
      await f.key(LogicalKeyboardKey.keyZ, mods: [f.primary]);
      check(
        count == 1 && f.snapshot() == original,
        '$l undo did not remove the paste',
      );
      await f.key(
        LogicalKeyboardKey.keyZ,
        mods: [f.primary, LogicalKeyboardKey.shiftLeft],
      );
      check(
        count == 1 && f.snapshot() == after,
        '$l redo did not restore the paste',
      );

      s.scrubTo(1000000);
      var state = f.snapshot();
      var version = s.editVersion;
      var undo = s.canUndo;
      var redo = s.canRedo;
      await f.paste();
      check(
        f.snapshot() == state &&
            s.editVersion == version &&
            s.canUndo == undo &&
            s.canRedo == redo,
        '$l overlap changed project',
      );

      s.scrubTo(20000000);
      state = f.snapshot();
      version = s.editVersion;
      undo = s.canUndo;
      redo = s.canRedo;
      f.clip.text = '';
      await f.paste();
      final invalid = s.editMessage;
      check(
        (invalid ?? '').contains('OS_CLIPBOARD_PAYLOAD_INVALID'),
        '$l empty paste message=$invalid',
      );
      check(
        f.snapshot() == state &&
            s.editVersion == version &&
            s.canUndo == undo &&
            s.canRedo == redo,
        '$l empty paste changed project',
      );

      f.clip.text = const StudioOsClipboardEnvelope(
        projectId: 'other-project-id',
        schemaVersion: StudioOsClipboardEnvelope.supportedSchemaVersion,
        clipIds: ['clip-a'],
        payloadHash: 'hash-other',
      ).encode();
      await f.paste();
      final cross = s.editMessage;
      check(
        (cross ?? '').contains('CROSS_PROJECT_CLIPBOARD_UNSUPPORTED'),
        '$l cross-project message=$cross',
      );
      check(
        f.snapshot() == state &&
            s.editVersion == version &&
            s.canUndo == undo &&
            s.canRedo == redo,
        '$l cross-project changed project',
      );
      await f.close();
    }
    expectNoFailures();
  });

  scenario('T3 title text field keeps its own copy and paste', (t) async {
    String? textClipboard;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        textClipboard = (call.arguments as Map)['text'] as String?;
        return null;
      }
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': textClipboard};
      }
      if (call.method == 'Clipboard.hasStrings') {
        return <String, dynamic>{'value': (textClipboard ?? '').isNotEmpty};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    for (final (entry, platform) in <(String, DesktopInteractionPlatform)>[
      ('default', _linux),
      ('jianyingStyle', _linux),
      ('default', _mac),
      ('jianyingStyle', _mac),
    ]) {
      debugDefaultTargetPlatformOverride = platform == _mac
          ? TargetPlatform.macOS
          : TargetPlatform.linux;
      final f = await open(t, entry: entry, platform: platform);
      final s = f.session;
      final l = f.label;
      s.markers = [1000000, 3000000];
      await s.copySelectedClipsToOsClipboard();
      final title = find.byKey(const Key('workbench-title'));
      await t.ensureVisible(title);
      await t.tap(title);
      await f.settle();
      final field = find.byKey(const Key('workbench-title-field'));
      expect(field, findsOneWidget);
      await t.tap(field);
      await f.settle();
      final controller = t.widget<TextField>(field).controller!;
      controller.value = const TextEditingValue(
        text: '标题文字',
        selection: TextSelection(baseOffset: 0, extentOffset: 4),
      );
      await f.settle();
      expect(isTextEditingFocus(), isTrue, reason: l);

      final reads = f.clip.reads;
      final writes = f.clip.writes;
      final clips = f.snapshot();
      final playhead = s.playheadUs;
      final markers = List<int>.of(s.markers);

      textClipboard = null;
      await f.copy();
      expect(textClipboard, '标题文字', reason: l);
      textClipboard = '另一段文字';
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.length,
      );
      await f.settle();
      await f.paste();
      expect(controller.text, '另一段文字', reason: l);
      await f.key(
        LogicalKeyboardKey.keyM,
        mods: [LogicalKeyboardKey.shiftLeft],
      );
      await f.key(LogicalKeyboardKey.keyM, mods: [LogicalKeyboardKey.altLeft]);

      expect(f.clip.reads, reads, reason: l);
      expect(f.clip.writes, writes, reason: l);
      expect(f.snapshot(), clips, reason: l);
      expect(s.playheadUs, playhead, reason: l);
      expect(s.markers, markers, reason: l);

      await f.focusShell();
      expect(isTextEditingFocus(), isFalse, reason: l);
      s.selectClip('clip-a');
      await f.copy();
      expect(f.clip.writes, writes + 1, reason: '$l back to shell');
      expect(f.snapshot(), clips, reason: l);
      await f.close();
    }
  });

  scenario('T4 timeline gestures block keyboard clipboard and marker actions', (
    t,
  ) async {
    for (final entry in ['default', 'jianyingStyle']) {
      final f = await open(t, entry: entry);
      final s = f.session;
      final l = f.label;
      s.markers = [1000000, 3000000];
      await s.copySelectedClipsToOsClipboard();
      final saved = f.clip.text;
      expect(saved, isNotNull);
      s.scrubTo(2000000);
      await f.settle();

      final g = await f.pressTimeline();
      final reads = f.clip.reads;
      final writes = f.clip.writes;
      final clips = f.snapshot();
      final playhead = s.playheadUs;

      await f.paste();
      final pasteError = s.osClipboardErrorCode;
      check(
        pasteError == 'GESTURE_IN_PROGRESS',
        '$l gesture paste=$pasteError',
      );
      await f.copy();
      final copyError = s.osClipboardErrorCode;
      check(copyError == 'GESTURE_IN_PROGRESS', '$l gesture copy=$copyError');
      check(f.clip.reads == reads, '$l gesture read clipboard');
      check(f.clip.writes == writes, '$l gesture wrote clipboard');
      await f.next();
      final markerMessage = s.editMessage;
      check(
        s.playheadUs == playhead &&
            (markerMessage ?? '').contains('GESTURE_IN_PROGRESS'),
        '$l gesture next marker message=$markerMessage',
      );
      await f.previous();
      check(s.playheadUs == playhead, '$l gesture previous marker');
      check(f.snapshot() == clips, '$l gesture changed clips');
      await g.up();
      await f.settle();
      expect(f.clip.text, saved);
      await f.focusShell();

      s.scrubTo(s.timelineDurationUs);
      await f.settle();
      await f.paste();
      final afterRelease = s.clips.length;
      final releaseMessage = s.editMessage;
      check(
        afterRelease == 2,
        '$l retry paste count=$afterRelease message=$releaseMessage',
      );

      // A gesture that starts while the clipboard read is pending also wins.
      s.scrubTo(s.timelineDurationUs);
      await f.settle();
      final beforePending = f.snapshot();
      final pending = Completer<String?>();
      f.clip.pendingRead = pending;
      await f.paste();
      final g2 = await f.pressTimeline();
      pending.complete(saved);
      await f.settle();
      f.clip.pendingRead = null;
      final pendingError = s.osClipboardErrorCode;
      check(
        f.snapshot() == beforePending && pendingError == 'GESTURE_IN_PROGRESS',
        '$l pending gesture paste error=$pendingError',
      );

      await g2.up();
      await f.settle();

      // Unmount the shell and make sure the session keeps no gesture state.
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
      expect(find.byType(ProTimelineEditor), findsNothing);
      expect(t.takeException(), isNull);
      check(!s.isTimelineGestureActive, '$l gesture remained after unmount');

      await f.mount();
      s.scrubTo(s.timelineDurationUs);
      await f.settle();
      final beforeFinal = s.clips.length;
      await f.paste();
      check(s.clips.length == beforeFinal + 1, '$l paste after remount');
      await f.close();
    }
    expectNoFailures();
  });

  scenario('T5 marker navigation follows each preset and keeps redo history', (
    t,
  ) async {
    for (final entry in _entries) {
      final f = await open(
        t,
        entry: entry,
        platform: entry == 'premiereStyle' ? _mac : _linux,
      );
      final s = f.session;
      final l = f.label;
      // toggleSnapping does not push undo, so undoing it would remove the preset.
      // Add and remove a marker instead, leaving redo without changing the keymap.
      s.scrubTo(500000);
      s.toggleMarker();
      s.undo();
      expect(s.canRedo, isTrue, reason: l);
      expect(
        s.professional.data['keymap'],
        entry == 'default' ? isNull : entry,
        reason: l,
      );
      s.markers = [3000000, 1000000, 2000000, 2000000];
      s.scrubTo(0);
      await f.settle();
      final version = s.editVersion;
      final undo = s.canUndo;

      for (final expected in [1000000, 2000000, 3000000]) {
        await f.next();
        final actual = s.playheadUs;
        check(actual == expected, '$l next expected=$expected actual=$actual');
      }
      await f.next();
      final endMessage = s.editMessage;
      check(s.playheadUs == 3000000, '$l end did not stay');
      check(endMessage == '没有下一个标记', '$l end message=$endMessage');

      for (final expected in [2000000, 1000000]) {
        await f.previous();
        final actual = s.playheadUs;
        check(
          actual == expected,
          '$l previous expected=$expected actual=$actual',
        );
      }
      await f.previous();
      final startMessage = s.editMessage;
      check(s.playheadUs == 1000000, '$l start did not stay');
      check(startMessage == '没有上一个标记', '$l start message=$startMessage');

      check(
        s.markers.join(',') == '3000000,1000000,2000000,2000000',
        '$l marker list changed',
      );

      s.markers = [-1, 1000000, 99000000];
      await f.next();
      check(
        s.playheadUs == 1000000 && s.editMessage == '标记位于当前时间线范围之外，未跳转',
        '$l out-of-range marker',
      );
      await f.previous();
      check(
        s.playheadUs == 1000000 && s.editMessage == '标记位于当前时间线范围之外，未跳转',
        '$l negative marker',
      );

      s.markers = [];
      s.scrubTo(1000000);
      s.isPlaying = true;
      await f.next();
      // Playback keeps advancing; a failed jump must not pause or seek.
      check(
        s.playheadUs >= 1000000 &&
            s.playheadUs < 1100000 &&
            s.isPlaying &&
            (s.editMessage ?? '').contains('当前时间线没有标记'),
        '$l empty markers next head=${s.playheadUs} playing=${s.isPlaying} msg=${s.editMessage}',
      );
      await f.previous();
      check(
        (s.editMessage ?? '').contains('当前时间线没有标记'),
        '$l empty markers previous',
      );

      s.markers = [1000000, 3000000];
      await f.next();
      check(s.playheadUs == 3000000 && !s.isPlaying, '$l playing navigation');
      s.isPlaying = false;
      check(s.editVersion == version, '$l editVersion changed');
      check(s.canRedo && s.canUndo == undo, '$l history changed');

      if (entry == 'default') {
        s.scrubTo(500000);
        await f.key(
          LogicalKeyboardKey.keyM,
          mods: [LogicalKeyboardKey.altLeft, LogicalKeyboardKey.shiftLeft],
        );
        check(
          s.markers.join(',') == '1000000,3000000' && s.playheadUs == 500000,
          '$l alt+shift+m changed state',
        );
        await f.key(LogicalKeyboardKey.keyM);
        check(s.markers.contains(500000), '$l bare M did not add marker');
        await f.key(LogicalKeyboardKey.keyM);
        check(!s.markers.contains(500000), '$l bare M did not remove marker');
      }
      await f.close();
    }
    expectNoFailures();
  });

  scenario('T6 panel labels, custom bindings, exclusions and route scope', (
    t,
  ) async {
    for (final size in const [Size(390, 844), Size(1280, 800)]) {
      final f = await open(t, entry: 'defaultStudio', size: size);
      final s = f.session;
      final l = '$size';
      expect(t.takeException(), isNull, reason: l);

      await f.copy();
      check(f.clip.writes == 1, '$l initial copy');

      final c = s.professional;
      final rebound = setProfessionalKeyBinding(
        c,
        _linux,
        actionId: 'copy',
        key: 'P',
        replace: true,
      );
      expect(rebound.ok, isTrue, reason: rebound.error);
      var writes = f.clip.writes;
      s.selectClip('clip-a');
      await f.copy();
      check(f.clip.writes == writes, '$l old copy key still active');
      await f.key(LogicalKeyboardKey.keyP);
      check(f.clip.writes == writes + 1, '$l rebound key did not copy');

      clearProfessionalKeyBinding(c, _linux, actionId: 'copy');
      writes = f.clip.writes;
      await f.copy();
      await f.key(LogicalKeyboardKey.keyP);
      check(f.clip.writes == writes, '$l cleared copy still active');
      restoreProfessionalKeyBinding(c, _linux, actionId: 'copy');

      s.commitProfessional({...c.data, 'keymap': 'premiereStyle'});
      s.markers = [1000000, 3000000];
      s.scrubTo(2000000);
      await f.key(LogicalKeyboardKey.keyM, mods: [LogicalKeyboardKey.altLeft]);
      check(s.playheadUs == 2000000, '$l premiere Alt+M moved playhead');

      final excluded = <String, List<LogicalKeyboardKey>>{
        'defaultStudio': [LogicalKeyboardKey.comma, LogicalKeyboardKey.period],
        'jianyingStyle': [LogicalKeyboardKey.keyN, LogicalKeyboardKey.keyB],
        'premiereStyle': [LogicalKeyboardKey.comma, LogicalKeyboardKey.period],
        'resolveStyle': [LogicalKeyboardKey.f9, LogicalKeyboardKey.f10],
      };
      for (final e in excluded.entries) {
        s.commitProfessional({...c.data, 'keymap': e.key});
        for (final k in e.value) {
          s.selectClip('clip-a');
          final before = f.snapshot();
          s.editMessage = null;
          await f.key(k);
          final message = s.editMessage;
          final name = e.key;
          final keyLabel = k.keyLabel;
          check(
            f.snapshot() == before && (message ?? '').contains('尚未接入执行器'),
            '$l $name $keyLabel message=$message',
          );
        }
      }

      for (final preset in ['defaultStudio', 'none']) {
        if (preset == 'none') {
          final data = Map<String, dynamic>.of(c.data)..remove('keymap');
          s.commitProfessional(data);
        } else {
          s.commitProfessional({...c.data, 'keymap': preset});
        }
        for (final route in [
          StudioDesktopRoute.hub,
          StudioDesktopRoute.agent,
        ]) {
          f.shell.route = route;
          s.selectClip('clip-a');
          writes = f.clip.writes;
          await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          final result = f.shell.dispatchKeyForTest(
            const KeyDownEvent(
              physicalKey: PhysicalKeyboardKey.keyC,
              logicalKey: LogicalKeyboardKey.keyC,
              timeStamp: Duration.zero,
            ),
          );
          await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          f.shell.route = StudioDesktopRoute.workbench;
          await f.settle();
          check(
            f.clip.writes == writes && result == KeyEventResult.ignored,
            '$l $preset $route copied or consumed key: $result',
          );
          f.shell.route = StudioDesktopRoute.workbench;
        }
      }
      expect(t.takeException(), isNull, reason: l);

      s.commitProfessional({...c.data, 'keymap': 'defaultStudio'});
      await t.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfessionalKeymapsInlinePanel(
                controller: c,
                platform: _linux,
              ),
            ),
          ),
        ),
      );
      await f.settle();
      expect(t.takeException(), isNull, reason: l);
      for (final action in [
        'copy',
        'paste',
        'gotoPrevMarker',
        'gotoNextMarker',
      ]) {
        final rows = find.byWidgetPredicate((w) {
          final k = w.key;
          return k is ValueKey<String> &&
              k.value.startsWith('pro-keymap-row-$action-');
        });
        expect(rows, findsWidgets, reason: '$l $action');
        check(
          find
              .descendant(of: rows, matching: find.text('未接入执行器'))
              .evaluate()
              .isEmpty,
          '$l $action still unconnected',
        );
      }
      for (final action in ['insertEdit', 'overwriteEdit']) {
        final row = find.byKey(Key('pro-keymap-row-$action-global'));
        expect(row, findsOneWidget, reason: '$l $action');
        check(
          find
              .descendant(of: row, matching: find.text('未接入执行器'))
              .evaluate()
              .isNotEmpty,
          '$l $action lost unconnected label',
        );
      }
      await f.close();
    }
    expectNoFailures();
  });
}
