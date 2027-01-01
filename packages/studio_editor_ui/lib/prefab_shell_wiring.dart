/// Wires the packable prefab library into the creation hub template
/// playground and the workbench media drawer. Pure Flutter/Dart Web-safe
/// editing-bay UI aligned with [EditingBayTokens] and `>= 48x48 dp` touch
/// targets.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_art_inspector_4panels_i18n.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

/// Default zh-CN lane labels used by the hub gallery and workbench drawer.
const shellPrefabLaneLabels = m66ShellPrefabLaneLabels;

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

const CreativeLibraryCatalog _creativeCatalog = CreativeLibraryCatalog();

/// Locale-aware host: reuses an ancestor [WorkbenchLocaleScope] when present,
/// otherwise falls back to the shared process store. The original body is
/// built below the scope so language, direction and skin read fresh values.
Widget _creativeLocaleHost(BuildContext context, WidgetBuilder body) {
  final scoped = WorkbenchLocaleScope.maybeOf(context);
  if (scoped == null) {
    return WorkbenchLocaleHost(
      store: WorkbenchLocaleStore.shared,
      builder: (inner) => _creativeLocaleBody(inner, body),
    );
  }
  return ListenableBuilder(
    listenable: scoped,
    builder: (inner, _) => Directionality(
      textDirection: scoped.chromeDirection,
      child: Builder(builder: (below) => _creativeLocaleBody(below, body)),
    ),
  );
}

Widget _creativeLocaleBody(BuildContext context, WidgetBuilder body) {
  final palette = EditingBayPalette.of(context);
  return DefaultTextStyle.merge(
    style: TextStyle(color: palette.textPrimaryColor),
    child: IconTheme.merge(
      data: IconThemeData(color: palette.textPrimaryColor),
      child: Builder(builder: body),
    ),
  );
}

StudioUiLocale _creativeLocale(BuildContext context) =>
    (WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared)
        .locale;

bool _creativeIsRtl(BuildContext context) =>
    (WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared)
        .chromeDirection ==
    TextDirection.rtl;

String _creativeText(
  BuildContext context,
  CreativeLibraryKey key, [
  Map<String, Object> args = const {},
]) => _creativeCatalog.text(_creativeLocale(context), key, args);

/// Mixed-direction text: default zh-CN keeps a plain [Text]; in RTL the
/// technical arguments in [ltrArgs] are rendered inside an LTR span.
Widget _creativeRichText(
  BuildContext context, {
  required CreativeLibraryKey key,
  Map<String, Object> args = const {},
  Set<String> ltrArgs = const {},
  Key? textKey,
  TextStyle? style,
}) {
  final locale = _creativeLocale(context);
  if (locale == StudioUiLocale.zhHans ||
      !_creativeIsRtl(context) ||
      ltrArgs.isEmpty) {
    return Text(
      _creativeCatalog.text(locale, key, args),
      key: textKey,
      style: style,
    );
  }
  final segments = _creativeCatalog.segments(locale, key, args);
  return Text.rich(
    TextSpan(
      style: style,
      children: [
        for (final segment in segments)
          if (segment.argName != null && ltrArgs.contains(segment.argName))
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(segment.text, style: style),
              ),
            )
          else
            TextSpan(text: segment.text),
      ],
    ),
    key: textKey,
  );
}

Map<String, String> _localizedShellLaneLabels(
  BuildContext context,
  StudioUiLocale locale,
) {
  if (locale == StudioUiLocale.zhHans) return shellPrefabLaneLabels;
  return <String, String>{
    'all': _creativeCatalog.text(locale, CreativeLibraryKey.prefabLaneAll),
    'lutCube': _creativeCatalog.text(
      locale,
      CreativeLibraryKey.prefabLaneFilters,
    ),
    'sticker': _creativeCatalog.text(
      locale,
      CreativeLibraryKey.prefabLaneStickers,
    ),
    'captionStyle': _creativeCatalog.text(
      locale,
      CreativeLibraryKey.prefabLaneCaptions,
    ),
    'transitionPreset': _creativeCatalog.text(
      locale,
      CreativeLibraryKey.prefabLaneTransitions,
    ),
    'playCover': _creativeCatalog.text(
      locale,
      CreativeLibraryKey.prefabLaneTemplates,
    ),
    'lookView': _creativeCatalog.text(locale, CreativeLibraryKey.prefabLaneLooks),
    'playScene': _creativeCatalog.text(
      locale,
      CreativeLibraryKey.prefabLaneScenes,
    ),
    'playProp': _creativeCatalog.text(locale, CreativeLibraryKey.prefabLaneProps),
    'appVisual': _creativeCatalog.text(
      locale,
      CreativeLibraryKey.prefabLaneAppVisual,
    ),
  };
}

CreativeLibraryKey _workbenchLaneKey(String? lane) => switch (lane) {
  'lutCube' => CreativeLibraryKey.prefabLaneFilters,
  'sticker' => CreativeLibraryKey.prefabLaneStickers,
  'captionStyle' => CreativeLibraryKey.prefabLaneCaptions,
  'transitionPreset' => CreativeLibraryKey.prefabLaneTransitions,
  'playCover' => CreativeLibraryKey.prefabLaneTemplates,
  'lookView' => CreativeLibraryKey.prefabLaneLooksShort,
  'playScene' => CreativeLibraryKey.prefabLaneScenesShort,
  'playProp' => CreativeLibraryKey.prefabLanePropsShort,
  _ => CreativeLibraryKey.prefabLaneAll,
};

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
    return _creativeLocaleHost(context, _buildBody);
  }

  Widget _buildBody(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final locale = _creativeLocale(context);
    return Material(
      color: palette.surfaceColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: palette.hairlineColor),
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
              _creativeText(context, CreativeLibraryKey.prefabTemplates),
              key: const Key('creation-hub-templates-title'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: palette.textPrimaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _creativeText(context, CreativeLibraryKey.prefabHubDescription),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textSecondaryColor,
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
                    laneLabels: _localizedShellLaneLabels(context, locale),
                    allLaneLabel: _creativeText(
                      context,
                      CreativeLibraryKey.prefabLaneAll,
                    ),
                    searchHint: _creativeText(
                      context,
                      CreativeLibraryKey.prefabHubSearchHint,
                    ),
                    applyLabel: _creativeText(
                      context,
                      CreativeLibraryKey.prefabUseTemplate,
                    ),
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

  static const _lanes = <(String?, String)>[
    ('lutCube', 'workbench-prefab-lane-lutCube'),
    ('sticker', 'workbench-prefab-lane-sticker'),
    ('captionStyle', 'workbench-prefab-lane-captionStyle'),
    ('transitionPreset', 'workbench-prefab-lane-transitionPreset'),
    ('playCover', 'workbench-prefab-lane-playCover'),
    ('lookView', 'workbench-prefab-lane-looks'),
    ('playScene', 'workbench-prefab-lane-scenes'),
    ('playProp', 'workbench-prefab-lane-props'),
    (null, 'workbench-prefab-lane-all'),
  ];

  String _activeLaneLabel(BuildContext context) {
    for (final lane in _lanes) {
      if (lane.$1 == _filter) {
        return _creativeText(context, _workbenchLaneKey(lane.$1));
      }
    }
    return _creativeText(context, CreativeLibraryKey.prefabLaneAll);
  }

  @override
  Widget build(BuildContext context) {
    return _creativeLocaleHost(context, _buildBody);
  }

  Widget _buildBody(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final locale = _creativeLocale(context);
    final activeLabel = _activeLaneLabel(context);
    return Material(
      key: const Key('workbench-prefab-media-pane'),
      color: palette.surfaceColor,
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showTitle = constraints.maxHeight >= 36;
          final showLanes = constraints.maxHeight >= 88;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showTitle)
                Flexible(
                  fit: FlexFit.loose,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: AlignmentDirectional.topStart,
                      minHeight: 0,
                      maxHeight: double.infinity,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _creativeText(context, CreativeLibraryKey.prefabLibrary),
                            key: const Key('workbench-media-library-title'),
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: palette.textPrimaryColor,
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
                                color: palette.surfaceRaisedColor,
                                borderRadius: BorderRadius.circular(
                                  EditingBayTokens.cardRadius,
                                ),
                                border: Border.all(
                                  color: palette.accentColor,
                                ),
                              ),
                              child: _creativeRichText(
                                context,
                                key: CreativeLibraryKey.prefabCurrentLane,
                                args: {'lane': activeLabel},
                                style: TextStyle(
                                  color: palette.textPrimaryColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          Directionality(
                            key: const Key('m66_prefab_shell_technical_ltr'),
                            textDirection: TextDirection.ltr,
                            child: Text(
                              _filter ?? 'all',
                              style: TextStyle(
                                color: palette.textSecondaryColor,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                        ],
                      ),
                    ),
                  ),
                ),
              // Translated lane labels can be slightly taller than the zh-CN
              // labels; let this strip shrink and clip instead of overflowing
              // tight drawer heights. With enough height the layout is unchanged.
              if (showLanes)
                Flexible(
                  fit: FlexFit.loose,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: AlignmentDirectional.topStart,
                      minHeight: 0,
                      maxHeight: double.infinity,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                      child: Row(
                        children: [
                          for (final lane in _lanes)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: EditingBayTokens.minTouch,
                                  minHeight: EditingBayTokens.minTouch,
                                ),
                                child: Semantics(
                                  button: true,
                                  selected: _filter == lane.$1,
                                  child: ChoiceChip(
                                    key: Key(lane.$2),
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.padded,
                                    label: Text(
                                      _creativeText(
                                        context,
                                        _workbenchLaneKey(lane.$1),
                                      ),
                                      style: TextStyle(
                                        color: _filter == lane.$1
                                            ? palette.onAccentColor
                                            : palette.textPrimaryColor,
                                        fontWeight: _filter == lane.$1
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    selected: _filter == lane.$1,
                                    selectedColor: palette.accentColor,
                                    backgroundColor: palette.surfaceRaisedColor,
                                    side: BorderSide(
                                      color: _filter == lane.$1
                                          ? palette.accentColor
                                          : palette.hairlineColor,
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
                        ],
                      ),
                    ),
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
                      laneLabels: _localizedShellLaneLabels(context, locale),
                      allLaneLabel: _creativeText(
                        context,
                        CreativeLibraryKey.prefabLaneAll,
                      ),
                      searchHint: _creativeText(
                        context,
                        CreativeLibraryKey.prefabWorkbenchSearchHint,
                      ),
                      applyLabel: _creativeText(
                        context,
                        CreativeLibraryKey.prefabApply,
                      ),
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
    return _creativeLocaleHost(context, _buildBody);
  }

  Widget _buildBody(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final rtl = _creativeIsRtl(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Material(
        color: palette.surfaceRaisedColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: palette.hairlineColor),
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
                    color: palette.surfaceColor,
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: palette.hairlineColor,
                    ),
                  ),
                  child: _creativeRichText(
                    context,
                    key: CreativeLibraryKey.prefabAppliedCount,
                    args: {'count': items.length},
                    ltrArgs: const {'count'},
                    style: TextStyle(
                      color: palette.textSecondaryColor,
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
                    backgroundColor: palette.surfaceColor,
                    side: BorderSide(
                      color: palette.hairlineColor,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                    label: Text(
                      item.label,
                      style: TextStyle(
                        color: palette.textPrimaryColor,
                      ),
                    ),
                    deleteIconColor: palette.textSecondaryColor,
                    tooltip: rtl
                        ? CreativeLibraryCatalog.isolateLtr(item.assetId)
                        : item.assetId,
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
