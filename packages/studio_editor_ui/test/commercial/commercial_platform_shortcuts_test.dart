import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// Phase 40 commercial platform shortcut coverage (ADR 0581 / t416u).
/// Runs on Linux CI hosts via [DesktopInteractionPlatform] overrides so
/// macOS Cmd vs Linux/Windows Ctrl maps are verified without a live macOS
/// runner. Wrong primary modifier must not fire undo/redo/split chords.
/// Interchange Premiere-style display labels are covered in
/// `packages/studio_interchange/test/keymap_catalog_test.dart` (sanity note).
void seedMedia(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-sc',
        sourceHash: 'b' * 64,
        uri: 'fixture-sc.mp4',
        durationUs: 3000000,
      ),
      name: 'fixture-sc.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  const router = DesktopKeyRouter();

  group('platform primary modifier (override; host-agnostic)', () {
    test('usesMetaModifier only on macOS / webMacOS', () {
      expect(usesMetaModifier(DesktopInteractionPlatform.macOS), isTrue);
      expect(usesMetaModifier(DesktopInteractionPlatform.webMacOS), isTrue);
      expect(usesMetaModifier(DesktopInteractionPlatform.linux), isFalse);
      expect(usesMetaModifier(DesktopInteractionPlatform.windows), isFalse);
      expect(usesMetaModifier(DesktopInteractionPlatform.webLinux), isFalse);
      expect(usesMetaModifier(DesktopInteractionPlatform.webWindows), isFalse);
    });

    test('primaryModifierKey is meta on macOS and control elsewhere', () {
      expect(
        router.primaryModifierKey(DesktopInteractionPlatform.macOS),
        LogicalKeyboardKey.meta,
      );
      expect(
        router.primaryModifierKey(DesktopInteractionPlatform.linux),
        LogicalKeyboardKey.control,
      );
      expect(
        router.primaryModifierKey(DesktopInteractionPlatform.windows),
        LogicalKeyboardKey.control,
      );
    });

    for (final platform in [
      DesktopInteractionPlatform.macOS,
      DesktopInteractionPlatform.linux,
      DesktopInteractionPlatform.windows,
    ]) {
      test('$platform primary+Z undo; primary+shift+Z redo; S split; I/O marks',
          () {
        expect(
          router.resolve(
            key: LogicalKeyboardKey.keyZ,
            platform: platform,
            primaryModifier: true,
          ),
          DesktopShortcutId.undo,
        );
        expect(
          router.resolve(
            key: LogicalKeyboardKey.keyZ,
            platform: platform,
            primaryModifier: true,
            shift: true,
          ),
          DesktopShortcutId.redo,
        );
        expect(
          router.resolve(
            key: LogicalKeyboardKey.keyS,
            platform: platform,
          ),
          DesktopShortcutId.split,
        );
        expect(
          router.resolve(
            key: LogicalKeyboardKey.keyI,
            platform: platform,
          ),
          DesktopShortcutId.markIn,
        );
        expect(
          router.resolve(
            key: LogicalKeyboardKey.keyO,
            platform: platform,
          ),
          DesktopShortcutId.markOut,
        );
      });
    }

    test('wrong modifier: bare Z does not undo; macOS needs Cmd not bare Ctrl+Z as primary',
        () {
      // Without primaryModifier flag, Z is not undo on any platform.
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyZ,
          platform: DesktopInteractionPlatform.macOS,
          primaryModifier: false,
          control: true,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyZ,
          platform: DesktopInteractionPlatform.linux,
          primaryModifier: false,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyZ,
          platform: DesktopInteractionPlatform.windows,
          primaryModifier: false,
        ),
        isNull,
      );
    });

    test('Linux/Windows Ctrl+Y redo; macOS accepts Ctrl+Y as well', () {
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyY,
          platform: DesktopInteractionPlatform.linux,
          control: true,
        ),
        DesktopShortcutId.redo,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyY,
          platform: DesktopInteractionPlatform.windows,
          control: true,
        ),
        DesktopShortcutId.redo,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyY,
          platform: DesktopInteractionPlatform.macOS,
          control: true,
        ),
        DesktopShortcutId.redo,
      );
    });
  });

  test('session: resolved chords drive undo/redo/split/markIn/Out', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    seedMedia(s);

    // Simulate macOS map resolve → session dispatch (override path).
    final undoId = router.resolve(
      key: LogicalKeyboardKey.keyZ,
      platform: DesktopInteractionPlatform.macOS,
      primaryModifier: true,
    );
    expect(undoId, DesktopShortcutId.undo);

    // Match workbench UX fixtures: scrub into clip-v1 then split.
    s.scrubTo(2000000);
    final v1Before =
        s.clips.where((c) => c.trackId == 'V1').length;
    final splitId = router.resolve(
      key: LogicalKeyboardKey.keyS,
      platform: DesktopInteractionPlatform.linux,
    );
    expect(splitId, DesktopShortcutId.split);
    s.selectClip('clip-v1');
    s.handleShortcut(splitId!);
    expect(
      s.clips.where((c) => c.trackId == 'V1').length,
      greaterThan(v1Before),
    );

    final markInId = router.resolve(
      key: LogicalKeyboardKey.keyI,
      platform: DesktopInteractionPlatform.windows,
    );
    s.handleShortcut(markInId!);
    expect(s.inPointUs, 2000000);

    s.scrubTo(2500000);
    final markOutId = router.resolve(
      key: LogicalKeyboardKey.keyO,
      platform: DesktopInteractionPlatform.macOS,
    );
    s.handleShortcut(markOutId!);
    expect(s.outPointUs, 2500000);

    s.handleShortcut(undoId!);
    expect(s.clips.where((c) => c.trackId == 'V1').length, v1Before);
    // Undo restores the pre-split snap (marks were set after that snap).
    expect(s.inPointUs, isNull);
    expect(s.outPointUs, isNull);
    // Redo restores the post-split snap captured at undo time (includes marks).
    s.handleShortcut(DesktopShortcutId.redo);
    expect(
      s.clips.where((c) => c.trackId == 'V1').length,
      greaterThan(v1Before),
    );
    expect(s.inPointUs, 2000000);
    expect(s.outPointUs, 2500000);
  });
}
