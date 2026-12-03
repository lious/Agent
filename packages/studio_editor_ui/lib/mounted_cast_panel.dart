import 'package:material_ui/material_ui.dart';

import 'workbench_session.dart';

bool isCastPrefab(AppliedPrefab a) => [
  'lookView',
  'characterLook',
  'characterLookView',
  'lookExpression',
  'playScene',
  'playProp',
].contains(a.type);

/// Original 2D asset composition, not a render/export backend or 3D preview.
class MountedCastPanel extends StatelessWidget {
  const MountedCastPanel({
    super.key,
    required this.session,
    this.controls = false,
  });
  final DesktopWorkbenchSession session;
  final bool controls;
  @override
  Widget build(BuildContext context) {
    final items = session.appliedPrefabs.where(isCastPrefab).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      child: Column(
        children: [
          const Text('原创 2D 占位；非 glTF/NeRF，不宣称 I-061/V-026'),
          for (final a in items) ...[
            Text(a.label),
            if (a.assetId.startsWith('look.')) ...[
              if (!controls)
                SizedBox(
                  height: 110,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _image('looks/${a.assetId.split('.')[1]}/${a.view}.png'),
                      _image(
                        'looks/${a.assetId.split('.')[1]}/expressions/${a.expression}.png',
                      ),
                    ],
                  ),
                ),
              if (controls)
                Wrap(
                  children: [
                    DropdownButton<String>(
                      key: Key('cast-view-${a.id}'),
                      value: a.view,
                      items: [
                        for (final v in ['front', 'back', 'left', 'right'])
                          DropdownMenuItem(value: v, child: Text(v)),
                      ],
                      onChanged: (v) => session.setCharacterPose(a.id, view: v),
                    ),
                    DropdownButton<String>(
                      key: Key('cast-expression-${a.id}'),
                      value: a.expression,
                      items: [
                        for (final v in [
                          'neutral',
                          'smile',
                          'surprised',
                          'focused',
                        ])
                          DropdownMenuItem(value: v, child: Text(v)),
                      ],
                      onChanged: (v) =>
                          session.setCharacterPose(a.id, expression: v),
                    ),
                  ],
                ),
            ] else if (!controls)
              SizedBox(
                height: 110,
                child: _image(
                  '${a.type == 'playScene' ? 'scenes' : 'props'}/${a.assetId.split('.')[1]}.png',
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _image(String path) => Image.asset(
    'packages/studio_prefab_assets/assets/prefab/$path',
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) => const Text('预览资源不可用'),
  );
}
