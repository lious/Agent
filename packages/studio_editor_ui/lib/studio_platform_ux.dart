/// Explicit per-platform UX profile and the official 12+ feature placement
/// matrix. This library does not import dart:io and can be used by Linux
/// and Web. It does not claim I-055 / store / real-device acceptance.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_settings_progress_ux_3panels_i18n.dart';
import 'package:studio_editor_ui/desktop_interaction.dart' as ix;

/// Product UX kinds the shell is designed for.
enum StudioPlatformUxKind {
  macOSDesktop,
  windowsDesktop,
  linuxDesktop,
  webDesktop,
  mobileCompact,
}

/// Surfaces in the official three-way feature placement matrix.
enum StudioFeatureSurface {
  creationHub,
  workbenchDrawer,
  settingsCenter,
  /// Home independent play presentation (crew / mystery).
  playPresentation,
}

/// Official feature entries. Home only hosts creation-path entries; the
/// twelve Increment 4.72–4.89 panels are split between the workbench
/// drawer (open project, on demand) and the settings / capability center.
enum StudioFeatureEntry {
  newVideoProject,
  imageEditErase,
  aiScriptToFilm,
  sceneMarketing,
  sceneDisplay,
  sceneStory,
  sceneScript,
  toolCaptions,
  toolAudio,
  toolErase,
  toolHdr,
  toolTemplates,
  toolPreview3d,
  toolCharacters,
  drafts,
  agentConversation,
  castCrew,
  murderMystery,
  aiExecution,
  audioLoudness,
  hdrColor,
  preview3d,
  qaErase,
  collabConflict,
  modelPacks,
  hwCodec,
  subscription,
  cloudQuota,
  localeA11y,
  releaseCompliance,
  devicePairing,
  crewPlay,
  mysteryPlay,
}

/// Official placement of every feature entry. Shortcuts on the hub may
/// *navigate* to a workbench drawer tool; the panel itself is not placed
/// on the home screen.
const officialFeaturePlacement = <StudioFeatureEntry, StudioFeatureSurface>{
  StudioFeatureEntry.newVideoProject: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.imageEditErase: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.aiScriptToFilm: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.sceneMarketing: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.sceneDisplay: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.sceneStory: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.sceneScript: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.toolCaptions: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.toolAudio: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.toolErase: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.toolHdr: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.toolTemplates: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.toolPreview3d: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.toolCharacters: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.drafts: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.agentConversation: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.castCrew: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.murderMystery: StudioFeatureSurface.creationHub,
  StudioFeatureEntry.aiExecution: StudioFeatureSurface.workbenchDrawer,
  StudioFeatureEntry.audioLoudness: StudioFeatureSurface.workbenchDrawer,
  StudioFeatureEntry.hdrColor: StudioFeatureSurface.workbenchDrawer,
  StudioFeatureEntry.preview3d: StudioFeatureSurface.workbenchDrawer,
  StudioFeatureEntry.qaErase: StudioFeatureSurface.workbenchDrawer,
  StudioFeatureEntry.collabConflict: StudioFeatureSurface.workbenchDrawer,
  StudioFeatureEntry.modelPacks: StudioFeatureSurface.settingsCenter,
  StudioFeatureEntry.hwCodec: StudioFeatureSurface.settingsCenter,
  StudioFeatureEntry.subscription: StudioFeatureSurface.settingsCenter,
  StudioFeatureEntry.cloudQuota: StudioFeatureSurface.settingsCenter,
  StudioFeatureEntry.localeA11y: StudioFeatureSurface.settingsCenter,
  StudioFeatureEntry.releaseCompliance: StudioFeatureSurface.settingsCenter,
  StudioFeatureEntry.devicePairing: StudioFeatureSurface.settingsCenter,
  StudioFeatureEntry.crewPlay: StudioFeatureSurface.playPresentation,
  StudioFeatureEntry.mysteryPlay: StudioFeatureSurface.playPresentation,
};

/// High-frequency creation shortcuts on the hub mid-layer, and the
/// workbench drawer tool they open (templates stay on the hub).
const hubShortcutTargets = <StudioFeatureEntry, StudioFeatureEntry?>{
  StudioFeatureEntry.toolCaptions: StudioFeatureEntry.qaErase,
  StudioFeatureEntry.toolAudio: StudioFeatureEntry.audioLoudness,
  StudioFeatureEntry.toolErase: StudioFeatureEntry.qaErase,
  StudioFeatureEntry.toolHdr: StudioFeatureEntry.hdrColor,
  StudioFeatureEntry.toolTemplates: null,
  StudioFeatureEntry.toolPreview3d: StudioFeatureEntry.preview3d,
};

const workbenchDrawerEntries = <StudioFeatureEntry>[
  StudioFeatureEntry.aiExecution,
  StudioFeatureEntry.audioLoudness,
  StudioFeatureEntry.hdrColor,
  StudioFeatureEntry.preview3d,
  StudioFeatureEntry.qaErase,
  StudioFeatureEntry.collabConflict,
];

const settingsCenterEntries = <StudioFeatureEntry>[
  StudioFeatureEntry.devicePairing,
  StudioFeatureEntry.modelPacks,
  StudioFeatureEntry.hwCodec,
  StudioFeatureEntry.subscription,
  StudioFeatureEntry.cloudQuota,
  StudioFeatureEntry.localeA11y,
  StudioFeatureEntry.releaseCompliance,
];

bool isCreationHubEntry(StudioFeatureEntry entry) =>
    officialFeaturePlacement[entry] == StudioFeatureSurface.creationHub;

bool isSettingsCenterEntry(StudioFeatureEntry entry) =>
    officialFeaturePlacement[entry] == StudioFeatureSurface.settingsCenter;

/// Width at or below which the shell uses [StudioPlatformUxKind.mobileCompact].
const mobileCompactBreakpoint = 720.0;

/// Wide / medium / narrow desktop layout breakpoints from the 4.91 contract.
const workbenchWideBreakpoint = 1280.0;
const workbenchMediumBreakpoint = 960.0;

enum WorkbenchLayoutWidth { wide, medium, narrow, compact }

WorkbenchLayoutWidth layoutWidthFor(double width) {
  if (width < mobileCompactBreakpoint) return WorkbenchLayoutWidth.compact;
  if (width < workbenchMediumBreakpoint) return WorkbenchLayoutWidth.narrow;
  if (width < workbenchWideBreakpoint) return WorkbenchLayoutWidth.medium;
  return WorkbenchLayoutWidth.wide;
}

/// Platform-specific chrome, storage labels, and capability visibility.
final class StudioPlatformUxProfile {
  const StudioPlatformUxProfile({
    required this.kind,
    required this.interactionPlatform,
    required this.usesMetaModifier,
    required this.showDesktopPointerSplitters,
    required this.showShortcutBadges,
    required this.showBottomNavigation,
    required this.useLargeTouchCtas,
    required this.showLocalDraftDirectory,
    required this.showLocalModelAndHardwareCapabilities,
    required this.showWebBrowserDraftBanner,
    required this.showCrossDeviceHandoff,
    required this.stowNativeOnlyCapabilitiesInSettings,
    required this.draftStorageLabel,
    this.isWebHost = false,
  });

  final StudioPlatformUxKind kind;
  final ix.DesktopInteractionPlatform interactionPlatform;
  final bool usesMetaModifier;
  final bool showDesktopPointerSplitters;
  final bool showShortcutBadges;
  final bool showBottomNavigation;
  final bool useLargeTouchCtas;
  final bool showLocalDraftDirectory;
  final bool showLocalModelAndHardwareCapabilities;
  final bool showWebBrowserDraftBanner;
  final bool showCrossDeviceHandoff;
  final bool stowNativeOnlyCapabilitiesInSettings;
  final String draftStorageLabel;
  final bool isWebHost;

  String get primaryModifierLabel => usesMetaModifier ? '⌘' : 'Ctrl';

  /// Windows / Linux / Web place window controls on the trailing edge;
  /// macOS places them on the leading edge.
  bool get windowControlsOnTrailingEdge =>
      kind != StudioPlatformUxKind.macOSDesktop;

  String get platformDisplayLabel =>
      localizedPlatformDisplayLabel(StudioUiLocale.zhHans);

  String localizedPlatformDisplayLabel(StudioUiLocale locale) =>
      M64PlatformUxI18n(locale).platformLabelByName(
        kind.name,
        isWebHost: isWebHost,
      );

  String localizedDraftStorageLabel(StudioUiLocale locale) {
    final i18n = M64PlatformUxI18n(locale);
    if (showLocalDraftDirectory) return i18n.draftStorageLocalDirectory();
    if (isWebHost) return i18n.draftStorageBrowserIndexedDb();
    return i18n.draftStorageDeviceLocal();
  }

  /// Resolves a profile from the host, optional test overrides, and width.
  /// A width below [mobileCompactBreakpoint] (or iOS / Android) always
  /// yields [StudioPlatformUxKind.mobileCompact].
  factory StudioPlatformUxProfile.resolve({
    StudioPlatformUxKind? kindOverride,
    ix.DesktopInteractionPlatform? interactionOverride,
    TargetPlatform? targetPlatform,
    bool? isWeb,
    double? width,
  }) {
    final interaction = ix.detectDesktopInteractionPlatform(
      override: interactionOverride,
      targetPlatform: targetPlatform,
      isWeb: isWeb,
    );
    final web = isWeb ?? kIsWeb;
    final target = targetPlatform ?? defaultTargetPlatform;
    final compactOs =
        target == TargetPlatform.iOS || target == TargetPlatform.android;
    final compactWidth =
        width != null && width < mobileCompactBreakpoint;
    final kind =
        kindOverride ??
        (compactOs || compactWidth
            ? StudioPlatformUxKind.mobileCompact
            : web
            ? StudioPlatformUxKind.webDesktop
            : target == TargetPlatform.macOS
            ? StudioPlatformUxKind.macOSDesktop
            : target == TargetPlatform.windows
            ? StudioPlatformUxKind.windowsDesktop
            : StudioPlatformUxKind.linuxDesktop);
    return StudioPlatformUxProfile.forKind(
      kind,
      interaction: interaction,
      isWebHost: web,
    );
  }

  factory StudioPlatformUxProfile.forKind(
    StudioPlatformUxKind kind, {
    ix.DesktopInteractionPlatform? interaction,
    bool? isWebHost,
  }) {
    switch (kind) {
      case StudioPlatformUxKind.macOSDesktop:
        return StudioPlatformUxProfile(
          kind: kind,
          interactionPlatform:
              interaction ?? ix.DesktopInteractionPlatform.macOS,
          usesMetaModifier: true,
          showDesktopPointerSplitters: true,
          showShortcutBadges: true,
          showBottomNavigation: false,
          useLargeTouchCtas: false,
          showLocalDraftDirectory: true,
          showLocalModelAndHardwareCapabilities: true,
          showWebBrowserDraftBanner: false,
          showCrossDeviceHandoff: true,
          stowNativeOnlyCapabilitiesInSettings: false,
          draftStorageLabel: M64PlatformUxI18n.zhHans.draftStorageLocalDirectory(),
        );
      case StudioPlatformUxKind.windowsDesktop:
        return StudioPlatformUxProfile(
          kind: kind,
          interactionPlatform:
              interaction ?? ix.DesktopInteractionPlatform.windows,
          usesMetaModifier: false,
          showDesktopPointerSplitters: true,
          showShortcutBadges: true,
          showBottomNavigation: false,
          useLargeTouchCtas: false,
          showLocalDraftDirectory: true,
          showLocalModelAndHardwareCapabilities: true,
          showWebBrowserDraftBanner: false,
          showCrossDeviceHandoff: true,
          stowNativeOnlyCapabilitiesInSettings: false,
          draftStorageLabel: M64PlatformUxI18n.zhHans.draftStorageLocalDirectory(),
          isWebHost: false,
        );
      case StudioPlatformUxKind.linuxDesktop:
        return StudioPlatformUxProfile(
          kind: kind,
          interactionPlatform:
              interaction ?? ix.DesktopInteractionPlatform.linux,
          usesMetaModifier: false,
          showDesktopPointerSplitters: true,
          showShortcutBadges: true,
          showBottomNavigation: false,
          useLargeTouchCtas: false,
          showLocalDraftDirectory: true,
          showLocalModelAndHardwareCapabilities: true,
          showWebBrowserDraftBanner: false,
          showCrossDeviceHandoff: true,
          stowNativeOnlyCapabilitiesInSettings: false,
          draftStorageLabel: M64PlatformUxI18n.zhHans.draftStorageLocalDirectory(),
        );
      case StudioPlatformUxKind.webDesktop:
        final platform =
            interaction ?? ix.DesktopInteractionPlatform.webLinux;
        return StudioPlatformUxProfile(
          kind: kind,
          interactionPlatform: platform,
          usesMetaModifier: ix.usesMetaModifier(platform),
          showDesktopPointerSplitters: true,
          showShortcutBadges: true,
          showBottomNavigation: false,
          useLargeTouchCtas: false,
          showLocalDraftDirectory: false,
          showLocalModelAndHardwareCapabilities: false,
          showWebBrowserDraftBanner: true,
          showCrossDeviceHandoff: true,
          stowNativeOnlyCapabilitiesInSettings: true,
          draftStorageLabel: M64PlatformUxI18n.zhHans.draftStorageBrowserIndexedDb(),
          isWebHost: true,
        );
      case StudioPlatformUxKind.mobileCompact:
        final platform =
            interaction ?? ix.DesktopInteractionPlatform.webLinux;
        final webHost = isWebHost ?? false;
        return StudioPlatformUxProfile(
          kind: kind,
          interactionPlatform: platform,
          usesMetaModifier: ix.usesMetaModifier(platform),
          showDesktopPointerSplitters: false,
          showShortcutBadges: false,
          showBottomNavigation: true,
          useLargeTouchCtas: true,
          showLocalDraftDirectory: false,
          showLocalModelAndHardwareCapabilities: false,
          showWebBrowserDraftBanner: webHost,
          showCrossDeviceHandoff: false,
          stowNativeOnlyCapabilitiesInSettings: true,
          draftStorageLabel: webHost ? M64PlatformUxI18n.zhHans.draftStorageBrowserIndexedDb() : M64PlatformUxI18n.zhHans.draftStorageDeviceLocal(),
          isWebHost: webHost,
        );
    }
  }
}

String featureEntryTitle(StudioFeatureEntry entry) =>
    localizedFeatureEntryTitle(entry, StudioUiLocale.zhHans);

String localizedFeatureEntryTitle(
  StudioFeatureEntry entry,
  StudioUiLocale locale,
) => M64PlatformUxI18n(locale).featureEntryTitleByName(entry.name);

/// Inline platform UX status strip with dynamic 5-locale labels, dynamic
/// M47 palette tokens, and a permanent pure-technical LTR token guard.
class StudioPlatformUxSummaryStrip extends StatelessWidget {
  const StudioPlatformUxSummaryStrip({
    super.key,
    required this.profile,
  });

  final StudioPlatformUxProfile profile;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = M64PlatformUxI18n.of(context);
    final modifier = profile.usesMetaModifier ? 'Cmd' : 'Ctrl';
    return Material(
      key: const Key('m64_platform_ux_summary_strip'),
      color: Color(palette.surfaceRaised),
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              profile.localizedPlatformDisplayLabel(i18n.locale),
              style: TextStyle(
                color: Color(palette.textPrimary),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              profile.localizedDraftStorageLabel(i18n.locale),
              style: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 12,
              ),
            ),
            Directionality(
              key: const Key('m64_platform_ux_technical_ltr'),
              textDirection: TextDirection.ltr,
              child: Text(
                '${profile.kind.name} · $modifier',
                style: TextStyle(
                  color: Color(palette.accent),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const officialSceneEntries = <StudioFeatureEntry>[
  StudioFeatureEntry.sceneMarketing,
  StudioFeatureEntry.sceneDisplay,
  StudioFeatureEntry.sceneStory,
  StudioFeatureEntry.sceneScript,
];

/// Vertical scene ids already admitted in workbench_product_chrome.dart.
String sceneIdFor(StudioFeatureEntry entry) => switch (entry) {
  StudioFeatureEntry.sceneMarketing => 'marketing',
  StudioFeatureEntry.sceneDisplay => 'display',
  StudioFeatureEntry.sceneStory => 'story',
  StudioFeatureEntry.sceneScript => 'script',
  _ => 'video',
};
