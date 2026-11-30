import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_play/play_visual_vocabulary.dart';
import 'package:studio_play/play_session.dart';
import 'package:test/test.dart';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

ScriptVersion script() => ScriptVersion(
  id: 'script-v1',
  number: 1,
  scenes: [
    PlayScene(
      id: 'scene-1',
      title: 'Platform',
      body: 'Hero waits for the last train. Secret clause stays in the full script.',
      characterIds: const ['hero'],
    ),
    PlayScene(
      id: 'scene-2',
      title: 'Office',
      body: 'Rival files a report.',
      characterIds: const ['rival'],
    ),
  ],
  characters: [
    PlayCharacter(
      id: 'hero',
      name: 'Hero',
      bible: const {'motive': 'cite:scene-1'},
    ),
    PlayCharacter(
      id: 'rival',
      name: 'Rival',
      bible: const {'motive': 'cite:scene-2'},
    ),
  ],
  shots: [
    PlayShot(id: 'shot-1a', sceneId: 'scene-1', title: 'Wide platform'),
    PlayShot(id: 'shot-2a', sceneId: 'scene-2', title: 'Office desk'),
  ],
);

WorkPackage pack() => WorkPackage(
  scriptVersionId: 'script-v1',
  callSheet: '03 场通告',
  shotList: '02 镜',
  sides: const {
    'hero': 'scene-1: Hero waits for the last train.',
    'rival': 'scene-2: Rival files a report.',
  },
  bible: const {
    'hero': {
      'motive': 'cite:scene-1',
      'relationship': 'cite:scene-1',
      'accent': 'cite:scene-1',
      'action': 'cite:scene-1',
      'emotionArc': 'cite:scene-1',
      'secret': 'Hidden invoice',
    },
    'rival': {'motive': 'cite:scene-2', 'secret': 'Rival files first'},
  },
);

final hero = PlayPresentationViewer(
  audience: PlayPresentationAudience.crewPerformer,
  characterId: 'hero',
);
final director = PlayPresentationViewer(
  audience: PlayPresentationAudience.crewDirector,
);
final gm = PlayPresentationViewer(audience: PlayPresentationAudience.mysteryGm);
final player = PlayPresentationViewer(
  audience: PlayPresentationAudience.mysteryPlayer,
  characterId: 'hero',
);
final publicScreen = PlayPresentationViewer(
  audience: PlayPresentationAudience.mysteryPublicScreen,
);

void expectClosed(PlayVisualPresentation presented) {
  expect(presented.playRecipeInvented, isFalse);
  expect(presented.i038Opened, isFalse);
  expect(presented.schemaV10Merged, isFalse);
  expect(presented.rtcOpened, isFalse);
  expect(presented.widgetTreeInvented, isFalse);
  expect(presented.semanticTreeWidgetInvented, isFalse);
  expect(presented.foundationAppRewritten, isFalse);
  expect(presented.lookThreeViewReopened, isFalse);
  expect(presented.documentWrites, 0);
  expect(presented.userVersion, 9);
  expect(presented.binding.isSecondDriftingScript, isFalse);
  expect(presented.binding.autoAcceptsStaleVersion, isFalse);
}

void main() {
  const vocab = PlayVisualVocabulary();

  test('performer role card shows official bible slots and own sides, not the full script', () {
    final presented = vocab.present(
      script: script(),
      pack: pack(),
      viewer: hero,
    );
    expect(presented.roleCards, hasLength(1));
    final card = presented.roleCards.single;
    expect(card.characterId, 'hero');
    expect(card.bibleSlots.keys, officialRoleCardBibleSlots);
    expect(card.bibleSlots['motive'], 'cite:scene-1');
    expect(card.sides, contains('scene-1'));
    expect(card.sides, isNot(contains('scene-2')));
    expect(card.sides, isNot(contains('Secret clause')));
    expect(card.privateNotes, isEmpty);
    expect(card.showsFullScript, isFalse);
    expect(card.isSecondDriftingScript, isFalse);
    expect(card.portraitReuseConsentGranted, isFalse);
    expect(card.voiceReuseConsentGranted, isFalse);
    expect(presented.callSheet, '03 场通告');
    expect(presented.shotList, '02 镜');
    expect(
      presented.sceneMarkers
          .where((m) => m.kind == PlaySceneMarkerKind.scene)
          .map((m) => m.id),
      containsAll(['scene-1', 'scene-2']),
    );
    expectClosed(presented);
    expect(() => vocab.refuseFullScript(hero), failsCode(playFullScriptHidden));
    expect(
      () => vocab.roleCard(
        script: script(),
        pack: pack(),
        viewer: hero,
        characterId: 'rival',
      ),
      failsCode(playMysteryTruthHidden),
    );
  });

  test('mystery public screen has no role pages, no truth, and no unpublished clues', () {
    final clues = [
      MysteryClue(
        id: 'clue-private',
        title: 'Ledger',
        body: 'Ledger dated April 3',
        thumbnail: 'thumb-private',
        characterId: 'hero',
        spaceId: 'study',
      ),
      MysteryClue(
        id: 'clue-public',
        title: 'Blackout',
        body: 'Lights go out',
        thumbnail: 'thumb-public',
        spaceId: 'study',
      )..published = true,
    ];
    final presented = vocab.present(
      script: script(),
      pack: pack(),
      viewer: publicScreen,
      spaces: [SpaceCard(id: 'study', title: 'Study', body: 'A dark study')],
      props: [PropTag(id: 'box', spaceId: 'study', label: 'Locked box')],
      clues: clues,
      mysteryTruth: 'The rival filed the invoice',
    );
    expect(presented.roleCards, isEmpty);
    expect(
      presented.sceneMarkers.map((m) => m.id),
      containsAll(['study', 'box', 'clue-public']),
    );
    expect(
      presented.sceneMarkers.map((m) => m.id),
      isNot(contains('clue-private')),
    );
    expect(presented.sceneMarkers.every((m) => m.isPublic), isTrue);
    expectClosed(presented);
    expect(
      () => vocab.refuseMysteryTruth(publicScreen),
      failsCode(playMysteryTruthHidden),
    );
    expect(
      vocab.refusePrivateClueOnPublicBoard,
      failsCode(playPrivateClueHidden),
    );
    expect(
      () => vocab.roleCard(
        script: script(),
        pack: pack(),
        viewer: publicScreen,
        characterId: 'hero',
      ),
      failsCode(playMysteryTruthHidden),
    );
  });

  test('mystery player sees only their own role card; GM may see all pages and truth', () {
    final playerView = vocab.present(
      script: script(),
      pack: pack(),
      viewer: player,
      mysteryTruth: 'The rival filed the invoice',
    );
    expect(playerView.roleCards.map((c) => c.characterId), ['hero']);
    expect(playerView.roleCards.single.showsMysteryTruth, isFalse);
    expect(playerView.roleCards.single.privateNotes, isEmpty);

    final gmView = vocab.present(
      script: script(),
      pack: pack(),
      viewer: gm,
      mysteryTruth: 'The rival filed the invoice',
    );
    expect(
      gmView.roleCards.map((c) => c.characterId),
      containsAll(['hero', 'rival']),
    );
    expect(gmView.roleCards.first.showsMysteryTruth, isTrue);
    expect(gmView.roleCards.first.privateNotes['secret'], 'Hidden invoice');
    expect(
      gmView.roleCards.first.privateNotes['mysteryTruth'],
      'The rival filed the invoice',
    );
    expectClosed(playerView);
    expectClosed(gmView);
  });

  test('script binding cites the version and refuses drift, silent overwrite, and auto-accept', () {
    final presented = vocab.present(
      script: script(),
      pack: pack(),
      viewer: director,
    );
    expect(presented.binding.scriptVersionId, 'script-v1');
    expect(presented.binding.derivedFromSameVersion, isTrue);
    expect(presented.binding.isSecondDriftingScript, isFalse);
    expect(presented.binding.autoAcceptsStaleVersion, isFalse);
    expect(vocab.refuseSecondDriftingScript, failsCode(playScriptBindingDrift));
    final locked = script()..locked = true;
    final bound = vocab.scriptBinding(script: locked, pack: pack());
    expect(
      () => vocab.refuseSilentOverwrite(bound),
      failsCode(playSilentOverwriteForbidden),
    );
    expect(
      () => vocab.present(
        script: script(),
        pack: WorkPackage(
          scriptVersionId: 'script-v2',
          callSheet: '',
          shotList: '',
          sides: const {},
          bible: const {},
        ),
        viewer: director,
      ),
      failsCode(playScriptBindingDrift),
    );
    expectClosed(presented);
  });

  test('joining a role is not portrait or voice consent; story events are not NLE commands', () {
    final card = vocab.roleCard(
      script: script(),
      pack: pack(),
      viewer: hero,
      characterId: 'hero',
    );
    expect(card.portraitReuseConsentGranted, isFalse);
    expect(card.voiceReuseConsentGranted, isFalse);
    expect(vocab.refuseRoleJoinAsConsent, failsCode(playRoleJoinIsNotConsent));
    expect(vocab.refuseStoryEventAsNle, failsCode('PLAY_UNSUPPORTED_PROPOSAL'));
    expect(
      () => StoryEvent(
        id: 'evt-1',
        kind: 'NLE.SetMarkers',
        actId: 'act-1',
        visibility: 'public',
        summary: 'disguised',
      ),
      failsCode('PLAY_UNSUPPORTED_PROPOSAL'),
    );
  });

  test(
    'presentation does not invent a PlayRecipe, widget tree, or schema v10',
    () {
      final presented = vocab.present(
        script: script(),
        pack: pack(),
        viewer: director,
      );
      expectClosed(presented);
      expect(presented.roleCards, hasLength(2));
      expect(presented.roleCards.first.showsFullScript, isTrue);
    },
  );
}
