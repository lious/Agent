import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_audio_tools/studio_audio_tools.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

/// Increment 3.80 official DEV DeepFilterNet3 preview on I-047
/// AudioRestoreSession. Does not replace RNNoise State, is not stem
/// separation, and is not V-010 qualification.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('RNNoise State stays pack-free when DeepFilterNet3 is missing', () {
    final restore = AudioRestoreSession(originalHash: 'audio-1');
    final lease = restore.createState();
    expect(restore.liveStates, 1);
    restore.cancel(lease);
    expect(restore.originalEditable, isTrue);
    expect(restore.paidApiCalled, isFalse);
  });

  test('previewDeepFilter without install reports MODEL_NOT_INSTALLED', () {
    final restore = AudioRestoreSession(originalHash: 'audio-1');
    expect(restore.previewDeepFilter, code(modelNotInstalled));
    expect(restore.originalEditable, isTrue);
  });

  test(
    'previewDeepFilter installed but not ready reports MODEL_PACK_NOT_READY',
    () async {
      final installer = await SyntheticModelPacks.install([packDeepfilternet3]);
      final restore = AudioRestoreSession(
        originalHash: 'audio-1',
        modelInstall: installer,
      );
      expect(restore.previewDeepFilter, code(modelPackNotReady));
    },
  );

  test('previewDeepFilter after ready is an advanced denoise receipt, not RNNoise or stems', () async {
    final packs = await SyntheticModelPacks.installAndReady([
      packDeepfilternet3,
    ]);
    final restore = AudioRestoreSession(
      originalHash: 'audio-1',
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    final receipt = restore.previewDeepFilter();
    expect(receipt.packId, packDeepfilternet3);
    expect(receipt.replacesRnnoiseState, isFalse);
    expect(receipt.originalEditable, isTrue);
    expect(receipt.originalOverwritten, isFalse);
    expect(receipt.realInferenceClaimed, isFalse);
    expect(receipt.autoAccepted, isFalse);
    expect(restore.rnnoiseEngineInvented, isFalse);
    expect(restore.stemEngineInvented, isFalse);
    expect(restore.paidApiCalled, isFalse);
    final lease = restore.createState();
    expect(restore.liveStates, 1);
    restore.cancel(lease);
  });
}
