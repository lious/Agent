/// ADR 0621/0622 — Non-executing adapter harness bindings for scenarioIds.
///
/// Android / iOS / Windows / macOS cannot run full-chain on this box
/// (Android emulator removed / no KVM; no iOS/Windows/macOS hosts here).
/// These maps bind kept catalog scenarioIds to intended runner entrypoints.
/// Do **not** mark platforms.executedFullChain until a green run is recorded.
///
/// ADR 0622: scrub fraction clones removed from executed set; web VM
/// kindOverride simulations are listed separately and are NOT Web runtime.
library;

/// ScenarioIds implemented as full-chain on Linux (0619 rework + 0621 + 0622).
const catalogExecutedLinuxScenarioIds = <String>{
  // 0619 pilot (after ADR 0622 scrub demote)
  'drawer.open.collabConflict',
  'drawer.open.aiExecution',
  'drawer.open.audioLoudness',
  'drawer.open.hdrColor',
  'drawer.open.preview3d',
  'drawer.open.qaErase',
  'settings.open.modelPacks',
  'settings.open.hwCodec',
  'settings.open.subscription',
  'settings.open.cloudQuota',
  'settings.open.localeA11y',
  'settings.open.releaseCompliance',
  'timeline.scrubRuler.mid',
  'media.insert.incrementsClips',
  'shell.editingBay.open.modelPackManager',
  'settings.a11y.selectLocale.en',
  'settings.a11y.selectLocale.ar',
  'settings.compliance.selectRegion.us',
  'hub.tool.open.captions',
  // 0621 batch
  'hub.openDraft.draft-demo-1',
  'hub.duplicateDraft.draft-demo-1',
  'hub.searchDraft.draft-demo-1',
  'hub.chrome.scenes-toggle',
  'hub.chrome.startBlank',
  'hub.tool.open.audio',
  'hub.tool.open.erase',
  'hub.tool.open.hdr',
  'hub.tool.open.templates',
  'timeline.play.toggle',
  'timeline.frameStep.forward',
  'timeline.frameStep.back',
  'timeline.markIn.atPlayhead',
  'timeline.markOut.atPlayhead',
  // 0622 batch
  'settings.close.after.modelPacks',
  'settings.close.after.hwCodec',
  'settings.close.after.subscription',
  'settings.close.after.cloudQuota',
  'settings.close.after.localeA11y',
  'settings.close.after.releaseCompliance',
  'drawer.switch.collabConflict_to_aiExecution',
  'drawer.switch.aiExecution_to_audioLoudness',
  'drawer.switch.audioLoudness_to_hdrColor',
  'drawer.switch.hdrColor_to_preview3d',
  'drawer.switch.preview3d_to_qaErase',
  'drawer.switch.qaErase_to_collabConflict',
  'hub.renameDraft.draft-demo-1',
  'hub.deleteDraftConfirm.draft-demo-1',
  'hub.chrome.newDraft',
  'settings.a11y.selectLocale.zh-Hans',
  'settings.a11y.selectLocale.ja',
  'settings.a11y.selectLocale.es',
  'settings.compliance.selectRegion.cn',
  'settings.compliance.selectRegion.eu',
  'settings.compliance.selectRegion.uk',
  'settings.compliance.selectRegion.jp',
  'shell.editingBay.open.aiExecution',
  'shell.editingBay.open.collabConflict',
  'shell.editingBay.open.audioLoudness',
  'shell.editingBay.open.hdrColor',
  'shell.editingBay.open.preview3d',
  'shell.editingBay.open.qaErase',
};

/// ADR 0622 — VM webDesktop *simulation* only (not Web runtime executed).
const catalogWebChromeWidgetSimulationScenarioIds = <String>{
  'hub.openDraft.draft-demo-1',
  'hub.duplicateDraft.draft-demo-1',
  'hub.searchDraft.draft-demo-1',
  'hub.chrome.scenes-toggle',
  'hub.chrome.startBlank',
  'hub.tool.open.audio',
  'timeline.play.toggle',
  'timeline.frameStep.forward',
  'timeline.frameStep.back',
  'timeline.markIn.atPlayhead',
  'timeline.markOut.atPlayhead',
};

/// Web runtime executedFullChain — empty until chrome platform run is green.
const catalogExecutedWebScenarioIds = <String>{};

/// Bound for future Android instrumentation / integration_test — not executed.
const catalogAndroidBoundScenarioIds = catalogExecutedLinuxScenarioIds;

/// Bound for future iOS — not executed.
const catalogIosBoundScenarioIds = catalogExecutedLinuxScenarioIds;

/// Bound for future Windows desktop — not executed.
const catalogWindowsBoundScenarioIds = catalogExecutedLinuxScenarioIds;

/// Bound for future macOS desktop — not executed.
const catalogMacosBoundScenarioIds = catalogExecutedLinuxScenarioIds;

enum CatalogAdapterPlatform {
  linux,
  web,
  android,
  ios,
  windows,
  macos,
}

Set<String> catalogBoundScenarioIdsFor(CatalogAdapterPlatform platform) =>
    switch (platform) {
      CatalogAdapterPlatform.linux => catalogExecutedLinuxScenarioIds,
      CatalogAdapterPlatform.web => catalogWebChromeWidgetSimulationScenarioIds,
      CatalogAdapterPlatform.android => catalogAndroidBoundScenarioIds,
      CatalogAdapterPlatform.ios => catalogIosBoundScenarioIds,
      CatalogAdapterPlatform.windows => catalogWindowsBoundScenarioIds,
      CatalogAdapterPlatform.macos => catalogMacosBoundScenarioIds,
    };

bool catalogPlatformMarksExecuted(CatalogAdapterPlatform platform) =>
    platform == CatalogAdapterPlatform.linux;
