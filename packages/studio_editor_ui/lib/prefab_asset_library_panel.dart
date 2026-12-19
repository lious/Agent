/// Increment 4.91 packable starter prefab library workbench panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// It previews original procedural assets through AssetBundle. It does
/// not claim I-061, V-026, I-055, I-036, or I-026, and does not open
/// NeRF/3DGS, maskWipe, assetLuma, or assetAlpha.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

class PrefabAssetLibraryPanel extends StatelessWidget {
  const PrefabAssetLibraryPanel({super.key, this.loader, this.registry});

  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;

  static const panelKey = Key('prefab-asset-library-panel');
  static const title = 'Starter prefab library';

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      key: panelKey,
      title: const Text(title),
      subtitle: const Text('Original packable LUTs, transitions, stickers, captions, and starter looks'),
      children: [
        SizedBox(
          key: const Key('prefab-asset-browser-box'),
          height: (MediaQuery.sizeOf(context).height * 0.55).clamp(240.0, 720.0),
          child: PrefabAssetBrowser(loader: loader, registry: registry),
        ),
      ],
    );
  }
}
