import 'package:flutter_test/flutter_test.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrefabAssetLoader loader;
  late PrefabRegistry registry;

  setUpAll(() async {
    loader = PrefabAssetLoader();
    registry = await loader.loadRegistry();
  });

  test('the registry is license-clean and does not claim unfinished gates', () {
    expect(registry.license, prefabLicenseId);
    expect(registry.rights.commercial, isTrue);
    expect(registry.rights.redistributable, isTrue);
    expect(registry.rights.origin, 'original-procedural');
    expect(registry.thirdPartyCapture, isFalse);
    expect(registry.i036CharacterPackMutated, isFalse);
    expect(registry.i061Claimed, isFalse);
    expect(registry.v026Claimed, isFalse);
    expect(registry.i055Claimed, isFalse);
    expect(registry.i026Claimed, isFalse);
    expect(registry.nerfOr3dgsOpened, isFalse);
    expect(registry.maskWipeOpened, isFalse);
    expect(registry.assetLumaOpened, isFalse);
    expect(registry.assetAlphaOpened, isFalse);
    expect(registry.fontFilesEmbedded, isFalse);
    expect(registry.ofType('lutCube').length, 24);
    expect(registry.ofType('sticker').length, 32);
    expect(registry.ofType('captionStyle').length, 24);
    expect(registry.ofType('transitionPreset').length, 18);
    expect(registry.ofType('lookView').length, 4);
    expect(registry.ofType('playCover').length, 12);
    expect(
      registry.assets.where((asset) =>
        asset.type == 'appWordmark' ||
        asset.type == 'appEmptyState' ||
        asset.type == 'appBadge').length,
      12,
    );
  });

  test('every registered path loads from AssetBundle and matches sha256', () async {
    final verified = await loader.verifyAll();
    expect(verified, greaterThan(20));
    for (final asset in registry.assets) {
      final bytes = await loader.loadBytes(asset.path);
      expect(sha256Hex(bytes), asset.sha256, reason: asset.path);
      expect(bytes.length, asset.bytes);
    }
  });

  test('PNG and SVG files have valid signatures and declared sizes', () async {
    var pngs = 0;
    var svgs = 0;
    for (final asset in registry.assets) {
      final bytes = await loader.loadVerified(asset.id);
      if (asset.mediaType == 'image/png') {
        expect(hasPngSignature(bytes), isTrue, reason: asset.path);
        final size = pngSize(bytes);
        expect(size.$1, greaterThan(0));
        expect(size.$2, greaterThan(0));
        pngs++;
      }
      if (asset.mediaType == 'image/svg+xml') {
        expect(hasSvgSignature(bytes), isTrue, reason: asset.path);
        svgs++;
      }
    }
    expect(pngs, greaterThanOrEqualTo(32 + 4 + 12 + 12));
    expect(svgs, greaterThanOrEqualTo(32 + 4 + 12 + 12));
  });
}
