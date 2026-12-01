import 'package:flutter_test/flutter_test.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrefabAssetLoader loader;
  late PrefabRegistry registry;
  late LookCatalog catalog;

  setUpAll(() async {
    loader = PrefabAssetLoader();
    registry = await loader.loadRegistry();
    catalog = await loader.loadLookCatalog();
  });

  test(
    'catalog has six complete 2D looks and does not claim I-061 or V-026',
    () {
      expect(catalog.looks, hasLength(6));
      expect(catalog.placeholder, isTrue);
      expect(catalog.i061Claimed, isFalse);
      expect(catalog.v026Claimed, isFalse);
      expect(catalog.exact3dReconstructionClaimed, isFalse);
      expect(catalog.nerfOr3dgsOpened, isFalse);
      expect(catalog.characterPackMutated, isFalse);
      expect(catalog.honesty, contains('not glTF'));
      expect(catalog.honesty, contains('not NeRF'));
      expect(
        catalog.looks.map((look) => look.slug),
        containsAll([
          'example-traveler',
          'mystery-detective',
          'urban-director',
          'ink-wanderer',
          'orbital-engineer',
          'campus-reporter',
        ]),
      );
      for (final look in catalog.looks) {
        expect(look.threeViewComplete, isTrue, reason: look.slug);
        expect(
          look.roles.keys,
          containsAll(['front', 'left', 'right', 'back']),
        );
        expect(look.expressions.keys, containsAll(lookExpressionRoles));
        expect(look.outfits, isNotEmpty);
        expect(look.personality, isNotEmpty);
        expect(look.playTypes, isNotEmpty);
        expect(look.i061Claimed, isFalse);
      }
      expect(registry.ofType('lookView').length, 4);
      expect(registry.ofType('characterLookView').length, 20);
      expect(registry.ofType('lookExpression').length, 24);
      expect(registry.i061Claimed, isFalse);
      expect(registry.v026Claimed, isFalse);
      expect(registry.nerfOr3dgsOpened, isFalse);
    },
  );

  test(
    'every character view and expression matches its registry digest and size',
    () async {
      for (final look in catalog.looks) {
        for (final view in look.roles.values) {
          final svg = await loader.loadBytes(view.svgPath);
          expect(
            'sha256:${sha256Hex(svg)}',
            view.blobHash,
            reason: view.svgPath,
          );
          expect(hasSvgSignature(svg), isTrue);
          final png = await loader.loadBytes(view.pngPath);
          expect(hasPngSignature(png), isTrue);
          final size = pngSize(png);
          if (look.slug == 'example-traveler') {
            expect(size, (256, 320), reason: view.pngPath);
          } else {
            expect(size, (256, 256), reason: view.pngPath);
          }
        }
        for (final view in look.expressions.values) {
          final png = await loader.loadBytes(view.pngPath);
          expect(hasPngSignature(png), isTrue);
          expect(pngSize(png), (128, 128), reason: view.pngPath);
          expect(hasSvgSignature(await loader.loadBytes(view.svgPath)), isTrue);
        }
      }
    },
  );

  test(
    'scene backgrounds are 16:9 and props are 256 transparent tiles',
    () async {
      final scenes = registry.ofType('playScene').toList();
      expect(scenes, hasLength(10));
      for (final scene in scenes) {
        expect(prefabSubcategory(scene), isNotEmpty);
        final png = await loader.loadBytes(scene.meta['png']! as String);
        final size = pngSize(png);
        expect(size.$1 / size.$2, closeTo(16 / 9, 0.02), reason: scene.id);
        expect(size, (640, 360), reason: scene.id);
      }
      final props = registry.ofType('playProp').toList();
      expect(props, hasLength(16));
      for (final prop in props) {
        expect(prefabSubcategory(prop), isNotEmpty);
        expect(prop.meta['anchor'], isA<List>());
        final thumb = await loader.loadBytes(prop.meta['thumbnail']! as String);
        expect(hasPngSignature(thumb), isTrue);
        expect(pngSize(thumb), (256, 256), reason: prop.id);
      }
    },
  );

  test('the original 191 pack entries remain digest-compatible', () async {
    expect(registry.ofType('lutCube').length, 24);
    expect(registry.ofType('sticker').length, 32);
    expect(registry.ofType('captionStyle').length, 24);
    expect(registry.ofType('transitionPreset').length, 18);
    expect(registry.ofType('playCover').length, 12);
    final traveler = await loader.loadLookExample();
    expect(traveler.lookId, 'look_example_traveler');
    expect(traveler.threeViewComplete, isTrue);
    expect(registry.assets.length, greaterThanOrEqualTo(191 + 10 + 16));
    final verified = await loader.verifyAll();
    expect(verified, registry.assets.map((asset) => asset.path).toSet().length);
  });
}
