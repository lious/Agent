/// Hub → A/B/C/D/E destination routing for the product shell.
/// Web-safe: no dart:io. UI routes only; does not invent draft protocols.
library;

import 'package:studio_editor_ui/studio_platform_ux.dart';

/// Shell-level destinations. These are UI routes, not draft kinds.
enum StudioShellDestination {
  /// A. Timeline workbench.
  workbench,

  /// B. Agent conversation workbench (confirm before writeback).
  agent,

  /// C. Scene / AI-script workflow page.
  sceneWorkflow,

  /// D. Cast crew presentation.
  castPlay,

  /// D. Murder-mystery presentation.
  murderPlay,

  /// E. Characters tool page (prefab lane + voice shell).
  characters,

  /// E. 3D preview tool surface.
  preview3dTool,

  /// Stay on hub (templates section, drafts, …).
  hub,
}

/// Maps a hub feature entry to its shell destination.
StudioShellDestination shellDestinationFor(StudioFeatureEntry entry) {
  switch (entry) {
    case StudioFeatureEntry.newVideoProject:
      return StudioShellDestination.workbench;
    case StudioFeatureEntry.imageEditErase:
    case StudioFeatureEntry.toolErase:
    case StudioFeatureEntry.toolAudio:
    case StudioFeatureEntry.toolHdr:
    case StudioFeatureEntry.toolCaptions:
      return StudioShellDestination.workbench;
    case StudioFeatureEntry.toolPreview3d:
      return StudioShellDestination.preview3dTool;
    case StudioFeatureEntry.toolCharacters:
      return StudioShellDestination.characters;
    case StudioFeatureEntry.toolTemplates:
    case StudioFeatureEntry.drafts:
      return StudioShellDestination.hub;
    case StudioFeatureEntry.aiScriptToFilm:
    case StudioFeatureEntry.sceneMarketing:
    case StudioFeatureEntry.sceneDisplay:
    case StudioFeatureEntry.sceneStory:
    case StudioFeatureEntry.sceneScript:
      return StudioShellDestination.sceneWorkflow;
    case StudioFeatureEntry.agentConversation:
      return StudioShellDestination.agent;
    case StudioFeatureEntry.castCrew:
      return StudioShellDestination.castPlay;
    case StudioFeatureEntry.murderMystery:
      return StudioShellDestination.murderPlay;
    case StudioFeatureEntry.aiExecution:
    case StudioFeatureEntry.audioLoudness:
    case StudioFeatureEntry.hdrColor:
    case StudioFeatureEntry.preview3d:
    case StudioFeatureEntry.qaErase:
    case StudioFeatureEntry.collabConflict:
      return StudioShellDestination.workbench;
    case StudioFeatureEntry.modelPacks:
    case StudioFeatureEntry.hwCodec:
    case StudioFeatureEntry.subscription:
    case StudioFeatureEntry.cloudQuota:
    case StudioFeatureEntry.localeA11y:
    case StudioFeatureEntry.releaseCompliance:
    case StudioFeatureEntry.devicePairing:
      return StudioShellDestination.hub;
    // crewPlay/mysteryPlay are intercepted in StudioDesktopShellApp.handleHubAction
    // to open PlayPresentationHostPage; keep exhaustive mapping as cast/murder peers.
    case StudioFeatureEntry.crewPlay:
      return StudioShellDestination.castPlay;
    case StudioFeatureEntry.mysteryPlay:
      return StudioShellDestination.murderPlay;
  }
}

/// Whether opening this entry should create/bind a draft before showing
/// the destination surface.
bool destinationNeedsDraft(StudioShellDestination destination) {
  switch (destination) {
    case StudioShellDestination.workbench:
    case StudioShellDestination.sceneWorkflow:
      return true;
    case StudioShellDestination.agent:
    case StudioShellDestination.castPlay:
    case StudioShellDestination.murderPlay:
    case StudioShellDestination.characters:
    case StudioShellDestination.preview3dTool:
    case StudioShellDestination.hub:
      return false;
  }
}
