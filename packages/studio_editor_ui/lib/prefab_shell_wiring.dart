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

/// Single-process in-memory shared store for prefab favorites & recent history
/// across [CreationHubTemplateGallery] and [WorkbenchPrefabMediaPane].
/// Pure Flutter/Dart Web-safe (Web-safe, zero clocks); includes
/// deterministic JSON codec for optional host persistence.
class PrefabLibraryPreferencesStore extends ChangeNotifier {
  PrefabLibraryPreferencesStore({
    Set<String> initialFavoriteIds = const <String>{},
    List<String> initialRecentIds = const <String>[],
    int maxRecentCount = 8,
  }) : maxRecentCount = maxRecentCount < 1 ? 1 : maxRecentCount {
    _favoriteIds = _cleanFavorites(initialFavoriteIds);
    _recentIds = _cleanRecents(initialRecentIds);
  }

  /// App-session shared default store used when callers omit [preferences].
  static final PrefabLibraryPreferencesStore shared =
      PrefabLibraryPreferencesStore();

  final int maxRecentCount;
  late Set<String> _favoriteIds;
  late List<String> _recentIds;

  Set<String> get favoriteIds => Set<String>.unmodifiable(_favoriteIds);
  List<String> get recentIds => List<String>.unmodifiable(_recentIds);

  Set<String> _cleanFavorites(Iterable<String> raw) {
    final out = <String>{};
    for (final id in raw) {
      if (id.isNotEmpty) out.add(id);
    }
    return out;
  }

  List<String> _cleanRecents(Iterable<String> raw) {
    final seen = <String>{};
    final out = <String>[];
    for (final id in raw) {
      if (id.isEmpty || !seen.add(id)) continue;
      out.add(id);
      if (out.length >= maxRecentCount) break;
    }
    return out;
  }

  bool _setsEqual(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  bool _listsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void updateFavorites(Set<String> next) {
    final cleaned = _cleanFavorites(next);
    if (_setsEqual(_favoriteIds, cleaned)) return;
    _favoriteIds = cleaned;
    notifyListeners();
  }

  void updateRecents(List<String> next) {
    final cleaned = _cleanRecents(next);
    if (_listsEqual(_recentIds, cleaned)) return;
    _recentIds = cleaned;
    notifyListeners();
  }

  void clear() {
    if (_favoriteIds.isEmpty && _recentIds.isEmpty) return;
    _favoriteIds = <String>{};
    _recentIds = <String>[];
    notifyListeners();
  }

  Map<String, Object?> toJson() {
    final sortedFavs = _favoriteIds.toList()..sort();
    return <String, Object?>{
      'schemaVersion': 1,
      'favoriteIds': sortedFavs,
      'recentIds': List<String>.from(_recentIds),
    };
  }

  void applyJson(Map<String, Object?> raw) {
    final rawFavs = raw['favoriteIds'];
    final rawRecents = raw['recentIds'];
    final nextFavs = rawFavs is Iterable
        ? _cleanFavorites(rawFavs.whereType<String>())
        : <String>{};
    final nextRecents = rawRecents is Iterable
        ? _cleanRecents(rawRecents.whereType<String>())
        : <String>[];
    if (_setsEqual(_favoriteIds, nextFavs) &&
        _listsEqual(_recentIds, nextRecents)) {
      return;
    }
    _favoriteIds = nextFavs;
    _recentIds = nextRecents;
    notifyListeners();
  }
}

/// Creation-hub 「模板玩法」 gallery: 16:9 play covers plus other prefab lanes.
class CreationHubTemplateGallery extends StatelessWidget {
  const CreationHubTemplateGallery({
    super.key,
    required this.onUseTemplate,
    this.loader,
    this.registry,
    this.compact = false,
    this.preferences,
  });

  final void Function(PrefabAsset asset) onUseTemplate;
  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;
  final bool compact;
  final PrefabLibraryPreferencesStore? preferences;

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
              child: ListenableBuilder(
                listenable: preferences ?? PrefabLibraryPreferencesStore.shared,
                builder: (context, _) {
                  final store =
                      preferences ?? PrefabLibraryPreferencesStore.shared;
                  return PrefabAssetBrowser(
                    key: const Key('creation-hub-templates-gallery'),
                    loader: loader,
                    registry: registry,
                    initialFilter: PrefabCatalogLane.covers.type,
                    visibleLanes: hubPrefabLanes,
                    laneLabels: shellPrefabLaneLabels,
                    allLaneLabel: '全部',
                    searchHint: '搜索玩法模板、标签或分类',
                    applyLabel: '使用模板创作',
                    initialFavoriteIds: store.favoriteIds,
                    onFavoritesChanged: store.updateFavorites,
                    initialRecentIds: store.recentIds,
                    onRecentChanged: store.updateRecents,
                    maxRecentCount: store.maxRecentCount,
                    onApply: (asset) {
                      onUseTemplate(asset);
                    },
                  );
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
    this.preferences,
  });

  final void Function(PrefabAsset asset) onApply;
  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;
  final PrefabLibraryPreferencesStore? preferences;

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
                child: ListenableBuilder(
                  listenable:
                      widget.preferences ??
                      PrefabLibraryPreferencesStore.shared,
                  builder: (context, _) {
                    final store =
                        widget.preferences ??
                        PrefabLibraryPreferencesStore.shared;
                    return PrefabAssetBrowser(
                      loader: widget.loader,
                      registry: widget.registry,
                      initialFilter: _filter,
                      visibleLanes: workbenchPrefabLanes,
                      laneLabels: shellPrefabLaneLabels,
                      allLaneLabel: '全部',
                      searchHint: '搜索滤镜、贴纸、花字、转场或模板',
                      applyLabel: '应用到工程',
                      initialFavoriteIds: store.favoriteIds,
                      onFavoritesChanged: store.updateFavorites,
                      initialRecentIds: store.recentIds,
                      onRecentChanged: store.updateRecents,
                      maxRecentCount: store.maxRecentCount,
                      onApply: widget.onApply,
                    );
                  },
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
