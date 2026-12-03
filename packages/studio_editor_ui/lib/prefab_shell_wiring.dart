/// Wires the packable prefab library into the creation hub template
/// playground and the workbench media drawer. Web-safe, no dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

/// Chinese lane labels used by the hub gallery and workbench drawer.
const shellPrefabLaneLabels = <String, String>{
  'all': '全部',
  'lutCube': '滤镜',
  'sticker': '贴纸',
  'captionStyle': '花字',
  'transitionPreset': '转场',
  'playCover': '模板',
  'lookView': '角色外观',
  'playScene': '场景背景',
  'playProp': '道具贴片',
  'appVisual': '应用视觉',
};

const workbenchPrefabLanes = <PrefabCatalogLane>[
  PrefabCatalogLane.filters,
  PrefabCatalogLane.stickers,
  PrefabCatalogLane.captions,
  PrefabCatalogLane.transitions,
  PrefabCatalogLane.covers,
  PrefabCatalogLane.looks,
  PrefabCatalogLane.scenes,
  PrefabCatalogLane.props,
];

const hubPrefabLanes = <PrefabCatalogLane>[
  PrefabCatalogLane.covers,
  PrefabCatalogLane.filters,
  PrefabCatalogLane.stickers,
  PrefabCatalogLane.captions,
  PrefabCatalogLane.transitions,
  PrefabCatalogLane.looks,
  PrefabCatalogLane.scenes,
  PrefabCatalogLane.props,
  PrefabCatalogLane.app,
];

/// Creation-hub 「模板玩法」 gallery: 16:9 play covers plus other prefab lanes.
class CreationHubTemplateGallery extends StatelessWidget {
  const CreationHubTemplateGallery({
    super.key,
    required this.onUseTemplate,
    this.loader,
    this.registry,
    this.compact = false,
  });

  final void Function(PrefabAsset asset) onUseTemplate;
  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '模板玩法',
            key: const Key('creation-hub-templates-title'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          const Text('从原创预制封面一键新建工程，或切换查看滤镜、贴纸、花字与转场。'),
          const SizedBox(height: 8),
          Expanded(
            child: PrefabAssetBrowser(
              key: const Key('creation-hub-templates-gallery'),
              loader: loader,
              registry: registry,
              initialFilter: PrefabCatalogLane.covers.type,
              visibleLanes: hubPrefabLanes,
              laneLabels: shellPrefabLaneLabels,
              allLaneLabel: '全部',
              searchHint: '搜索玩法模板、标签或分类',
              applyLabel: '使用模板创作',
              onApply: (asset) {
                onUseTemplate(asset);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Workbench left-drawer prefab library with category tabs.
class WorkbenchPrefabMediaPane extends StatefulWidget {
  const WorkbenchPrefabMediaPane({
    super.key,
    required this.onApply,
    this.loader,
    this.registry,
  });

  final void Function(PrefabAsset asset) onApply;
  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;

  @override
  State<WorkbenchPrefabMediaPane> createState() =>
      _WorkbenchPrefabMediaPaneState();
}

class _WorkbenchPrefabMediaPaneState extends State<WorkbenchPrefabMediaPane> {
  String? _filter = 'playCover';

  @override
  Widget build(BuildContext context) {
    const lanes = <(String?, String, String)>[
      ('lutCube', '滤镜', 'workbench-prefab-lane-lutCube'),
      ('sticker', '贴纸', 'workbench-prefab-lane-sticker'),
      ('captionStyle', '花字', 'workbench-prefab-lane-captionStyle'),
      ('transitionPreset', '转场', 'workbench-prefab-lane-transitionPreset'),
      ('playCover', '模板', 'workbench-prefab-lane-playCover'),
      ('lookView', '角色', 'workbench-prefab-lane-looks'),
      ('playScene', '场景', 'workbench-prefab-lane-scenes'),
      ('playProp', '道具', 'workbench-prefab-lane-props'),
      (null, '全部', 'workbench-prefab-lane-all'),
    ];
    return Material(
      key: const Key('workbench-prefab-media-pane'),
      color: Theme.of(context).colorScheme.surface,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showTitle = constraints.maxHeight >= 36;
          final showLanes = constraints.maxHeight >= 88;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showTitle)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Text(
                    '素材库',
                    key: const Key('workbench-media-library-title'),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              if (showLanes)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                  child: Row(
                    children: [
                      for (final lane in lanes)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: ChoiceChip(
                            key: Key(lane.$3),
                            label: Text(lane.$2),
                            selected: _filter == lane.$1,
                            onSelected: (_) =>
                                setState(() => _filter = lane.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: PrefabAssetBrowser(
                  loader: widget.loader,
                  registry: widget.registry,
                  initialFilter: _filter,
                  visibleLanes: workbenchPrefabLanes,
                  laneLabels: shellPrefabLaneLabels,
                  allLaneLabel: '全部',
                  searchHint: '搜索滤镜、贴纸、花字、转场或模板',
                  applyLabel: '应用到工程',
                  onApply: widget.onApply,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Status chips for prefabs already applied to the session.
class AppliedPrefabStatusBar extends StatelessWidget {
  const AppliedPrefabStatusBar({
    super.key,
    required this.items,
    required this.onRemove,
  });

  final List<AppliedPrefab> items;
  final void Function(String id) onRemove;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Wrap(
        key: const Key('workbench-applied-prefabs'),
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final item in items)
            InputChip(
              key: Key('workbench-applied-${item.id}'),
              label: Text(item.label),
              tooltip: item.assetId,
              onDeleted: () => onRemove(item.id),
            ),
        ],
      ),
    );
  }
}
