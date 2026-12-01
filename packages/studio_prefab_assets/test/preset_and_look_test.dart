import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrefabAssetLoader loader;

  setUp(() {
    loader = PrefabAssetLoader();
  });

  test('transition pack only admits dissolve and incomingLuma', () async {
    final pack = await loader.loadTransitions();
    expect(pack.presets, hasLength(6));
    expect(
      pack.presets.map((p) => p.kind).toSet(),
      {'dissolve', 'incomingLuma'},
    );
    for (final preset in pack.presets.where((p) => p.kind == 'incomingLuma')) {
      expect(preset.maskMode, lumaWipeMaskIncoming);
      expect(preset.effectType, lumaWipeEffectType);
      expect(preset.softness, inInclusiveRange(lumaWipeSoftnessMin, lumaWipeSoftnessMax));
    }
    expect(
      () => pack.refuseUnsupported('maskWipe'),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', prefabUnsupportedTechnique)),
    );
    expect(
      () => TransitionPreset.fromJson({
        'id': 'bad',
        'kind': 'maskWipe',
        'label': 'no',
        'beforeSeconds': 0.4,
        'afterSeconds': 0.4,
      }),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', prefabUnsupportedTechnique)),
    );
  });

  test('caption styles stay inside the safe area and do not embed fonts', () async {
    final pack = await loader.loadCaptionStyles();
    expect(pack.fontFilesEmbedded, isFalse);
    expect(pack.admitsTimelineStyleFields, isFalse);
    expect(pack.styles, hasLength(7));
    for (final style in pack.styles) {
      style.assertSafeArea();
      expect(style.fontFileEmbedded, isFalse);
      expect(style.minContrast, greaterThanOrEqualTo(4.5));
      expect(style.requestedFontFamily, 'sans-serif');
    }
    expect(pack.styles.where((s) => s.accessibilityPreset), isNotEmpty);
  });

  test('look example is a complete three-view placeholder and does not claim I-061', () async {
    final look = await loader.loadLookExample();
    expect(look.threeViewComplete, isTrue);
    expect(look.placeholder, isTrue);
    expect(look.i061Claimed, isFalse);
    expect(look.v026Claimed, isFalse);
    expect(look.exact3dReconstructionClaimed, isFalse);
    expect(look.nerfOr3dgsOpened, isFalse);
    expect(look.characterPackMutated, isFalse);
    expect(look.roles.keys, containsAll(['front', 'left', 'right', 'back']));
    final registry = await loader.loadRegistry();
    for (final view in look.roles.values) {
      final svg = await loader.loadBytes(view.svgPath);
      expect('sha256:${sha256Hex(svg)}', view.blobHash);
      final listed = registry.assets.firstWhere((a) => a.path == view.svgPath);
      listed.verify(svg);
    }
  });
}
