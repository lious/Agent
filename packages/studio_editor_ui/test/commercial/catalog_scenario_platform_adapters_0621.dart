/// ADR 0621 — Non-executing adapter harness bindings for scenarioIds.
///
/// Android / iOS / Windows / macOS cannot run full-chain on this box
/// (Android emulator removed / no KVM; no iOS/Windows/macOS hosts here).
/// These maps bind kept catalog scenarioIds to intended runner entrypoints.
/// Do **not** mark platforms.executedFullChain until a green run is recorded.
library;

/// ScenarioIds implemented as full-chain on Linux in ADR 0619 + 0621.
const catalogExecutedLinuxScenarioIds = <String>{
  // 0619 pilot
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
  'timeline.scrubRuler.nearStart',
  'timeline.scrubRuler.firstQuarter',
  'timeline.scrubRuler.mid',
  'timeline.scrubRuler.thirdQuarter',
  'timeline.scrubRuler.nearEnd',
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
};

/// Same scenarioIds with web-specific asserts (0621 webDesktop pump).
const catalogExecutedWebScenarioIds = <String>{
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

/// Returns bound scenarioIds for a platform. [executed] is true only when
/// green full-chain runs exist for that platform in this ADR slice.
Set<String> catalogBoundScenarioIds(
  CatalogAdapterPlatform platform, {
  bool executedOnly = false,
}) {
  switch (platform) {
    case CatalogAdapterPlatform.linux:
      return catalogExecutedLinuxScenarioIds;
    case CatalogAdapterPlatform.web:
      return catalogExecutedWebScenarioIds;
    case CatalogAdapterPlatform.android:
      return executedOnly ? <String>{} : catalogAndroidBoundScenarioIds;
    case CatalogAdapterPlatform.ios:
      return executedOnly ? <String>{} : catalogIosBoundScenarioIds;
    case CatalogAdapterPlatform.windows:
      return executedOnly ? <String>{} : catalogWindowsBoundScenarioIds;
    case CatalogAdapterPlatform.macos:
      return executedOnly ? <String>{} : catalogMacosBoundScenarioIds;
  }
}
