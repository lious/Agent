import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/professional_keymaps.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

const linux = DesktopInteractionPlatform.linux;
const mac = DesktopInteractionPlatform.macOS;
const windows = DesktopInteractionPlatform.windows;

final _physical = <LogicalKeyboardKey, PhysicalKeyboardKey>{
  LogicalKeyboardKey.space: PhysicalKeyboardKey.space,
  LogicalKeyboardKey.keyP: PhysicalKeyboardKey.keyP,
  LogicalKeyboardKey.keyQ: PhysicalKeyboardKey.keyQ,
  LogicalKeyboardKey.keyK: PhysicalKeyboardKey.keyK,
  LogicalKeyboardKey.keyB: PhysicalKeyboardKey.keyB,
  LogicalKeyboardKey.keyC: PhysicalKeyboardKey.keyC,
  LogicalKeyboardKey.keyS: PhysicalKeyboardKey.keyS,
  LogicalKeyboardKey.arrowLeft: PhysicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.backspace: PhysicalKeyboardKey.backspace,
  LogicalKeyboardKey.delete: PhysicalKeyboardKey.delete,
};

KeyDownEvent down(LogicalKeyboardKey key) => KeyDownEvent(
  physicalKey: _physical[key] ?? PhysicalKeyboardKey.keyA,
  logicalKey: key,
  timeStamp: Duration.zero,
);

Future<void> releaseAll(WidgetTester t) async {
  for (final k in [
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.altLeft,
  ]) {
    if (HardwareKeyboard.instance.logicalKeysPressed.contains(k)) {
      await t.sendKeyUpEvent(k);
    }
  }
}

/// Resolves [key] with optional modifiers held.
Future<ProfessionalKeyResolution> resolve(
  WidgetTester t,
  ProfessionalWorkbenchController c,
  LogicalKeyboardKey key,
  DesktopInteractionPlatform platform, {
  bool ctrl = false,
  bool meta = false,
  bool shift = false,
  bool text = false,
}) async {
  await releaseAll(t);
  if (ctrl) await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (meta) await t.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
  if (shift) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  final r = resolveProfessionalKey(
    c,
    down(key),
    platform,
    textFieldFocused: text,
  );
  await releaseAll(t);
  return r;
}

Future<ProfessionalKeyOutcome> outcome(
  WidgetTester t,
  ProfessionalWorkbenchController c,
  LogicalKeyboardKey key,
  DesktopInteractionPlatform platform, {
  bool ctrl = false,
  bool meta = false,
  bool shift = false,
  bool text = false,
}) async => (await resolve(
  t,
  c,
  key,
  platform,
  ctrl: ctrl,
  meta: meta,
  shift: shift,
  text: text,
)).outcome;

Future<String?> action(
  WidgetTester t,
  ProfessionalWorkbenchController c,
  LogicalKeyboardKey key,
  DesktopInteractionPlatform platform, {
  bool ctrl = false,
  bool meta = false,
}) async {
  final r = await resolve(t, c, key, platform, ctrl: ctrl, meta: meta);
  return r.outcome == ProfessionalKeyOutcome.action ? r.actionId : null;
}

List<String> suppressed(ProfessionalWorkbenchController c) =>
    professionalSuppressedChords(c);

Future<void> pumpShell(
  WidgetTester t,
  DesktopWorkbenchSession s, {
  DesktopInteractionPlatform platform = linux,
  Size size = const Size(1600, 1100),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      session: s,
      initialWidth: size.width,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: platform,
    ),
  );
  await t.pumpAndSettle();
}

Future<void> pumpPanel(
  WidgetTester t,
  ProfessionalWorkbenchController c, {
  DesktopInteractionPlatform platform = linux,
  double width = 800,
}) async {
  t.view.physicalSize = Size(width, 4000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: width,
            child: ProfessionalKeymapsInlinePanel(
              controller: c,
              platform: platform,
            ),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f.first);
  await t.tap(f.first);
  await t.pumpAndSettle();
}

Future<void> chooseDropdown(
  WidgetTester t,
  String dropdownKey,
  String item,
) async {
  await tapKey(t, dropdownKey);
  await t.tap(find.text(item).last);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'T1 legacy projects keep old behaviour; damaged overrides ignored',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      expect(c.data['keymap'], isNull);
      final legacy = selectedProfessionalKeymap(c, KeymapPlatform.linux);
      final expected = const KeymapPresetCatalog().builtIn(
        'defaultStudio',
        platform: KeymapPlatform.linux,
      );
      expect(legacy.bindings, expected.bindings);
      expect(
        await outcome(t, c, LogicalKeyboardKey.space, linux),
        ProfessionalKeyOutcome.miss,
        reason: 'default project does not take over',
      );

      s.commitProfessional({...c.data, 'keymap': 'premiereStyle'});
      expect(
        selectedProfessionalKeymap(c, KeymapPlatform.linux).id,
        'premiereStyle',
      );
      expect(await action(t, c, LogicalKeyboardKey.space, linux), 'playPause');

      s.commitProfessional({
        ...c.data,
        'keymapOverrides': [
          'garbage',
          {
            'op': 'set',
            'actionId': 'playPause',
            'key': 'P',
            'modifiers': ['hyper'],
          },
          {'op': 'set', 'actionId': 'addMarker'},
          {
            'op': 'set',
            'actionId': 'markIn',
            'key': 'Y',
            'modifiers': ['shift'],
          },
        ],
      });
      expect(ignoredProfessionalKeymapOverrides(c), 3);
      expect(await action(t, c, LogicalKeyboardKey.space, linux), 'playPause');
      expect(await action(t, c, LogicalKeyboardKey.keyP, linux), isNull);
      await pumpPanel(t, c);
      expect(find.byKey(const Key('pro-keymap-ignored')), findsOneWidget);
    },
  );

  testWidgets(
    'T2 custom rebind works with primary on mac and linux; undo/redo',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      final r = setProfessionalKeyBinding(
        c,
        linux,
        actionId: 'splitEdit',
        key: 'B',
        modifiers: {KeyModifier.primary},
      );
      expect(r.ok, isTrue, reason: r.error);
      expect(
        await action(t, c, LogicalKeyboardKey.keyB, mac, meta: true),
        'splitEdit',
      );
      expect(
        await action(t, c, LogicalKeyboardKey.keyB, linux, ctrl: true),
        'splitEdit',
      );
      expect(
        await action(t, c, LogicalKeyboardKey.keyB, windows, ctrl: true),
        'splitEdit',
      );
      expect(
        await action(t, c, LogicalKeyboardKey.keyK, linux, ctrl: true),
        isNot('splitEdit'),
      );
      s.undo();
      expect(c.data['keymapOverrides'], isNull);
      expect(
        await outcome(t, c, LogicalKeyboardKey.keyB, linux, ctrl: true),
        ProfessionalKeyOutcome.miss,
      );
      s.redo();
      expect(
        await action(t, c, LogicalKeyboardKey.keyB, linux, ctrl: true),
        'splitEdit',
      );
    },
  );

  testWidgets('T3 conflict prompt, replace in one step, runtime conflict', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    await pumpPanel(t, c);
    // playPause is Space; bind addMarker to Space -> conflict.
    await tapKey(t, 'pro-keymap-edit-addMarker');
    await chooseDropdown(t, 'pro-keymap-key-select', 'Space');
    await tapKey(t, 'pro-keymap-apply');
    expect(find.byKey(const Key('pro-keymap-edit-conflict')), findsOneWidget);
    expect(c.data['keymapOverrides'], isNull);
    await tapKey(t, 'pro-keymap-conflict-replace');
    final overrides = (c.data['keymapOverrides'] as List).cast<Map>();
    expect(
      overrides.any((o) => o['op'] == 'remove' && o['actionId'] == 'playPause'),
      isTrue,
    );
    expect(await action(t, c, LogicalKeyboardKey.space, linux), 'addMarker');
    // Replacing was the first takeover, so one undo returns to the default
    // project where the professional scheme does not take over (see T13).
    s.undo();
    expect(c.data['keymapOverrides'], isNull);
    expect(professionalKeymapTakesOver(c.data), isFalse);
    expect(
      selectedProfessionalKeymap(
        c,
        KeymapPlatform.linux,
      ).bindingFor('addMarker')!.key.toLowerCase(),
      'm',
    );
    expect(
      selectedProfessionalKeymap(
        c,
        KeymapPlatform.linux,
      ).bindingFor('playPause')!.key,
      'Space',
    );

    // Unresolved conflict from imported data.
    final s2 = DesktopWorkbenchSession();
    addTearDown(s2.dispose);
    final imported = importProfessionalKeymapJson(s2.professional, linux, '''
{"schema":"studio.keymap.v1","id":"mine","name":"Mine","platform":"linux",
 "bindings":[
  {"actionId":"playPause","key":"P","modifiers":[],"context":"global"},
  {"actionId":"addMarker","key":"p","modifiers":[],"context":"global"}]}
''');
    expect(imported.ok, isTrue, reason: imported.errors.join());
    final conflict = await resolve(
      t,
      s2.professional,
      LogicalKeyboardKey.keyP,
      linux,
    );
    expect(conflict.outcome, ProfessionalKeyOutcome.conflict);
    await pumpShell(t, s2);
    final state = t.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    final wasPlaying = s2.isPlaying;
    expect(
      state.dispatchKeyForTest(down(LogicalKeyboardKey.keyP)),
      KeyEventResult.handled,
    );
    expect(s2.isPlaying, wasPlaying);
    expect(s2.editMessage, contains('快捷键冲突'));
  });

  testWidgets('T4 reserved keys are rejected and binding unchanged', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    final before = selectedProfessionalKeymap(c, KeymapPlatform.linux).bindings;
    for (final key in ['Q', 'W']) {
      final r = setProfessionalKeyBinding(
        c,
        mac,
        actionId: 'playPause',
        key: key,
        modifiers: {KeyModifier.primary},
      );
      expect(r.ok, isFalse);
      expect(r.error, contains('保留键'));
    }
    for (final attempt in [
      ('W', {KeyModifier.primary}),
      ('F4', {KeyModifier.alt}),
      ('Tab', <KeyModifier>{}),
      ('F12', <KeyModifier>{}),
    ]) {
      final r = setProfessionalKeyBinding(
        c,
        linux,
        actionId: 'playPause',
        key: attempt.$1,
        modifiers: attempt.$2,
      );
      expect(r.ok, isFalse, reason: attempt.$1);
    }
    expect(c.data['keymapOverrides'], isNull);
    expect(c.data['keymap'], isNull);
    expect(
      selectedProfessionalKeymap(c, KeymapPlatform.linux).bindings,
      before,
    );
  });

  testWidgets('T5 text field focus blocks custom and preset shortcuts', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    s.commitProfessional({...c.data, 'keymap': 'defaultStudio'});
    expect(
      professionalKeyAction(
        c,
        down(LogicalKeyboardKey.space),
        linux,
        textFieldFocused: true,
      ),
      isNull,
    );
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    expect(
      professionalKeyAction(
        c,
        down(LogicalKeyboardKey.keyP),
        linux,
        textFieldFocused: true,
      ),
      isNull,
    );
    expect(await action(t, c, LogicalKeyboardKey.keyP, linux), 'playPause');
  });

  testWidgets('T6 export/import round trip, undo, invalid documents rejected', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    final exported = exportProfessionalKeymapJson(c, linux);
    expect(exported, contains('"P"'));
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'Y');
    final r = importProfessionalKeymapJson(c, linux, exported);
    expect(r.ok, isTrue, reason: r.errors.join());
    expect(await action(t, c, LogicalKeyboardKey.keyP, linux), 'playPause');
    s.undo();
    expect(await action(t, c, LogicalKeyboardKey.keyY, linux), 'playPause');

    final snapshot = c.data.toString();
    expect(importProfessionalKeymapJson(c, linux, '{not json').ok, isFalse);
    expect(
      importProfessionalKeymapJson(
        c,
        linux,
        '{"schema":"studio.keymap.v1","bindings":[{"actionId":"playPause","key":"P","modifiers":["hyper"]}]}',
      ).ok,
      isFalse,
    );
    final reserved = importProfessionalKeymapJson(
      c,
      linux,
      '{"schema":"studio.keymap.v1","bindings":[{"actionId":"playPause","key":"W","modifiers":["primary"]}]}',
    );
    expect(reserved.ok, isFalse);
    expect(reserved.errors.join(), contains('保留键'));
    expect(c.data.toString(), snapshot);
  });

  testWidgets('T7 preset switch, reset all, unconnected action label', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    selectProfessionalKeymapPreset(c, linux, 'resolveStyle');
    expect(c.data['keymap'], 'resolveStyle');
    expect(c.data['keymapOverrides'] ?? [], isEmpty);
    s.undo();
    expect(await action(t, c, LogicalKeyboardKey.keyP, linux), 'playPause');
    resetAllProfessionalKeyBindings(c, linux);
    expect(c.data['keymapOverrides'] ?? [], isEmpty);
    expect(await action(t, c, LogicalKeyboardKey.space, linux), 'playPause');

    await pumpPanel(t, c);
    expect(professionalActionConnected('copy'), isTrue);
    expect(professionalActionConnected('paste'), isTrue);
    expect(professionalActionConnected('gotoPrevMarker'), isTrue);
    expect(professionalActionConnected('gotoNextMarker'), isTrue);
    expect(professionalActionConnected('insertEdit'), isFalse);
    expect(professionalActionConnected('overwriteEdit'), isFalse);
    expect(professionalActionConnected('playPause'), isTrue);
    expect(find.text('未接入执行器'), findsWidgets);
    for (final action in ['insertEdit', 'overwriteEdit']) {
      final row = find.byKey(Key('pro-keymap-row-$action-global'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('未接入执行器')),
        findsOneWidget,
      );
    }
    for (final action in ['copy', 'paste', 'gotoPrevMarker', 'gotoNextMarker']) {
      final rows = find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> &&
            key.value.startsWith('pro-keymap-row-$action-');
      });
      expect(rows, findsWidgets);
      expect(
        find.descendant(of: rows, matching: find.text('未接入执行器')),
        findsNothing,
      );
    }
    await pumpShell(t, s);
    final state = t.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    state.dispatchKeyForTest(down(LogicalKeyboardKey.keyP));
    // P is suppressed after reset? It was bound then reset; stays suppressed.
    s.professional.data;
  });

  testWidgets('T8 narrow 390px panel has no overflow and 48px buttons', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpPanel(t, s.professional, width: 390);
    expect(t.takeException(), isNull);
    await tapKey(t, 'pro-keymap-edit-playPause');
    expect(t.takeException(), isNull);
    await chooseDropdown(t, 'pro-keymap-key-select', 'P');
    await tapKey(t, 'pro-keymap-apply');
    expect(t.takeException(), isNull);
    expect(
      await action(t, s.professional, LogicalKeyboardKey.keyP, linux),
      'playPause',
    );
    for (final key in [
      'pro-keymap-edit-playPause',
      'pro-keymap-restore-playPause',
      'pro-keymap-reset-all',
    ]) {
      final size = t.getSize(find.byKey(Key(key)).first);
      expect(size.height, greaterThanOrEqualTo(48), reason: key);
    }
    for (final path in [
      'packages/studio_editor_ui/lib/professional_keymaps.dart',
      'packages/studio_editor_ui/lib/studio_desktop_shell_app.dart',
    ]) {
      expect(
        File(path).readAsStringSync().contains("import 'dart:io'"),
        isFalse,
      );
    }
  });

  testWidgets('T9 rebinding playPause away from Space suppresses Space', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    expect(await action(t, c, LogicalKeyboardKey.keyP, linux), 'playPause');
    expect(
      await outcome(t, c, LogicalKeyboardKey.space, linux),
      ProfessionalKeyOutcome.suppressed,
    );
    await pumpShell(t, s);
    final state = t.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    final before = s.isPlaying;
    state.dispatchKeyForTest(down(LogicalKeyboardKey.space));
    expect(s.isPlaying, before, reason: 'Space must not fall back to router');

    clearProfessionalKeyBinding(c, linux, actionId: 'playPause');
    expect(
      await outcome(t, c, LogicalKeyboardKey.space, linux),
      ProfessionalKeyOutcome.suppressed,
    );
    final before2 = s.isPlaying;
    state.dispatchKeyForTest(down(LogicalKeyboardKey.space));
    expect(s.isPlaying, before2);
  });

  testWidgets('T10 keys never occupied still fall back to the router', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    expect(
      await outcome(t, c, LogicalKeyboardKey.arrowRight, linux),
      ProfessionalKeyOutcome.miss,
    );
    await pumpShell(t, s);
    final state = t.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    final head = s.playheadUs;
    state.dispatchKeyForTest(down(LogicalKeyboardKey.arrowRight));
    expect(s.playheadUs, isNot(head));
  });

  testWidgets('T11 conflict across contexts is reported', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    // razor lives in context timeline and is bound to C in defaultStudio.
    final r = setProfessionalKeyBinding(
      c,
      linux,
      actionId: 'addMarker',
      key: 'C',
    );
    expect(r.needsReplace, isTrue);
    expect(r.conflicts.map((b) => b.actionId), contains('razor'));
    final imported = importProfessionalKeymapJson(c, linux, '''
{"schema":"studio.keymap.v1","id":"x","bindings":[
 {"actionId":"razor","key":"C","modifiers":[],"context":"timeline"},
 {"actionId":"addMarker","key":"c","modifiers":[],"context":"global"}]}
''');
    expect(imported.ok, isTrue);
    final conflicts = professionalKeymapConflicts(
      selectedProfessionalKeymap(c, KeymapPlatform.linux),
      KeymapPlatform.linux,
    );
    expect(conflicts, hasLength(1));
    await pumpPanel(t, c);
    expect(find.text('冲突检测：1'), findsOneWidget);
    final res = await resolve(t, c, LogicalKeyboardKey.keyC, linux);
    expect(res.outcome, ProfessionalKeyOutcome.conflict);
    expect(res.actions, containsAll(['razor', 'addMarker']));
  });

  testWidgets('T12 named keys use canonical names', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    s.commitProfessional({...c.data, 'keymap': 'defaultStudio'});
    expect(await action(t, c, LogicalKeyboardKey.space, linux), 'playPause');
    expect(await action(t, c, LogicalKeyboardKey.delete, linux), 'delete');
    expect(await action(t, c, LogicalKeyboardKey.backspace, linux), isNull);
    final r = setProfessionalKeyBinding(
      c,
      linux,
      actionId: 'addMarker',
      key: 'ArrowLeft',
    );
    expect(r.ok, isTrue, reason: r.error);
    final stored = (c.data['keymapOverrides'] as List).cast<Map>().firstWhere(
      (o) => o['actionId'] == 'addMarker',
    );
    expect(stored['key'], 'ArrowLeft');
    expect(
      await action(t, c, LogicalKeyboardKey.arrowLeft, linux),
      'addMarker',
    );
    expect(canonicalKeyForLogical(LogicalKeyboardKey.arrowLeft), 'ArrowLeft');
    expect(canonicalKeyForLogical(LogicalKeyboardKey.space), 'Space');
  });

  testWidgets('T13 first rebind takes over; undo returns to router path', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    expect(professionalKeymapTakesOver(c.data), isFalse);
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    expect(c.data['keymap'], 'defaultStudio');
    expect(professionalKeymapTakesOver(c.data), isTrue);
    s.undo();
    expect(professionalKeymapTakesOver(c.data), isFalse);
    expect(
      await outcome(t, c, LogicalKeyboardKey.space, linux),
      ProfessionalKeyOutcome.miss,
    );
    await pumpShell(t, s);
    final state = t.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    final before = s.isPlaying;
    state.dispatchKeyForTest(down(LogicalKeyboardKey.space));
    expect(s.isPlaying, isNot(before));
  });

  testWidgets('T14 imported unknown id shows 自定义 in dropdown', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    final r = importProfessionalKeymapJson(
      c,
      linux,
      '{"schema":"studio.keymap.v1","id":"my-own","name":"Mine","bindings":[{"actionId":"playPause","key":"P","modifiers":[]}]}',
    );
    expect(r.ok, isTrue, reason: r.errors.join());
    await pumpPanel(t, c);
    expect(t.takeException(), isNull);
    expect(find.text('自定义'), findsOneWidget);
  });

  testWidgets('T15 capture on mac stores primary; linux matches Ctrl', (
    t,
  ) async {
    final captured = captureProfessionalChord(
      down(LogicalKeyboardKey.keyB),
      mac,
      metaPressed: true,
      controlPressed: false,
    );
    expect(captured!.modifiers, {KeyModifier.primary});
    final explicitCtrl = captureProfessionalChord(
      down(LogicalKeyboardKey.keyB),
      mac,
      metaPressed: false,
      controlPressed: true,
    );
    expect(explicitCtrl!.modifiers, {KeyModifier.ctrl});
    final linuxCapture = captureProfessionalChord(
      down(LogicalKeyboardKey.keyB),
      linux,
      controlPressed: true,
    );
    expect(linuxCapture!.modifiers, {KeyModifier.primary});

    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(
      c,
      mac,
      actionId: 'addMarker',
      key: captured.key,
      modifiers: captured.modifiers,
    );
    expect(
      await action(t, c, LogicalKeyboardKey.keyB, linux, ctrl: true),
      'addMarker',
    );
  });

  test('T16 imported explicit meta stays meta', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    final r = importProfessionalKeymapJson(
      c,
      linux,
      '{"schema":"studio.keymap.v1","id":"m","bindings":[{"actionId":"addMarker","key":"B","modifiers":["meta"]}]}',
    );
    expect(r.ok, isTrue);
    final b = selectedProfessionalKeymap(
      c,
      KeymapPlatform.linux,
    ).bindingFor('addMarker')!;
    expect(b.modifiers, {KeyModifier.meta});
  });

  testWidgets('T18 Space to P to Q keeps P suppressed across save/reopen', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'Y');
    expect(await action(t, c, LogicalKeyboardKey.keyY, linux), 'playPause');
    expect(
      await outcome(t, c, LogicalKeyboardKey.keyP, linux),
      ProfessionalKeyOutcome.suppressed,
    );
    expect(suppressed(c), contains('P'));

    final saved = Map<String, dynamic>.from(c.data);
    final s2 = DesktopWorkbenchSession();
    addTearDown(s2.dispose);
    s2.commitProfessional(saved);
    expect(
      await outcome(t, s2.professional, LogicalKeyboardKey.keyP, linux),
      ProfessionalKeyOutcome.suppressed,
    );
    await pumpShell(t, s);
    final state = t.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    final before = s.isPlaying;
    state.dispatchKeyForTest(down(LogicalKeyboardKey.keyP));
    expect(s.isPlaying, before);
  });

  testWidgets('T19 restore default keeps the custom key suppressed', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    restoreProfessionalKeyBinding(c, linux, actionId: 'playPause');
    expect(await action(t, c, LogicalKeyboardKey.space, linux), 'playPause');
    expect(
      await outcome(t, c, LogicalKeyboardKey.keyP, linux),
      ProfessionalKeyOutcome.suppressed,
    );
  });

  testWidgets('T20 primary chord moved on mac stays suppressed on linux', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    // splitEdit is primary+K by default.
    final r = setProfessionalKeyBinding(
      c,
      mac,
      actionId: 'splitEdit',
      key: 'B',
      modifiers: {KeyModifier.primary},
    );
    expect(r.ok, isTrue, reason: r.error);
    expect(suppressed(c), contains('primary+K'));
    expect(suppressed(c).any((e) => e.startsWith('meta+')), isFalse);
    expect(
      await outcome(t, c, LogicalKeyboardKey.keyK, linux, ctrl: true),
      ProfessionalKeyOutcome.suppressed,
    );
    expect(
      await outcome(t, c, LogicalKeyboardKey.keyK, windows, ctrl: true),
      ProfessionalKeyOutcome.suppressed,
    );
    await pumpShell(t, s);
    final state = t.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    final result = state.dispatchKeyForTest(down(LogicalKeyboardKey.keyK));
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(result, KeyEventResult.handled);
  });

  testWidgets('T21 custom key cleared afterwards stays suppressed', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    clearProfessionalKeyBinding(c, linux, actionId: 'playPause');
    expect(
      await outcome(t, c, LogicalKeyboardKey.keyP, linux),
      ProfessionalKeyOutcome.suppressed,
    );
    expect(suppressed(c), contains('P'));
  });

  testWidgets('T22 undo and redo restore the suppressed list', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'P');
    final afterFirst = [...suppressed(c)];
    setProfessionalKeyBinding(c, linux, actionId: 'playPause', key: 'Y');
    final afterSecond = [...suppressed(c)];
    expect(afterSecond, contains('Q'));
    s.undo();
    expect(suppressed(c), afterFirst);
    s.redo();
    expect(suppressed(c), afterSecond);
  });
}
