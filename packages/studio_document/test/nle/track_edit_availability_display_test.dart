import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/track_edit_availability_display.dart';
import 'package:test/test.dart';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void expectClosed(TrackEditAvailabilityView view) {
  expect(view.videoMutedOpenedOnSetTrackState, isFalse);
  expect(view.videoSoloOpenedOnSetTrackState, isFalse);
  expect(view.trimPlannerSurfaceAdded, isFalse);
  expect(view.silentlyBreakingSyncAllowed, isFalse);
  expect(view.halfWriteOnSyncLockedMove, isFalse);
  expect(view.newInvertAlgebraInvented, isFalse);
  expect(view.inversePatchKind, 'restoreSnapshot');
  expect(view.remappingRuntimeOpened, isFalse);
  expect(view.nestRuntimeOpened, isFalse);
  expect(view.p2Implemented, isFalse);
  expect(view.lumaWipeRuntimeOpened, isFalse);
  expect(view.i059Opened, isFalse);
  expect(view.i060Opened, isFalse);
  expect(view.widgetTreeInvented, isFalse);
  expect(view.semanticTreeWidgetInvented, isFalse);
  expect(view.foundationAppRewritten, isFalse);
  expect(view.i004AssetAttachOpened, isFalse);
  expect(view.imageDocumentOperatorsInvented, isFalse);
  expect(view.documentWrites, 0);
  expect(view.userVersion, 9);
}

void main() {
  const display = TrackEditAvailabilityDisplay();

  test(
    'locked and syncLock are available; video muted/solo are not opened',
    () {
      final view = display.present();
      expect(view.technique('locked').presentedAsAvailable, isTrue);
      expect(view.technique('syncLock').presentedAsAvailable, isTrue);
      expect(view.lockedMetaOpAvailable, isTrue);
      expect(view.syncLockMetaOpAvailable, isTrue);
      expect(view.ownLockBlocksMetaOp, isFalse);
      expect(view.technique('videoMuted').presentedAsAvailable, isFalse);
      expect(view.technique('videoSolo').presentedAsAvailable, isFalse);
      expect(view.videoMutedOpenedOnSetTrackState, isFalse);
      expect(view.videoSoloOpenedOnSetTrackState, isFalse);
      expect(
        display.refuseVideoMuteSoloWritePath,
        failsCode(trackVideoMuteSoloNotOpened),
      );
      expect(
        display.refuseVideoMuteSoloAdmission,
        failsCode(featureNotImplemented),
      );
      expectClosed(view);
    },
  );

  test('audio muted/solo stay on SetAudioTrackState; caption solo does not mute picture', () {
    final view = display.present();
    expect(view.audioMutedSoloStayOnSetAudioTrackState, isTrue);
    expect(
      view.technique('audioMutedSoloViaSetTrackState').presentedAsAvailable,
      isFalse,
    );
    expect(view.captionSoloOpenedOnSetTrackState, isFalse);
    expect(view.captionSoloMutesPicture, isFalse);
    expect(view.technique('captionSolo').presentedAsAvailable, isFalse);
    expectClosed(view);
  });

  test('TrimPlanner is not added and cannot plan or apply a trim', () {
    final view = display.present();
    expect(view.trimPlannerSurfaceAdded, isFalse);
    expect(view.technique('trimPlanner').presentedAsAvailable, isFalse);
    expect(
      view.plannedTrimPlannerPath,
      'packages/studio_document/lib/trim_planner.dart',
    );
    expect(
      display.refuseTrimPlannerSurface,
      failsCode(trimPlannerSurfaceNotAdded),
    );
    expectClosed(view);
  });

  test(
    'silently breaking sync is refused and no new invert algebra is invented',
    () {
      final view = display.present();
      expect(view.silentlyBreakingSyncAllowed, isFalse);
      expect(view.halfWriteOnSyncLockedMove, isFalse);
      expect(view.technique('silentDesync').presentedAsAvailable, isFalse);
      expect(view.newInvertAlgebraInvented, isFalse);
      expect(view.inversePatchKind, 'restoreSnapshot');
      expect(display.refuseSilentDesync, failsCode(syncMustNotBreakSilently));
      expect(display.refuseLockedSyncLockMove, failsCode(syncLocked));
      expect(
        display.refuseNewInvertAlgebra,
        failsCode(invertAlgebraNotInvented),
      );
      expectClosed(view);
    },
  );

  test('display does not invent a widget tree or write a project document', () {
    final view = display.present();
    expect(view.widgetTreeInvented, isFalse);
    expect(view.semanticTreeWidgetInvented, isFalse);
    expect(view.foundationAppRewritten, isFalse);
    expect(view.i004AssetAttachOpened, isFalse);
    expect(view.remappingRuntimeOpened, isFalse);
    expect(view.nestRuntimeOpened, isFalse);
    expect(view.p2Implemented, isFalse);
    expectClosed(view);
  });
}
