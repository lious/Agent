import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _fields = <String>[
  'primaryText',
  'secondaryText',
  'primaryLanguage',
  'secondaryLanguage',
];

Finder _field(ProfessionalWorkbenchController c, String name) =>
    find.byKey(ValueKey('${c.clipId}-$name'));

Future<void> _pumpCaptionPanel(
  WidgetTester tester,
  DesktopWorkbenchSession session, {
  Size size = const Size(960, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: AnimatedBuilder(
            animation: session,
            builder: (_, _) => ProfessionalInspector(
              controller: session.professional,
              tab: '动态字幕',
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _focus(WidgetTester tester, Finder field) async {
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pump();
}

Future<void> _setValue(
  WidgetTester tester,
  String text, {
  TextRange composing = TextRange.empty,
}) async {
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: composing,
    ),
  );
  await tester.pump();
}

/// Types [target] one character at a time on top of [prefix].
Future<void> _typeChars(
  WidgetTester tester,
  String prefix,
  String target, {
  void Function(String current)? afterEach,
}) async {
  for (var i = 1; i <= target.length; i++) {
    final current = prefix + target.substring(0, i);
    await _setValue(tester, current);
    afterEach?.call(current);
  }
}

Future<void> _blur(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

bool _focused(WidgetTester tester, Finder field) {
  final editable = find.descendant(
    of: field,
    matching: find.byType(EditableText),
  );
  return tester.widget<EditableText>(editable).focusNode.hasFocus;
}

void main() {
  group('Group B caption text-field undo grouping (2026-12-30)', () {
    testWidgets(
      'T1: per-character typing and IME composing merge into 1 undo step on all 4 fields',
      (tester) async {
        for (final name in _fields) {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final c = session.professional;
          c.set('secondaryText', 'orig');
          c.set('primaryLanguage', 'zh');
          c.set('secondaryLanguage', 'en');
          if (name == 'primaryText') c.setPrimaryCaptionText('orig');
          await _pumpCaptionPanel(tester, session);
          final original = c.text(name, '');
          expect(original, isNotEmpty, reason: name);
          final depth0 = session.undoDepth;

          final field = _field(c, name);
          await _focus(tester, field);
          expect(_focused(tester, field), isTrue, reason: name);
          await _typeChars(
            tester,
            original,
            'abc',
            afterEach: (current) =>
                expect(c.text(name, ''), current, reason: name),
          );
          expect(session.undoDepth, depth0 + 1, reason: name);

          // IME composing updates continue the same group.
          await _setValue(
            tester,
            '${original}abcn',
            composing: TextRange(
              start: original.length + 3,
              end: original.length + 4,
            ),
          );
          expect(c.text(name, ''), '${original}abcn', reason: name);
          await _setValue(
            tester,
            '${original}abcni',
            composing: TextRange(
              start: original.length + 3,
              end: original.length + 5,
            ),
          );
          expect(c.text(name, ''), '${original}abcni', reason: name);
          // Committing the composition replaces the composing text.
          await _setValue(tester, '${original}abcx');
          expect(c.text(name, ''), '${original}abcx', reason: name);
          expect(session.undoDepth, depth0 + 1, reason: name);

          await _blur(tester);
          expect(session.undoDepth, depth0 + 1, reason: name);
          session.undo();
          await tester.pumpAndSettle();
          expect(c.text(name, ''), original, reason: name);
          expect(session.undoDepth, depth0, reason: name);
          session.redo();
          await tester.pumpAndSettle();
          expect(c.text(name, ''), '${original}abcx', reason: name);
          await tester.pumpWidget(const SizedBox());
        }
      },
    );

    testWidgets(
      'T2: blur/refocus, switching fields, submit and tap outside split groups',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('secondaryText', 'sec');
        await _pumpCaptionPanel(tester, session);
        final depth0 = session.undoDepth;
        final primary = _field(c, 'primaryText');

        // Blur then refocus => 2 steps.
        await _focus(tester, primary);
        await _typeChars(tester, '', 'ab');
        expect(session.undoDepth, depth0 + 1);
        await _blur(tester);
        expect(_focused(tester, primary), isFalse);
        await _focus(tester, primary);
        await _typeChars(tester, 'ab', 'cd');
        expect(c.text('primaryText', ''), 'abcd');
        expect(session.undoDepth, depth0 + 2);
        await _blur(tester);
        session.undo();
        expect(c.text('primaryText', ''), 'ab');
        session.undo();
        expect(c.text('primaryText', ''), '');
        session.redo();
        session.redo();
        await tester.pumpAndSettle();
        expect(c.text('primaryText', ''), 'abcd');
        final depth1 = session.undoDepth;

        // Switching to another caption field closes the group.
        await _focus(tester, primary);
        await _typeChars(tester, 'abcd', 'e');
        expect(session.undoDepth, depth1 + 1);
        final secondary = _field(c, 'secondaryText');
        await _focus(tester, secondary);
        expect(_focused(tester, secondary), isTrue);
        await _typeChars(tester, 'sec', 'X');
        expect(c.text('secondaryText', ''), 'secX');
        expect(session.undoDepth, depth1 + 2);
        // Back to primary while it is a new group.
        await _focus(tester, primary);
        await _typeChars(tester, 'abcde', 'f');
        expect(session.undoDepth, depth1 + 3);

        // Submit (enter) closes the group while the field keeps focus.
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        if (!_focused(tester, primary)) {
          await _focus(tester, primary);
        }
        await _typeChars(tester, 'abcdef', 'g');
        expect(c.text('primaryText', ''), 'abcdefg');
        expect(session.undoDepth, depth1 + 4);

        // Tap outside closes the group. On the default (mobile) test platform a
        // touch outside does not drop focus, so continued typing must open a
        // new group while the field is still focused.
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        final stayedFocused = _focused(tester, primary);
        expect(
          stayedFocused,
          isTrue,
          reason: 'mobile touch outside keeps focus',
        );
        if (!stayedFocused) {
          await _focus(tester, primary);
        }
        await _typeChars(tester, 'abcdefg', 'h');
        expect(c.text('primaryText', ''), 'abcdefgh');
        expect(session.undoDepth, depth1 + 5);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        if (!_focused(tester, primary)) {
          await _focus(tester, primary);
        }
        await _typeChars(tester, 'abcdefgh', 'i');
        expect(session.undoDepth, depth1 + 6);
        await _blur(tester);
      },
    );

    testWidgets(
      'T2: switching selected clip while focused closes old group without tree-lock errors',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        await _pumpCaptionPanel(tester, session);
        final firstClip = c.clipId;
        final depth0 = session.undoDepth;
        final primary = _field(c, 'primaryText');
        await _focus(tester, primary);
        await _typeChars(tester, '', 'ab');
        expect(session.undoDepth, depth0 + 1);

        session.selectClip('clip-v2');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(c.clipId, isNot(firstClip));
        expect(session.undoDepth, depth0 + 1);

        final newPrimary = _field(c, 'primaryText');
        await _focus(tester, newPrimary);
        await _typeChars(tester, '', 'zz');
        expect(c.text('primaryText', ''), 'zz');
        expect(session.undoDepth, depth0 + 2);
        await _blur(tester);
        expect(tester.takeException(), isNull);

        session.undo();
        await tester.pumpAndSettle();
        expect(c.text('primaryText', ''), '');
        session.selectClip(firstClip);
        await tester.pumpAndSettle();
        expect(c.text('primaryText', ''), 'ab');
        session.undo();
        await tester.pumpAndSettle();
        expect(c.text('primaryText', ''), '');
      },
    );

    testWidgets(
      'T3: net-no-op rollback on secondaryText and manualPrimaryEdited primaryText restores redo',
      (tester) async {
        for (final name in ['secondaryText', 'primaryText']) {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final c = session.professional;
          if (name == 'primaryText') {
            c.setPrimaryCaptionText('orig');
            expect(c.manualPrimaryEdited, isTrue);
          } else {
            c.set('secondaryText', 'orig');
          }
          // Build a redo entry.
          c.set('captionStyle', 'bounce');
          session.undo();
          expect(session.canRedo, isTrue);
          await _pumpCaptionPanel(tester, session);
          final depth0 = session.undoDepth;
          var notifications = 0;
          session.addListener(() => notifications++);

          final field = _field(c, name);
          await _focus(tester, field);
          await _typeChars(tester, 'orig', 'xy');
          expect(session.undoDepth, depth0 + 1, reason: name);
          expect(session.canRedo, isFalse, reason: name);
          await _setValue(tester, 'origx');
          await _setValue(tester, 'orig');
          expect(c.text(name, ''), 'orig', reason: name);
          final before = notifications;
          await _blur(tester);
          expect(session.undoDepth, depth0, reason: name);
          expect(session.canRedo, isTrue, reason: name);
          expect(notifications, greaterThan(before), reason: name);
          session.redo();
          expect(c.text('captionStyle', ''), 'bounce', reason: name);
          await tester.pumpWidget(const SizedBox());
        }
      },
    );

    testWidgets(
      'T3: primaryText with initial manualPrimaryEdited == false honestly keeps 1 undo step',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('primaryText', 'orig');
        expect(c.manualPrimaryEdited, isFalse);
        await _pumpCaptionPanel(tester, session);
        final depth0 = session.undoDepth;
        final field = _field(c, 'primaryText');
        await _focus(tester, field);
        await _typeChars(tester, 'orig', 'xy');
        await _setValue(tester, 'orig');
        await _blur(tester);
        expect(c.text('primaryText', ''), 'orig');
        expect(c.manualPrimaryEdited, isTrue);
        expect(session.undoDepth, depth0 + 1);
        session.undo();
        expect(c.text('primaryText', ''), 'orig');
        expect(c.manualPrimaryEdited, isFalse);
      },
    );

    testWidgets(
      'T3: full maxHistoryEntries stack restores evicted oldest entry and redo stack',
      (tester) async {
        final session = DesktopWorkbenchSession(maxHistoryEntries: 3);
        addTearDown(session.dispose);
        final c = session.professional;
        // Fill the stack exactly to the cap; the oldest entry is the '' state.
        c.set('secondaryText', 'a');
        c.set('secondaryText', 'b');
        c.set('secondaryText', 'c');
        expect(session.undoDepth, 3);

        await _pumpCaptionPanel(tester, session);
        final field = _field(c, 'secondaryText');
        await _focus(tester, field);
        await _typeChars(tester, 'c', 'qq');
        expect(session.undoDepth, 3, reason: 'full stack stays capped');
        await _setValue(tester, 'c');
        await _blur(tester);
        expect(c.text('secondaryText', ''), 'c');
        expect(session.undoDepth, 3);

        // Undo all the way: the evicted oldest entry ('') must be restored.
        final seen = <String>[];
        while (session.canUndo) {
          session.undo();
          seen.add(c.text('secondaryText', ''));
        }
        expect(seen, ['b', 'a', '']);
      },
    );

    testWidgets(
      'T3: undo while focused returns to pre-typing state; later typing starts a new group',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('secondaryText', 'orig');
        await _pumpCaptionPanel(tester, session);
        final depth0 = session.undoDepth;
        final field = _field(c, 'secondaryText');
        await _focus(tester, field);
        await _typeChars(tester, 'orig', 'abc');
        expect(session.undoDepth, depth0 + 1);
        session.undo();
        await tester.pumpAndSettle();
        expect(c.text('secondaryText', ''), 'orig');
        expect(session.undoDepth, depth0);
        expect(_focused(tester, field), isTrue);

        await _typeChars(tester, 'orig', 'z');
        expect(c.text('secondaryText', ''), 'origz');
        expect(session.undoDepth, depth0 + 1);
        await _typeChars(tester, 'origz', 'w');
        expect(c.text('secondaryText', ''), 'origzw');
        expect(session.undoDepth, depth0 + 1);
        await _blur(tester);
        session.undo();
        expect(c.text('secondaryText', ''), 'orig');
      },
    );

    testWidgets(
      'T4: unrelated edits while focused are not swallowed and later typing starts a new group',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('secondaryText', 'sec');
        c.set('asrWords', [
          {'text': 'Hello', 'startMs': 0, 'endMs': 400, 'manualEdited': false},
          {
            'text': 'World',
            'startMs': 500,
            'endMs': 900,
            'manualEdited': false,
          },
        ]);
        await _pumpCaptionPanel(tester, session);
        final field = _field(c, 'secondaryText');
        var depth = session.undoDepth;

        await _focus(tester, field);
        await _typeChars(tester, 'sec', 'a');
        expect(session.undoDepth, depth + 1);

        // Word-level timing edit while the text field still holds focus.
        expect(
          c.updateCaptionWordTiming(0, startText: '10', endText: '300'),
          isTrue,
        );
        expect(session.undoDepth, depth + 2);
        expect(_focused(tester, field), isTrue);

        // Continued typing starts a new group.
        await _typeChars(tester, 'seca', 'b');
        expect(session.undoDepth, depth + 3);
        await _typeChars(tester, 'secab', 'c');
        expect(session.undoDepth, depth + 3);

        // Marker toggle (shortcut-like) while focused.
        session.toggleMarker();
        expect(session.undoDepth, depth + 4);
        await _typeChars(tester, 'secabc', 'd');
        expect(session.undoDepth, depth + 5);

        // Direct program call.
        c.setPrimaryCaptionText('program');
        expect(session.undoDepth, depth + 6);
        await _typeChars(tester, 'secabcd', 'e');
        expect(session.undoDepth, depth + 7);

        // Background-style write before any typing in a fresh focus group.
        await _blur(tester);
        depth = session.undoDepth;
        await _focus(tester, field);
        session.toggleMarker();
        expect(
          session.undoDepth,
          depth + 1,
          reason: 'unrelated edit before first keystroke is its own step',
        );
        await _typeChars(tester, 'secabcde', 'f');
        expect(session.undoDepth, depth + 2);
        await _blur(tester);

        // Undo unwinds each step separately.
        session.undo();
        expect(c.text('secondaryText', ''), 'secabcde');
        final markersBefore = session.markers.length;
        session.undo();
        expect(session.markers.length, isNot(markersBefore));
      },
    );

    testWidgets(
      'T4: panel session continuous typing adds 1 local op; apply adds 1 global step; cancel reverts',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('secondaryText', 'sec');
        await _pumpCaptionPanel(tester, session);
        final depth0 = session.undoDepth;

        session.beginPanelSession(label: 'caption');
        await tester.pumpAndSettle();
        final ops0 = session.activePanelSessionOpCount;
        final field = _field(c, 'secondaryText');
        await _focus(tester, field);
        await _typeChars(tester, 'sec', 'abc');
        expect(c.text('secondaryText', ''), 'secabc');
        expect(session.activePanelSessionOpCount, ops0 + 1);
        expect(session.undoDepth, depth0);
        await _blur(tester);
        expect(session.applyPanelSession(), isTrue);
        await tester.pumpAndSettle();
        expect(session.undoDepth, depth0 + 1);
        session.undo();
        expect(c.text('secondaryText', ''), 'sec');
        session.redo();
        expect(c.text('secondaryText', ''), 'secabc');

        // Cancel path.
        session.beginPanelSession(label: 'caption');
        await tester.pumpAndSettle();
        final ops1 = session.activePanelSessionOpCount;
        final field2 = _field(c, 'secondaryText');
        await _focus(tester, field2);
        await _typeChars(tester, 'secabc', 'zz');
        expect(session.activePanelSessionOpCount, ops1 + 1);
        session.cancelPanelSession();
        await tester.pumpAndSettle();
        expect(c.text('secondaryText', ''), 'secabc');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T5: restore/bindDraft close the group; invalid restore keeps it',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('secondaryText', 'sec');
        final saved = session.toProjectJson();
        await _pumpCaptionPanel(tester, session);
        final field = _field(c, 'secondaryText');

        // Invalid restore does not drop the group.
        var depth = session.undoDepth;
        await _focus(tester, field);
        await _typeChars(tester, 'sec', 'a');
        expect(session.undoDepth, depth + 1);
        expect(
          session.restoreProjectJson(<String, dynamic>{'clips': 'bad'}),
          isFalse,
        );
        await _typeChars(tester, 'seca', 'b');
        expect(c.text('secondaryText', ''), 'secab');
        expect(
          session.undoDepth,
          depth + 1,
          reason: 'group survives failed restore',
        );

        // Valid restore closes the group.
        expect(session.restoreProjectJson(saved), isTrue);
        await tester.pumpAndSettle();
        expect(c.text('secondaryText', ''), 'sec');
        depth = session.undoDepth;
        if (!_focused(tester, field)) {
          await _focus(tester, field);
        }
        await _typeChars(tester, 'sec', 'x');
        expect(session.undoDepth, depth + 1);
        await _typeChars(tester, 'secx', 'y');
        expect(session.undoDepth, depth + 1);

        // bindDraft to a different draft closes the group.
        session.bindDraft(draftId: 'draft-other');
        await tester.pumpAndSettle();
        expect(session.undoDepth, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T5: disposing focused net-no-op field and session throws no lock/dispose errors',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final c = session.professional;
        c.set('secondaryText', 'sec');
        c.set('captionStyle', 'bounce');
        session.undo();
        await _pumpCaptionPanel(tester, session);
        final depth0 = session.undoDepth;
        final field = _field(c, 'secondaryText');
        await _focus(tester, field);
        await _typeChars(tester, 'sec', 'q');
        await _setValue(tester, 'sec');
        expect(session.undoDepth, depth0 + 1);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(session.undoDepth, depth0);
        expect(session.canRedo, isTrue);
        session.dispose();

        // Dispose the session while the focused field is still mounted.
        final session2 = DesktopWorkbenchSession();
        final c2 = session2.professional;
        c2.set('secondaryText', 'sec');
        await _pumpCaptionPanel(tester, session2);
        final f2 = _field(c2, 'secondaryText');
        await _focus(tester, f2);
        await _typeChars(tester, 'sec', 'q');
        await _setValue(tester, 'sec');
        await tester.pumpWidget(const SizedBox());
        session2.dispose();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
