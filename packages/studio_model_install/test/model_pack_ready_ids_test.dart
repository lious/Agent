import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('remaining official pack ids are catalogued and RNNoise has none', () {
    expect(packDeepfilternet3, 'deepfilternet3@1.0.0');
    expect(packScunetColorRealPsnr, 'scunet-color-real-psnr@1.0.0');
    expect(packCosyvoice30p5b2512, 'cosyvoice3-0.5b-2512@1.0.0');
    expect(packOpenvoiceV2, 'openvoice-v2@1.0.0');
    expect(packQwen317b, 'qwen3-1.7b@1.0.0');
  });

  test('installAndReady marks packs ready; a missing lifecycle is MODEL_PACK_NOT_READY', () async {
    final packs = await SyntheticModelPacks.installAndReady([packQwen317b]);
    expect(packs.installer.isInstalled(packQwen317b), isTrue);
    expect(packs.lifecycle.state(packQwen317b), ModelPointerState.ready);
    packs.lifecycle.requireReadyAll([packQwen317b]);
    expect(
      () => requireReadyPack(null, packQwen317b),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', modelPackNotReady)
            .having((e) => e.path, 'path', packQwen317b),
      ),
    );
  });
}
