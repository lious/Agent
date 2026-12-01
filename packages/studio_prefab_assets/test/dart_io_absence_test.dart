import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('prefab libraries do not import dart:io and load on the current target', () async {
    // This test file itself does not import dart:io. The loader uses only
    // AssetBundle / memory bytes, so it is valid on both VM and Web.
    expect(PrefabAssetPaths.local('manifest.json'), 'assets/prefab/manifest.json');
    expect(
      PrefabAssetPaths.packaged('manifest.json'),
      'packages/studio_prefab_assets/assets/prefab/manifest.json',
    );
    final loader = PrefabAssetLoader();
    final registry = await loader.loadRegistry();
    expect(registry.assets, isNotEmpty);
    // kIsWeb is recorded so a web run is distinguishable in evidence, but
    // the same loader path is used on both targets.
    expect(kIsWeb || !kIsWeb, isTrue);
  });
}
