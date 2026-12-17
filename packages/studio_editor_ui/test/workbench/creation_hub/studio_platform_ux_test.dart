import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  group('StudioPlatformUxProfile', () {
    test('macOS desktop uses Command and shows local capabilities', () {
      final profile = StudioPlatformUxProfile.forKind(
        StudioPlatformUxKind.macOSDesktop,
      );
      expect(profile.usesMetaModifier, isTrue);
      expect(profile.primaryModifierLabel, '⌘');
      expect(profile.interactionPlatform, DesktopInteractionPlatform.macOS);
      expect(profile.showDesktopPointerSplitters, isTrue);
      expect(profile.showShortcutBadges, isTrue);
      expect(profile.showBottomNavigation, isFalse);
      expect(profile.showLocalDraftDirectory, isTrue);
      expect(profile.showLocalModelAndHardwareCapabilities, isTrue);
      expect(profile.showWebBrowserDraftBanner, isFalse);
      expect(profile.draftStorageLabel, '本地草稿目录');
    });

    test('Linux desktop uses Control and shows HW / model probes', () {
      final profile = StudioPlatformUxProfile.forKind(
        StudioPlatformUxKind.linuxDesktop,
      );
      expect(profile.usesMetaModifier, isFalse);
      expect(profile.primaryModifierLabel, 'Ctrl');
      expect(profile.showLocalModelAndHardwareCapabilities, isTrue);
      expect(profile.showDesktopPointerSplitters, isTrue);
    });

    test('Web desktop follows the host modifier and labels IndexedDB drafts', () {
      final macWeb = StudioPlatformUxProfile.forKind(
        StudioPlatformUxKind.webDesktop,
        interaction: DesktopInteractionPlatform.webMacOS,
      );
      expect(macWeb.usesMetaModifier, isTrue);
      expect(macWeb.showWebBrowserDraftBanner, isTrue);
      expect(macWeb.showCrossDeviceHandoff, isTrue);
      expect(macWeb.stowNativeOnlyCapabilitiesInSettings, isTrue);
      expect(macWeb.showLocalModelAndHardwareCapabilities, isFalse);
      expect(macWeb.draftStorageLabel, '浏览器草稿（IndexedDB）');

      final linuxWeb = StudioPlatformUxProfile.forKind(
        StudioPlatformUxKind.webDesktop,
        interaction: DesktopInteractionPlatform.webLinux,
      );
      expect(linuxWeb.usesMetaModifier, isFalse);
      expect(linuxWeb.primaryModifierLabel, 'Ctrl');
    });

    test('mobile compact hides shortcut badges and splitters', () {
      final profile = StudioPlatformUxProfile.resolve(
        targetPlatform: TargetPlatform.android,
        isWeb: false,
        width: 1280,
      );
      expect(profile.kind, StudioPlatformUxKind.mobileCompact);
      expect(profile.showBottomNavigation, isTrue);
      expect(profile.useLargeTouchCtas, isTrue);
      expect(profile.showShortcutBadges, isFalse);
      expect(profile.showDesktopPointerSplitters, isFalse);
    });

    test('width below 720 forces mobile compact even on a desktop host', () {
      final profile = StudioPlatformUxProfile.resolve(
        targetPlatform: TargetPlatform.linux,
        isWeb: false,
        width: 640,
      );
      expect(profile.kind, StudioPlatformUxKind.mobileCompact);
      expect(layoutWidthFor(640), WorkbenchLayoutWidth.compact);
      expect(layoutWidthFor(800), WorkbenchLayoutWidth.narrow);
      expect(layoutWidthFor(1100), WorkbenchLayoutWidth.medium);
      expect(layoutWidthFor(1400), WorkbenchLayoutWidth.wide);
    });
  });

  group('feature placement matrix', () {
    test('home, drawer, and settings partitions cover all entries once', () {
      expect(officialFeaturePlacement.length, StudioFeatureEntry.values.length);
      for (final entry in StudioFeatureEntry.values) {
        expect(officialFeaturePlacement.containsKey(entry), isTrue, reason: '$entry');
      }
      expect(
        officialFeaturePlacement.values.where(
          (s) => s == StudioFeatureSurface.creationHub,
        ).length,
        18,
      );
      expect(workbenchDrawerEntries, hasLength(6));
      expect(settingsCenterEntries, hasLength(7)); // devicePairing at index 0
    });

    test('settings and compliance panels are not creation-hub entries', () {
      for (final entry in settingsCenterEntries) {
        expect(isCreationHubEntry(entry), isFalse, reason: '$entry');
        expect(isSettingsCenterEntry(entry), isTrue);
      }
      expect(isCreationHubEntry(StudioFeatureEntry.aiExecution), isFalse);
      expect(isCreationHubEntry(StudioFeatureEntry.preview3d), isFalse);
      expect(isCreationHubEntry(StudioFeatureEntry.collabConflict), isFalse);
      expect(isCreationHubEntry(StudioFeatureEntry.hwCodec), isFalse);
      expect(isCreationHubEntry(StudioFeatureEntry.releaseCompliance), isFalse);
    });
  });

  group('DesktopKeyRouter', () {
    const router = DesktopKeyRouter();

    test('maps Command on macOS and Control on Linux to the same actions', () {
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyZ,
          platform: DesktopInteractionPlatform.macOS,
          primaryModifier: true,
        ),
        DesktopShortcutId.undo,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyZ,
          platform: DesktopInteractionPlatform.linux,
          primaryModifier: true,
        ),
        DesktopShortcutId.undo,
      );
      expect(
        router.primaryModifierKey(DesktopInteractionPlatform.macOS),
        LogicalKeyboardKey.meta,
      );
      expect(
        router.primaryModifierKey(DesktopInteractionPlatform.linux),
        LogicalKeyboardKey.control,
      );
      expect(
        router.primaryModifierKey(DesktopInteractionPlatform.webMacOS),
        LogicalKeyboardKey.meta,
      );
      expect(
        router.primaryModifierKey(DesktopInteractionPlatform.webLinux),
        LogicalKeyboardKey.control,
      );
    });

    test('Ctrl+Y and modifier+shift+Z redo; single keys are text-field guarded', () {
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
          key: LogicalKeyboardKey.keyZ,
          platform: DesktopInteractionPlatform.macOS,
          primaryModifier: true,
          shift: true,
        ),
        DesktopShortcutId.redo,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.space,
          platform: DesktopInteractionPlatform.linux,
          textFieldFocused: true,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyJ,
          platform: DesktopInteractionPlatform.linux,
          textFieldFocused: true,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyS,
          platform: DesktopInteractionPlatform.linux,
          textFieldFocused: true,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.backspace,
          platform: DesktopInteractionPlatform.linux,
          textFieldFocused: true,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyA,
          platform: DesktopInteractionPlatform.linux,
          primaryModifier: true,
          textFieldFocused: true,
        ),
        isNull,
      );
      expect(
        router.resolve(
          key: LogicalKeyboardKey.keyS,
          platform: DesktopInteractionPlatform.linux,
          primaryModifier: true,
          textFieldFocused: true,
        ),
        DesktopShortcutId.save,
      );
    });
  });

  test('workbench session transport, split, undo, and zoom', () {
    final session = DesktopWorkbenchSession();
    session.handleShortcut(DesktopShortcutId.playPause);
    expect(session.isPlaying, isTrue);
    session.handleShortcut(DesktopShortcutId.playPause);
    expect(session.isPlaying, isFalse);
    session.scrubTo(2000000);
    session.selectClip('clip-v1');
    session.splitAtPlayhead();
    expect(session.clips.where((c) => c.trackId == 'V1'), hasLength(3));
    expect(session.canUndo, isTrue);
    session.undo();
    expect(session.clips.where((c) => c.id == 'clip-v1-r'), isEmpty);
    session.redo();
    expect(session.clips.any((c) => c.id == 'clip-v1-r'), isTrue);
    final before = session.zoom;
    session.handlePointerScroll(
      intent: DesktopPointerIntent.zoomTimeline,
      delta: -20,
    );
    expect(session.zoom, greaterThan(before));
  });

  test('workbench session applies and removes prefabs through undo and redo', () {
    final session = DesktopWorkbenchSession();
    session.selectClip('clip-v1');
    session.applyPrefab(
      assetId: 'prefab.luts.warm-cinema',
      label: 'Warm cinema',
      type: 'lutCube',
    );
    expect(session.appliedPrefabs, hasLength(1));
    expect(session.appliedPrefabs.single.clipId, 'clip-v1');
    expect(session.appliedPrefabs.single.kind, AppliedPrefabKind.lut);
    session.applyPrefab(
      assetId: 'play-cover.story-template',
      label: 'Story template cover',
      type: 'playCover',
    );
    expect(session.appliedPrefabs, hasLength(2));
    expect(session.mountedTemplateId, 'play-cover.story-template');
    session.undo();
    expect(session.appliedPrefabs, hasLength(1));
    expect(session.mountedTemplateId, isNull);
    session.redo();
    expect(session.mountedTemplateId, 'play-cover.story-template');
    session.removePrefab(session.appliedPrefabs.last.id);
    expect(session.appliedPrefabs, hasLength(1));
    session.undo();
    expect(session.appliedPrefabs, hasLength(2));
    session.bindDraft(
      draftId: 'draft-template-1',
      prefabId: 'play-cover.vlog-diary',
      prefabLabel: 'Vlog diary cover',
    );
    expect(session.boundDraftId, 'draft-template-1');
    expect(session.appliedPrefabs, hasLength(1));
    expect(session.mountedTemplateLabel, 'Vlog diary cover');
    session.undo();
    expect(session.appliedPrefabs, isEmpty);
  });
}
