/// DEV role-card / scene-marker / script-binding presentation.
/// Art-page component-interface binding for already-written crew/LARP
/// visual vocabulary. Not an 8L PlayRecipe, not schema v10, not RTC,
/// not a pixel widget tree, and not a FoundationApp four-zone rewrite.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'play_session.dart';

/// Official role-card bible slots named by the crew/LARP design page:
/// 动机、关系、口音、动作、情绪弧线.
const officialRoleCardBibleSlots = [
  'motive',
  'relationship',
  'accent',
  'action',
  'emotionArc',
];

const playFullScriptHidden = 'PLAY_FULL_SCRIPT_HIDDEN';
const playMysteryTruthHidden = 'PLAY_MYSTERY_TRUTH_HIDDEN';
const playPrivateClueHidden = 'PLAY_PRIVATE_CLUE_HIDDEN';
const playScriptBindingDrift = 'PLAY_SCRIPT_BINDING_DRIFT';
const playSilentOverwriteForbidden = 'PLAY_SILENT_OVERWRITE_FORBIDDEN';
const playRoleJoinIsNotConsent = 'PLAY_ROLE_JOIN_IS_NOT_CONSENT';
const playUnknownCharacter = 'PLAY_UNKNOWN_CHARACTER';

/// Audience already named by the design page and v1.9 play-mode addenda.
enum PlayPresentationAudience {
  crewDirector,
  crewPerformer,
  mysteryGm,
  mysteryPlayer,
  mysteryPublicScreen,
}

final class PlayPresentationViewer {
  PlayPresentationViewer({required this.audience, this.characterId}) {
    if ((audience == PlayPresentationAudience.crewPerformer ||
            audience == PlayPresentationAudience.mysteryPlayer) &&
        (characterId == null || characterId!.isEmpty)) {
      throw const StudioException(playUnknownCharacter, 'characterId');
    }
    if (characterId != null) requireId(characterId!);
  }

  final PlayPresentationAudience audience;
  final String? characterId;

  bool get seesFullScript =>
      audience == PlayPresentationAudience.crewDirector ||
      audience == PlayPresentationAudience.mysteryGm;

  bool get seesMysteryTruth => audience == PlayPresentationAudience.mysteryGm;

  bool get seesOtherRolePages =>
      audience == PlayPresentationAudience.crewDirector ||
      audience == PlayPresentationAudience.mysteryGm;

  bool get isPublicScreen =>
      audience == PlayPresentationAudience.mysteryPublicScreen;
}

enum PlaySceneMarkerKind { scene, shot, spaceCard, propTag, publishedClue }

final class PlayRoleCard {
  PlayRoleCard({
    required this.characterId,
    required this.name,
    required this.scriptVersionId,
    required Map<String, String> bibleSlots,
    required this.sides,
    required this.showsFullScript,
    required this.showsMysteryTruth,
    Map<String, String> privateNotes = const {},
  }) : bibleSlots = Map.unmodifiable(bibleSlots),
       privateNotes = Map.unmodifiable(privateNotes);

  final String characterId, name, scriptVersionId;
  final Map<String, String> bibleSlots;
  final String sides;
  final bool showsFullScript, showsMysteryTruth;
  final Map<String, String> privateNotes;
  bool get portraitReuseConsentGranted => false;
  bool get voiceReuseConsentGranted => false;
  bool get isSecondDriftingScript => false;
}

final class PlaySceneMarker {
  PlaySceneMarker({
    required this.kind,
    required this.id,
    required this.title,
    required this.isPublic,
    this.sceneId,
    List<String> shotIds = const [],
    this.body = '',
  }) : shotIds = List.unmodifiable(shotIds);

  final PlaySceneMarkerKind kind;
  final String id, title;
  final String? sceneId;
  final List<String> shotIds;
  final String body;
  final bool isPublic;
}

final class PlayScriptBinding {
  PlayScriptBinding({required this.scriptVersionId, required this.locked});

  final String scriptVersionId;
  final bool locked;
  bool get derivedFromSameVersion => true;
  bool get isSecondDriftingScript => false;
  bool get silentlyOverwritesLockedScript => false;
  bool get autoAcceptsStaleVersion => false;
}

final class PlayVisualPresentation {
  PlayVisualPresentation({
    required this.binding,
    required List<PlayRoleCard> roleCards,
    required List<PlaySceneMarker> sceneMarkers,
    required this.callSheet,
    required this.shotList,
  }) : roleCards = List.unmodifiable(roleCards),
       sceneMarkers = List.unmodifiable(sceneMarkers);

  final PlayScriptBinding binding;
  final List<PlayRoleCard> roleCards;
  final List<PlaySceneMarker> sceneMarkers;
  final String callSheet, shotList;
  bool get playRecipeInvented => false;
  bool get i038Opened => false;
  bool get schemaV10Merged => false;
  bool get rtcOpened => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  bool get lookThreeViewReopened => false;
  int get documentWrites => 0;
  int get userVersion => 9;
}

/// Art-page DEV binding for role cards, scene markers, and script binding.
final class PlayVisualVocabulary {
  const PlayVisualVocabulary();

  PlayVisualPresentation present({
    required ScriptVersion script,
    required WorkPackage pack,
    required PlayPresentationViewer viewer,
    List<SpaceCard> spaces = const [],
    List<PropTag> props = const [],
    List<MysteryClue> clues = const [],
    String? mysteryTruth,
  }) {
    if (pack.scriptVersionId != script.id) {
      throw StudioException(playScriptBindingDrift, pack.scriptVersionId);
    }
    final binding = PlayScriptBinding(
      scriptVersionId: script.id,
      locked: script.locked,
    );
    return PlayVisualPresentation(
      binding: binding,
      roleCards: roleCards(
        script: script,
        pack: pack,
        viewer: viewer,
        mysteryTruth: mysteryTruth,
      ),
      sceneMarkers: sceneMarkers(
        script: script,
        viewer: viewer,
        spaces: spaces,
        props: props,
        clues: clues,
      ),
      callSheet: pack.callSheet,
      shotList: pack.shotList,
    );
  }

  List<PlayRoleCard> roleCards({
    required ScriptVersion script,
    required WorkPackage pack,
    required PlayPresentationViewer viewer,
    String? mysteryTruth,
  }) {
    _requireBound(script, pack);
    if (viewer.isPublicScreen) return const [];
    final ids = [for (final character in script.characters) character.id];
    if (viewer.characterId != null && !ids.contains(viewer.characterId)) {
      throw StudioException(playUnknownCharacter, viewer.characterId!);
    }
    final visible = viewer.seesOtherRolePages ? ids : [viewer.characterId!];
    return [
      for (final id in visible)
        roleCard(
          script: script,
          pack: pack,
          viewer: viewer,
          characterId: id,
          mysteryTruth: mysteryTruth,
        ),
    ];
  }

  PlayRoleCard roleCard({
    required ScriptVersion script,
    required WorkPackage pack,
    required PlayPresentationViewer viewer,
    required String characterId,
    String? mysteryTruth,
  }) {
    _requireBound(script, pack);
    if (viewer.isPublicScreen) {
      throw const StudioException(playMysteryTruthHidden, 'roleCard');
    }
    if (!viewer.seesOtherRolePages && viewer.characterId != characterId) {
      throw StudioException(playMysteryTruthHidden, characterId);
    }
    final character = script.characters.cast<PlayCharacter?>().firstWhere(
      (item) => item!.id == characterId,
      orElse: () => null,
    );
    if (character == null) {
      throw StudioException(playUnknownCharacter, characterId);
    }
    final cited = Map<String, String>.from(pack.bible[characterId] ?? {});
    final official = <String, String>{
      for (final key in officialRoleCardBibleSlots)
        if (cited.containsKey(key)) key: cited[key]!,
    };
    final privateNotes = <String, String>{
      if (viewer.seesMysteryTruth)
        for (final entry in cited.entries)
          if (!officialRoleCardBibleSlots.contains(entry.key))
            entry.key: entry.value,
    };
    if (viewer.seesMysteryTruth &&
        mysteryTruth != null &&
        mysteryTruth.isNotEmpty) {
      privateNotes['mysteryTruth'] = mysteryTruth;
    }
    return PlayRoleCard(
      characterId: character.id,
      name: character.name,
      scriptVersionId: script.id,
      bibleSlots: official,
      sides: pack.sides[characterId] ?? '',
      showsFullScript: viewer.seesFullScript,
      showsMysteryTruth: viewer.seesMysteryTruth,
      privateNotes: privateNotes,
    );
  }

  List<PlaySceneMarker> sceneMarkers({
    required ScriptVersion script,
    required PlayPresentationViewer viewer,
    List<SpaceCard> spaces = const [],
    List<PropTag> props = const [],
    List<MysteryClue> clues = const [],
  }) {
    final shotsByScene = <String, List<String>>{};
    for (final shot in script.shots) {
      shotsByScene.putIfAbsent(shot.sceneId, () => []).add(shot.id);
    }
    final markers = <PlaySceneMarker>[
      for (final scene in script.scenes)
        PlaySceneMarker(
          kind: PlaySceneMarkerKind.scene,
          id: scene.id,
          title: scene.title,
          isPublic: !viewer.isPublicScreen || viewer.seesMysteryTruth,
          shotIds: shotsByScene[scene.id] ?? const [],
        ),
      for (final shot in script.shots)
        PlaySceneMarker(
          kind: PlaySceneMarkerKind.shot,
          id: shot.id,
          title: shot.title,
          sceneId: shot.sceneId,
          isPublic: !viewer.isPublicScreen || viewer.seesMysteryTruth,
          shotIds: [shot.id],
        ),
      for (final space in spaces)
        PlaySceneMarker(
          kind: PlaySceneMarkerKind.spaceCard,
          id: space.id,
          title: space.title,
          body: space.body,
          isPublic: true,
        ),
      for (final prop in props)
        PlaySceneMarker(
          kind: PlaySceneMarkerKind.propTag,
          id: prop.id,
          title: prop.label,
          sceneId: prop.spaceId,
          isPublic: true,
        ),
    ];
    for (final clue in clues) {
      final assignedToViewer =
          viewer.characterId != null && clue.characterId == viewer.characterId;
      final visible =
          viewer.seesMysteryTruth || clue.published || assignedToViewer;
      if (!visible) continue;
      markers.add(
        PlaySceneMarker(
          kind: PlaySceneMarkerKind.publishedClue,
          id: clue.id,
          title: clue.title,
          body: clue.body,
          sceneId: clue.spaceId,
          isPublic: clue.published,
        ),
      );
    }
    if (viewer.isPublicScreen) {
      return [
        for (final marker in markers)
          if (marker.isPublic) marker,
      ];
    }
    return markers;
  }

  PlayScriptBinding scriptBinding({
    required ScriptVersion script,
    required WorkPackage pack,
  }) {
    _requireBound(script, pack);
    return PlayScriptBinding(scriptVersionId: script.id, locked: script.locked);
  }

  void refuseFullScript(PlayPresentationViewer viewer) {
    if (!viewer.seesFullScript) {
      throw const StudioException(playFullScriptHidden, 'script');
    }
  }

  void refuseMysteryTruth(PlayPresentationViewer viewer) {
    if (!viewer.seesMysteryTruth) {
      throw const StudioException(playMysteryTruthHidden, 'truth');
    }
  }

  void refusePrivateClueOnPublicBoard() {
    throw const StudioException(playPrivateClueHidden, 'publicBoard');
  }

  void refuseSecondDriftingScript() {
    throw const StudioException(playScriptBindingDrift, 'bible');
  }

  void refuseSilentOverwrite(PlayScriptBinding binding) {
    if (binding.locked) {
      throw const StudioException(playSilentOverwriteForbidden, 'script');
    }
  }

  void refuseRoleJoinAsConsent() {
    throw const StudioException(playRoleJoinIsNotConsent, 'role');
  }

  void refuseStoryEventAsNle() {
    throw const StudioException('PLAY_UNSUPPORTED_PROPOSAL', 'story-event');
  }

  void _requireBound(ScriptVersion script, WorkPackage pack) {
    if (pack.scriptVersionId != script.id) {
      throw StudioException(playScriptBindingDrift, pack.scriptVersionId);
    }
  }
}
