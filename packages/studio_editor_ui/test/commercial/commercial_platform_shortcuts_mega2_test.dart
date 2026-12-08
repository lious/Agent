import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';

/// ADR 0587 — mega2 shortcut resolve matrices.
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
      for (final control in [false, true]) {
        for (final textField in [false, true]) {
          test('$platform primary ${chord.id.name} shift=${chord.shift} ctrl=$control tf=$textField', () {
            final got = router.resolve(
              key: chord.key,
              platform: platform,
              primaryModifier: true,
              shift: chord.shift,
              control: control,
              textFieldFocused: textField,
            );
            // With primary already true, extra control may or may not change — assert coherent
            if (textField &&
                DesktopKeyRouter.textFieldBlockedModifierKeys.contains(chord.id)) {
              expect(got, isNull);
            } else if (!control) {
              expect(got, chord.id);
            } else {
              // primary+control: platform may keep chord or ignore
              expect(got, anyOf(equals(chord.id), isNull));
            }
          });
        }
      }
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
    (key: LogicalKeyboardKey.home, shift: false, id: DesktopShortcutId.goStart),
    (key: LogicalKeyboardKey.end, shift: false, id: DesktopShortcutId.goEnd),
    (key: LogicalKeyboardKey.arrowLeft, shift: false, id: DesktopShortcutId.frameBack),
    (key: LogicalKeyboardKey.arrowRight, shift: false, id: DesktopShortcutId.frameForward),
  ];

  for (final platform in platforms) {
    for (final b in bare) {
      for (final isRepeat in [false, true]) {
        test('$platform bare ${b.id.name} repeat=$isRepeat', () {
          final got = router.resolve(
            key: b.key,
            platform: platform,
            shift: b.shift,
            isRepeat: isRepeat,
          );
          if (isRepeat) {
            // repeats only for allowed ids — null or same
            expect(got == b.id || got == null, isTrue);
          } else {
            expect(got, b.id);
          }
        });
      }
    }
  }
}
