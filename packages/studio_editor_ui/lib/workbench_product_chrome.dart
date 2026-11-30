import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// DEV component interface for the already-planned finished workbench
/// chrome (§1 four zones, 8H/8J entries and shot list, 12D). This is
/// not a Flutter widget tree, not a FoundationApp rewrite, and not a
/// claim that the Linux command workbench is finished product UI.
const zoneRegionMissing = 'ZONE_REGION_MISSING';
const commandWorkbenchZoneForbidden = 'COMMAND_WORKBENCH_ZONE_FORBIDDEN';
const shotListFieldMissing = 'SHOT_LIST_FIELD_MISSING';
const agentImplicitAuthority = 'AGENT_IMPLICIT_AUTHORITY';
const unconfirmedPaidStart = 'UNCONFIRMED_PAID_START';

/// Official zone order from §1, plus the persistent session sidebar.
const officialZoneOrder = <String>[
  'sessionSidebar',
  'briefScript',
  'storyboardCandidates',
  'timelineCanvas',
  'exportArchive',
];

const commandWorkbenchZones = <String>{'timelineCanvas', 'exportArchive'};

const officialShotListFields = <String>[
  'purpose',
  'character',
  'action',
  'mediaRoute',
  'timeBudget',
  'sound',
  'factSource',
];

const officialVerticalWorkbenchEntries = <String>[
  'marketing',
  'display',
  'story',
  'script',
];

const requiredRegionsByZone = <String, List<String>>{
  'sessionSidebar': ['session', 'progressPhase', 'agentSuggestion'],
  'briefScript': ['briefForm', 'scriptEntry'],
  'storyboardCandidates': ['candidateShelf', 'shotList', 'approval'],
  'timelineCanvas': [
    'commandWorkbench',
    'inspector',
    'timelineListAlternative',
    'imageCanvas',
  ],
  'exportArchive': ['save', 'export', 'confirm', 'cancel'],
};

final class WorkbenchRegion {
  const WorkbenchRegion({
    required this.id,
    required this.zone,
    this.messageKey,
    this.commandWorkbench = false,
    this.autoAppliesAgentSuggestion = false,
    this.announcePerToken = false,
  });

  final String id, zone;
  final String? messageKey;
  final bool commandWorkbench, autoAppliesAgentSuggestion, announcePerToken;
}

final class ShotListEntry {
  const ShotListEntry({
    required this.id,
    required this.fields,
    this.confirmed = false,
  });

  final String id;
  final Map<String, String> fields;
  final bool confirmed;
}

final class WorkbenchProductChrome {
  WorkbenchProductChrome({
    required List<WorkbenchRegion> regions,
    List<ShotListEntry> shots = const [],
    List<String> verticalEntries = officialVerticalWorkbenchEntries,
    this.reducedMotion = true,
  }) : regions = List.unmodifiable(regions),
       shots = List.unmodifiable(shots),
       verticalEntries = List.unmodifiable(verticalEntries) {
    _validateLayout();
    if (this.regions.any((r) => r.autoAppliesAgentSuggestion)) {
      throw const StudioException(agentImplicitAuthority, 'agentSuggestion');
    }
  }

  final List<WorkbenchRegion> regions;
  final List<ShotListEntry> shots;
  final List<String> verticalEntries;
  final bool reducedMotion;

  bool get foundationAppRewritten => false;
  bool get finishedProductUiClaimed => false;
  bool get playRecipeInvented => false;
  bool get schemaV10Merged => false;
  bool get i055MarkedComplete => false;
  bool get i061MarkedComplete => false;
  bool get v026GltfPreviewClaimed => false;
  bool get nerfOr3dgsOpened => false;
  bool get realDeviceScreenReaderClaimed => false;
  bool get paidApiCalled => false;
  int get userVersion => 9;

  void _validateLayout() {
    final idsByZone = <String, Set<String>>{};
    for (final region in regions) {
      if (!officialZoneOrder.contains(region.zone)) {
        throw StudioException('INVALID_ID', region.zone);
      }
      idsByZone.putIfAbsent(region.zone, () => <String>{}).add(region.id);
      if (region.commandWorkbench &&
          !commandWorkbenchZones.contains(region.zone)) {
        throw StudioException(commandWorkbenchZoneForbidden, region.zone);
      }
    }
    for (final zone in officialZoneOrder) {
      final have = idsByZone[zone] ?? const <String>{};
      for (final required in requiredRegionsByZone[zone]!) {
        if (!have.contains(required)) {
          throw StudioException(zoneRegionMissing, '$zone/$required');
        }
      }
    }
    for (final shot in shots) {
      for (final field in officialShotListFields) {
        final value = shot.fields[field];
        if (value == null || value.isEmpty) {
          throw StudioException(shotListFieldMissing, '${shot.id}.$field');
        }
      }
    }
    for (final entry in verticalEntries) {
      if (!officialVerticalWorkbenchEntries.contains(entry)) {
        throw StudioException('INVALID_ID', entry);
      }
    }
  }

  /// Starts a paid phase only after every listed shot is user-confirmed.
  void requestPaidStart() {
    if (shots.isEmpty || shots.any((s) => !s.confirmed)) {
      throw const StudioException(unconfirmedPaidStart, 'shotList');
    }
  }

  /// 12D visual-language obligations on the declared product chrome.
  void auditVisualLanguage({
    List<ChromeSurface>? chrome,
    double typeScale = maxTypeScale,
    double actionSurfaceWidth = 320,
  }) {
    WorkbenchVisualAuditor().audit(
      chrome ?? officialCommandWorkbenchChrome(reducedMotion: reducedMotion),
      reducedMotion: reducedMotion,
      typeScale: typeScale,
      actionSurfaceWidth: actionSurfaceWidth,
    );
  }
}

/// Declared DEV catalog covering every required product-chrome region.
List<WorkbenchRegion> officialProductChromeRegions({
  bool autoApplyAgent = false,
}) {
  return [
    const WorkbenchRegion(
      id: 'session',
      zone: 'sessionSidebar',
      messageKey: 'workbench.session',
    ),
    const WorkbenchRegion(
      id: 'progressPhase',
      zone: 'sessionSidebar',
      messageKey: 'workbench.progressPhase',
    ),
    WorkbenchRegion(
      id: 'agentSuggestion',
      zone: 'sessionSidebar',
      messageKey: 'workbench.agentSuggestion',
      autoAppliesAgentSuggestion: autoApplyAgent,
    ),
    const WorkbenchRegion(
      id: 'briefForm',
      zone: 'briefScript',
      messageKey: 'workbench.briefForm',
    ),
    const WorkbenchRegion(
      id: 'scriptEntry',
      zone: 'briefScript',
      messageKey: 'workbench.scriptEntry',
    ),
    const WorkbenchRegion(
      id: 'candidateShelf',
      zone: 'storyboardCandidates',
      messageKey: 'workbench.candidateShelf',
    ),
    const WorkbenchRegion(
      id: 'shotList',
      zone: 'storyboardCandidates',
      messageKey: 'workbench.shotList',
    ),
    const WorkbenchRegion(
      id: 'approval',
      zone: 'storyboardCandidates',
      messageKey: 'workbench.approval',
    ),
    const WorkbenchRegion(
      id: 'commandWorkbench',
      zone: 'timelineCanvas',
      messageKey: 'workbench.commandWorkbench',
      commandWorkbench: true,
    ),
    const WorkbenchRegion(
      id: 'inspector',
      zone: 'timelineCanvas',
      messageKey: 'workbench.inspector',
    ),
    const WorkbenchRegion(
      id: 'timelineListAlternative',
      zone: 'timelineCanvas',
      messageKey: 'workbench.timelineListAlternative',
    ),
    const WorkbenchRegion(
      id: 'imageCanvas',
      zone: 'timelineCanvas',
      messageKey: 'workbench.imageCanvas',
    ),
    const WorkbenchRegion(
      id: 'save',
      zone: 'exportArchive',
      messageKey: 'workbench.saveManaged',
    ),
    const WorkbenchRegion(
      id: 'export',
      zone: 'exportArchive',
      messageKey: 'workbench.export',
    ),
    const WorkbenchRegion(
      id: 'confirm',
      zone: 'exportArchive',
      messageKey: 'workbench.confirm',
    ),
    const WorkbenchRegion(
      id: 'cancel',
      zone: 'exportArchive',
      messageKey: 'workbench.cancel',
    ),
  ];
}

List<ShotListEntry> officialShotListFixture({required bool confirmed}) {
  return [
    ShotListEntry(
      id: 'shot-1',
      confirmed: confirmed,
      fields: const {
        'purpose': 'hero',
        'character': 'lead',
        'action': 'turn',
        'mediaRoute': 'i2v',
        'timeBudget': '4s',
        'sound': 'vo',
        'factSource': 'confirmed-label',
      },
    ),
  ];
}
