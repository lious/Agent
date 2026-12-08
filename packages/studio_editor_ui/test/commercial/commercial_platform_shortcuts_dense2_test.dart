import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';

/// ADR 0584 — expand platform shortcut override matrix toward 50.
void main() {
  const router = DesktopKeyRouter();
  final platforms = [
    DesktopInteractionPlatform.macOS,
    DesktopInteractionPlatform.linux,
    DesktopInteractionPlatform.windows,
  ];

  final primaryChords = <({LogicalKeyboardKey key, bool shift, DesktopShortcutId id})>[
    (key: LogicalKeyboardKey.keyZ, shift: false, id: DesktopShortcutId.undo),
    (key: LogicalKeyboardKey.keyZ, shift: true, id: DesktopShortcutId.redo),
    (key: LogicalKeyboardKey.keyA, shift: false, id: DesktopShortcutId.selectAll),
    (key: LogicalKeyboardKey.keyS, shift: false, id: DesktopShortcutId.save),
    (key: LogicalKeyboardKey.keyE, shift: false, id: DesktopShortcutId.export),
    (key: LogicalKeyboardKey.keyN, shift: false, id: DesktopShortcutId.newDraft),
    (key: LogicalKeyboardKey.keyB, shift: false, id: DesktopShortcutId.split),
    (key: LogicalKeyboardKey.keyB, shift: true, id: DesktopShortcutId.splitAll),
    (key: LogicalKeyboardKey.keyD, shift: false, id: DesktopShortcutId.duplicateSelection),
    (key: LogicalKeyboardKey.slash, shift: false, id: DesktopShortcutId.toggleCheatsheet),
    (key: LogicalKeyboardKey.digit0, shift: false, id: DesktopShortcutId.zoomFit),
    (key: LogicalKeyboardKey.equal, shift: false, id: DesktopShortcutId.zoomIn),
    (key: LogicalKeyboardKey.minus, shift: false, id: DesktopShortcutId.zoomOut),
  ];

  for (final platform in platforms) {
    for (final chord in primaryChords) {
      test('$platform primary ${chord.id.name} shift=${chord.shift}', () {
        expect(
          router.resolve(
            key: chord.key,
            platform: platform,
            primaryModifier: true,
            shift: chord.shift,
          ),
          chord.id,
        );
        // Wrong: without primary modifier, primary chords must not fire
        // (except bare keys that share letter — S alone is split, N is newDraft only with primary)
        if (chord.key == LogicalKeyboardKey.keyZ ||
            chord.key == LogicalKeyboardKey.keyA ||
            chord.key == LogicalKeyboardKey.keyE ||
            chord.key == LogicalKeyboardKey.keyD ||
            chord.key == LogicalKeyboardKey.digit0 ||
            chord.key == LogicalKeyboardKey.equal ||
            chord.key == LogicalKeyboardKey.minus) {
          expect(
            router.resolve(
              key: chord.key,
              platform: platform,
              primaryModifier: false,
              shift: chord.shift,
            ),
            isNot(equals(chord.id)),
          );
        }
      });
    }
  }

  final bare = <({LogicalKeyboardKey key, bool shift, DesktopShortcutId id})>[
    (key: LogicalKeyboardKey.space, shift: false, id: DesktopShortcutId.playPause),
    (key: LogicalKeyboardKey.keyJ, shift: false, id: DesktopShortcutId.shuttleReverse),
    (key: LogicalKeyboardKey.keyK, shift: false, id: DesktopShortcutId.shuttlePause),
    (key: LogicalKeyboardKey.keyL, shift: false, id: DesktopShortcutId.shuttleForward),
    (key: LogicalKeyboardKey.keyI, shift: false, id: DesktopShortcutId.markIn),
    (key: LogicalKeyboardKey.keyO, shift: false, id: DesktopShortcutId.markOut),
    (key: LogicalKeyboardKey.keyS, shift: false, id: DesktopShortcutId.split),
    (key: LogicalKeyboardKey.keyN, shift: false, id: DesktopShortcutId.toggleSnapping),
    (key: LogicalKeyboardKey.keyM, shift: false, id: DesktopShortcutId.toggleMarker),
    (key: LogicalKeyboardKey.bracketLeft, shift: false, id: DesktopShortcutId.trimInToHead),
    (key: LogicalKeyboardKey.bracketRight, shift: false, id: DesktopShortcutId.trimOutToHead),
    (key: LogicalKeyboardKey.delete, shift: false, id: DesktopShortcutId.deleteSelection),
    (key: LogicalKeyboardKey.delete, shift: true, id: DesktopShortcutId.extractSelection),
    (key: LogicalKeyboardKey.home, shift: false, id: DesktopShortcutId.goStart),
    (key: LogicalKeyboardKey.end, shift: false, id: DesktopShortcutId.goEnd),
  ];

  for (final platform in platforms) {
    for (final b in bare) {
      test('$platform bare ${b.id.name} shift=${b.shift}', () {
        expect(
          router.resolve(
            key: b.key,
            platform: platform,
            shift: b.shift,
          ),
          b.id,
        );
      });
    }
  }

  for (final platform in platforms) {
    test('$platform textField blocks undo/selectAll/space', () {
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyZ,
          platform: platform,
          primaryModifier: true,
          textFieldFocused: true,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyA,
          platform: platform,
          primaryModifier: true,
          textFieldFocused: true,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.space,
          platform: platform,
          textFieldFocused: true,
        ),
        isNull,
      );
    });
  }
}
