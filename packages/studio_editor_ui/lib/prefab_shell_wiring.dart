/// Wires the packable prefab library into the creation hub template
/// playground and the workbench media drawer. Pure Flutter/Dart Web-safe
/// editing-bay UI aligned with [EditingBayTokens] and `>= 48x48 dp` touch
/// targets.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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
    return Material(
      color: const Color(EditingBayTokens.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 12 : 24,
          10,
          compact ? 12 : 24,
          10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '模板玩法',
              key: const Key('creation-hub-templates-title'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: const Color(EditingBayTokens.textPrimary),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '从原创预制封面一键新建工程，或切换查看滤镜、贴纸、花字与转场。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: const Color(EditingBayTokens.textSecondary),
              ),
            ),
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

  static const _lanes = <(String?, String, String)>[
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

  String _activeLaneLabel() {
    for (final lane in _lanes) {
      if (lane.$1 == _filter) return lane.$2;
    }
    return '全部';
  }

  @override
  Widget build(BuildContext context) {
    final activeLabel = _activeLaneLabel();
    return Material(
      key: const Key('workbench-prefab-media-pane'),
      color: const Color(EditingBayTokens.surface),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showTitle = constraints.maxHeight >= 36;
          final showLanes = constraints.maxHeight >= 88;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showTitle)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '素材库',
                        key: const Key('workbench-media-library-title'),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: const Color(EditingBayTokens.textPrimary),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          key: const Key('workbench-prefab-active-lane-badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(EditingBayTokens.surfaceRaised),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            border: Border.all(
                              color: const Color(EditingBayTokens.accent),
                            ),
                          ),
                          child: Text(
                            '当前：$activeLabel',
                            style: const TextStyle(
                              color: Color(EditingBayTokens.textPrimary),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (showLanes)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                  child: Row(
                    children: [
                      for (final lane in _lanes)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: EditingBayTokens.minTouch,
                              minHeight: EditingBayTokens.minTouch,
                            ),
                            child: Semantics(
                              button: true,
                              selected: _filter == lane.$1,
                              child: ChoiceChip(
                                key: Key(lane.$3),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.padded,
                                label: Text(
                                  lane.$2,
                                  style: TextStyle(
                                    color: _filter == lane.$1
                                        ? const Color(EditingBayTokens.onAccent)
                                        : const Color(
                                            EditingBayTokens.textPrimary,
                                          ),
                                    fontWeight: _filter == lane.$1
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                                selected: _filter == lane.$1,
                                selectedColor: const Color(
                                  EditingBayTokens.accent,
                                ),
                                backgroundColor: const Color(
                                  EditingBayTokens.surfaceRaised,
                                ),
                                side: BorderSide(
                                  color: _filter == lane.$1
                                      ? const Color(EditingBayTokens.accent)
                                      : const Color(EditingBayTokens.hairline),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    EditingBayTokens.cardRadius,
                                  ),
                                ),
                                onSelected: (_) =>
                                    setState(() => _filter = lane.$1),
                              ),
                            ),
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
      child: Material(
        color: const Color(EditingBayTokens.surfaceRaised),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: const BorderSide(color: Color(EditingBayTokens.hairline)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Wrap(
            key: const Key('workbench-applied-prefabs'),
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                liveRegion: true,
                child: Container(
                  key: const Key('workbench-applied-prefabs-count-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: const Color(EditingBayTokens.hairline),
                    ),
                  ),
                  child: Text(
                    '已应用 ${items.length} 项',
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              for (final item in items)
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: InputChip(
                    key: Key('workbench-applied-${item.id}'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    backgroundColor: const Color(EditingBayTokens.surface),
                    side: const BorderSide(
                      color: Color(EditingBayTokens.hairline),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                    label: Text(
                      item.label,
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                      ),
                    ),
                    deleteIconColor: const Color(
                      EditingBayTokens.textSecondary,
                    ),
                    tooltip: item.assetId,
                    onDeleted: () => onRemove(item.id),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
