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

  test('sticker thumbnails are 256x256 PNG twins of every sticker', () async {
    final stickers = registry.ofType('sticker').toList();
    expect(stickers, hasLength(32));
    for (final sticker in stickers) {
      expect(prefabSubcategory(sticker), isNotEmpty);
      expect(sticker.meta['thumbnail'], isA<String>());
      final thumb = await loader.loadBytes(sticker.meta['thumbnail']! as String);
      expect(hasPngSignature(thumb), isTrue);
      final size = pngSize(thumb);
      expect(size, (256, 256), reason: sticker.id);
    }
  });

  test('play covers are 16:9 original rasters and app marks stay packable', () async {
    final covers = registry.ofType('playCover').toList();
    expect(covers, hasLength(12));
    for (final cover in covers) {
      final png = await loader.loadBytes(cover.meta['png']! as String);
      final size = pngSize(png);
      expect(size.$1 / size.$2, closeTo(16 / 9, 0.02), reason: cover.id);
      expect(prefabSubcategory(cover), isNotEmpty);
    }
    expect(
      registry.assets
          .where(
            (asset) =>
                asset.type == 'appWordmark' ||
                asset.type == 'appEmptyState' ||
                asset.type == 'appBadge',
          )
          .length,
      12,
    );
  });

  test('the traveler three-view remains complete and unclaimed', () async {
    final look = await loader.loadLookExample();
    expect(look.threeViewComplete, isTrue);
    expect(look.i061Claimed, isFalse);
    expect(look.v026Claimed, isFalse);
    expect(look.roles.length, 4);
  });
}
