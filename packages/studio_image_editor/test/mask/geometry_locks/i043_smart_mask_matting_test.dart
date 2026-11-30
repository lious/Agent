import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_image_editor/studio_image_editor.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

/// Increment 3.80 official DEV MobileSAM / BiRefNet entrypoints on
/// I-043 EraseLayerSession. This is not a real SAM or BiRefNet
/// runtime and not V-011 qualification. Manual brush and alpha-only
/// stay pack-free. claimBinaryMaskAsMatting remains refused.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  const hash =
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

  test(
    'manual brush and alpha-only stay available without MobileSAM or BiRefNet',
    () {
      final session = EraseLayerSession(originalHash: hash);
      session.refine(sourceFrameHash: hash, lockedTileIds: const ['tile-a']);
      expect(session.mask.version, greaterThan(0));
      final alpha = session.propose(mode: EraseMode.alphaOnly);
      expect(alpha.calledInpaint, isFalse);
      expect(session.inpaintEngineInvented, isFalse);
      final accepted = session.accept(mode: EraseMode.alphaOnly);
      expect(accepted.newLayerAttached, isTrue);
      expect(accepted.calledInpaint, isFalse);
    },
  );

  test('proposeSmartMask without install reports MODEL_NOT_INSTALLED', () {
    final session = EraseLayerSession(originalHash: hash);
    expect(session.proposeSmartMask, code(modelNotInstalled));
    session.refine(sourceFrameHash: hash, lockedTileIds: const ['tile-a']);
    expect(session.mask.version, greaterThan(0));
    expect(session.paidApiCalled, isFalse);
  });

  test(
    'proposeSmartMask installed but not ready reports MODEL_PACK_NOT_READY',
    () async {
      final installer = await SyntheticModelPacks.install([packMobilesamVitT]);
      final session = EraseLayerSession(
        originalHash: hash,
        modelInstall: installer,
      );
      expect(session.proposeSmartMask, code(modelPackNotReady));
    },
  );

  test('proposeSmartMask after ready returns a DEV receipt and stays pack-free for brush', () async {
    final packs = await SyntheticModelPacks.installAndReady([
      packMobilesamVitT,
    ]);
    final session = EraseLayerSession(
      originalHash: hash,
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    final receipt = session.proposeSmartMask();
    expect(receipt.packId, packMobilesamVitT);
    expect(receipt.manualBrushAvailable, isTrue);
    expect(receipt.realInferenceClaimed, isFalse);
    expect(receipt.autoAccepted, isFalse);
    session.refine(sourceFrameHash: hash, lockedTileIds: const ['tile-a']);
    expect(session.mask.version, greaterThan(0));
    expect(session.autoSegmentationInvented, isFalse);
    expect(session.paidApiCalled, isFalse);
  });

  test('proposeMatting without install reports MODEL_NOT_INSTALLED', () {
    final session = EraseLayerSession(originalHash: hash);
    expect(session.proposeMatting, code(modelNotInstalled));
  });

  test('proposeMatting after ready is foreground probability, not fill or physical alpha', () async {
    final packs = await SyntheticModelPacks.installAndReady([
      packBirefnetGeneral,
    ]);
    final session = EraseLayerSession(
      originalHash: hash,
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    final receipt = session.proposeMatting();
    expect(receipt.packId, packBirefnetGeneral);
    expect(receipt.foregroundProbability, isTrue);
    expect(receipt.physicalAlphaClaimed, isFalse);
    expect(receipt.backgroundFilled, isFalse);
    expect(receipt.realInferenceClaimed, isFalse);
    expect(
      session.claimBinaryMaskAsMatting,
      code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });
}
