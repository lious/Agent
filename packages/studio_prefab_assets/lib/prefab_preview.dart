import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'caption_style_presets.dart';
import 'character_look_preview.dart';
import 'prefab_theme.dart';
import 'lut_cube.dart';
import 'prefab_loader.dart';
import 'prefab_registry.dart';
import 'transition_presets.dart';
export 'prefab_theme.dart';

/// User-facing catalog lanes. Keys stay type-stable for tests.
enum PrefabCatalogLane {
  filters('lutCube', 'Filters', 'Filter LUT colour cards'),
  transitions(
    'transitionPreset',
    'Transitions',
    'Admitted transition diagrams',
  ),
  stickers('sticker', 'Stickers', 'Original sticker thumbnails'),
  captions(
    'captionStyle',
    'Caption styles',
    'Readable lettering / caption style cards',
  ),
  looks('lookView', 'Looks', 'Starter three-view placeholders'),
  scenes('playScene', 'Scenes', 'Play and crew scene backgrounds'),
  props('playProp', 'Props', 'Play and clue prop tiles'),
  covers('playCover', 'Covers', 'Play template covers'),
  app('appVisual', 'App', 'Original app marks and empty states');

  const PrefabCatalogLane(this.type, this.label, this.hint);
  final String type, label, hint;

  String get categoryKey => 'prefab-category-$type';
}

bool _isAppVisual(PrefabAsset asset) =>
    asset.type == 'appWordmark' ||
    asset.type == 'appEmptyState' ||
    asset.type == 'appBadge';

String prefabSubcategory(PrefabAsset asset) {
  final value = asset.meta['subcategory'];
  return value is String ? value : '';
}

List<String> prefabTags(PrefabAsset asset) {
  final value = asset.meta['tags'];
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String) item,
  ];
}

bool prefabMatchesQuery(PrefabAsset asset, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  final haystack = [
    asset.id,
    asset.label,
    asset.type,
    prefabSubcategory(asset),
    ...prefabTags(asset),
  ].join(' ').toLowerCase();
  return haystack.contains(needle);
}

/// Browse and preview packable starter prefab assets. Linux/Web safe.
class PrefabAssetBrowser extends StatefulWidget {
  const PrefabAssetBrowser({
    super.key,
    this.loader,
    this.registry,
    this.onClaimCheck,
    this.onApply,
    this.initialFilter,
    this.visibleLanes,
    this.laneLabels,
    this.allLaneLabel,
    this.searchHint,
    this.applyLabel,
    this.initialFavoriteIds = const <String>{},
    this.onFavoritesChanged,
    this.initialRecentIds = const <String>[],
    this.onRecentChanged,
    this.maxRecentCount = 8,
  });

  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;
  final void Function(PrefabRegistry registry)? onClaimCheck;
  final void Function(PrefabAsset asset)? onApply;
  final String? initialFilter;
  final List<PrefabCatalogLane>? visibleLanes;
  final Map<String, String>? laneLabels;
  final String? allLaneLabel;
  final String? searchHint;
  final String? applyLabel;
  final Set<String> initialFavoriteIds;
  final ValueChanged<Set<String>>? onFavoritesChanged;
  final List<String> initialRecentIds;
  final ValueChanged<List<String>>? onRecentChanged;
  final int maxRecentCount;

  static const panelKey = Key('prefab-asset-browser-panel');
  static const honestyKey = Key('prefab-honesty-badge');
  static const favoritesFilterKey = Key('prefab-filter-favorites');
  static const favoritesEmptyKey = Key('prefab-favorites-empty');
  static const favoritesClearFilterKey = Key('prefab-favorites-clear-filter');
  static const recentStripKey = Key('prefab-recent-strip');
  static const clearRecentKey = Key('prefab-recent-clear');
  static const statusBannerKey = Key('prefab-library-status');

  static Key favoriteCardButtonKeyFor(String assetId) =>
      Key('prefab-favorite-card-$assetId');
  static Key favoriteDetailButtonKeyFor(String assetId) =>
      Key('prefab-favorite-detail-$assetId');
  static Key recentChipKeyFor(String assetId) => Key('prefab-recent-$assetId');
  static const honestyCopy =
      'starter prefab pack / original procedural / '
      'I-061, V-026, I-055 and I-036 remain unclaimed';

  @override
  State<PrefabAssetBrowser> createState() => PrefabAssetBrowserState();
}

class PrefabAssetBrowserState extends State<PrefabAssetBrowser> {
  late final PrefabAssetLoader _loader;
  PrefabRegistry? _registry;
  Object? _error;
  String? _filter;
  String? _subcategory;
  String _query = '';
  late final TextEditingController _search;
  String? _selectedId;
  Uint8List? _selectedBytes;
  CubeLut? _selectedLut;
  final _luts = <String, CubeLut>{};
  final _images = <String, Uint8List>{};
  final _captions = <String, CaptionStylePreset>{};
  final _transitions = <String, TransitionPreset>{};
  late Set<String> _favorites;
  late List<String> _recentIds;
  bool _favoritesOnly = false;
  String? _statusMessage;

  int get _effectiveMaxRecent =>
      widget.maxRecentCount < 1 ? 1 : widget.maxRecentCount;

  List<String> _normalizeRecents(Iterable<String> raw) {
    final seen = <String>{};
    final out = <String>[];
    for (final id in raw) {
      if (id.isEmpty || !seen.add(id)) continue;
      out.add(id);
      if (out.length >= _effectiveMaxRecent) break;
    }
    return out;
  }

  @override
  void initState() {
    super.initState();
    _search = TextEditingController();
    _loader = widget.loader ?? PrefabAssetLoader();
    _registry = widget.registry;
    _filter = widget.initialFilter;
    _favorites = Set<String>.from(widget.initialFavoriteIds);
    _recentIds = _normalizeRecents(widget.initialRecentIds);
    if (_registry != null) {
      widget.onClaimCheck?.call(_registry!);
      _hydrate(_registry!);
    } else {
      _load();
    }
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

  @override
  void didUpdateWidget(PrefabAssetBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    final filterChanged = oldWidget.initialFilter != widget.initialFilter;
    final nextFavs = Set<String>.from(widget.initialFavoriteIds);
    final favsChanged = !_setsEqual(oldWidget.initialFavoriteIds, nextFavs) &&
        !_setsEqual(_favorites, nextFavs);
    final nextRecents = _normalizeRecents(widget.initialRecentIds);
    final oldRecents = _normalizeRecents(oldWidget.initialRecentIds);
    final recentsChanged = !_listsEqual(oldRecents, nextRecents) &&
        !_listsEqual(_recentIds, nextRecents);
    if (filterChanged || favsChanged || recentsChanged) {
      setState(() {
        if (filterChanged) {
          _filter = widget.initialFilter;
          _subcategory = null;
        }
        if (favsChanged) {
          _favorites = nextFavs;
        }
        if (recentsChanged) {
          _recentIds = nextRecents;
        }
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final registry = await _loader.loadRegistry();
      if (!mounted) return;
      setState(() => _registry = registry);
      widget.onClaimCheck?.call(registry);
      await _hydrate(registry);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  Future<void> _hydrate(PrefabRegistry registry) async {
    try {
      for (final asset in registry.ofType('lutCube')) {
        _luts[asset.id] = await _loader.loadLut(asset.id);
      }
      final thumbs = <String, String>{};
      for (final asset in registry.ofType('sticker')) {
        final thumb = asset.meta['thumbnail'];
        if (thumb is String) thumbs[asset.id] = thumb;
      }
      for (final asset in [
        ...registry.ofType('lookView'),
        ...registry.ofType('characterLookView'),
        ...registry.ofType('lookExpression'),
        ...registry.ofType('playCover'),
        ...registry.ofType('playScene'),
        ...registry.assets.where(_isAppVisual),
      ]) {
        final png = asset.meta['png'];
        if (png is String) thumbs[asset.id] = png;
      }
      for (final asset in registry.ofType('playProp')) {
        final thumb = asset.meta['thumbnail'];
        if (thumb is String) thumbs[asset.id] = thumb;
      }
      for (final entry in thumbs.entries) {
        _images[entry.key] = await _loader.loadBytes(entry.value);
      }
      for (final style in (await _loader.loadCaptionStyles()).styles) {
        _captions[style.id] = style;
      }
      for (final preset in (await _loader.loadTransitions()).presets) {
        _transitions[preset.id] = preset;
      }
      if (!mounted) return;
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  Future<void> _select(PrefabAsset asset) async {
    setState(() {
      _selectedId = asset.id;
      _selectedBytes = null;
      _selectedLut = _luts[asset.id];
    });
    try {
      final bytes = await _loader.loadVerified(asset.id);
      CubeLut? lut = _luts[asset.id];
      if (asset.type == 'lutCube') {
        lut = CubeLut.parse(bytes);
      }
      if (!mounted) return;
      setState(() {
        _selectedBytes = bytes;
        _selectedLut = lut;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  List<PrefabAsset> _laneItems(
    PrefabRegistry registry,
    PrefabCatalogLane lane,
  ) {
    if (lane == PrefabCatalogLane.app) {
      return [
        for (final asset in registry.assets)
          if (_isAppVisual(asset)) asset,
      ];
    }
    if (lane == PrefabCatalogLane.looks) {
      return [
        ...registry.ofType('lookView'),
        ...registry.ofType('characterLookView'),
      ];
    }
    return registry.ofType(lane.type).toList();
  }

  List<PrefabAsset> _visible(PrefabRegistry registry) {
    List<PrefabAsset> items;
    if (_filter == null) {
      items = [
        for (final lane in PrefabCatalogLane.values)
          ..._laneItems(registry, lane),
      ];
    } else if (_filter == 'appVisual') {
      items = _laneItems(registry, PrefabCatalogLane.app);
    } else if (_filter == 'lookView') {
      items = _laneItems(registry, PrefabCatalogLane.looks);
    } else {
      items = registry.ofType(_filter!).toList();
    }
    if (_subcategory != null) {
      items = [
        for (final asset in items)
          if (prefabSubcategory(asset) == _subcategory) asset,
      ];
    }
    if (_query.trim().isNotEmpty) {
      items = [
        for (final asset in items)
          if (prefabMatchesQuery(asset, _query)) asset,
      ];
    }
    if (_favoritesOnly) {
      items = [
        for (final asset in items)
          if (_favorites.contains(asset.id)) asset,
      ];
    }
    return items;
  }

  List<PrefabAsset> _recentAssets(PrefabRegistry registry) {
    final byId = <String, PrefabAsset>{
      for (final asset in registry.assets) asset.id: asset,
    };
    return [
      for (final id in _recentIds)
        if (byId.containsKey(id)) byId[id]!,
    ];
  }

  void _toggleFavorite(PrefabAsset asset) {
    final added = !_favorites.contains(asset.id);
    setState(() {
      if (added) {
        _favorites.add(asset.id);
        _statusMessage = '已收藏：${asset.label}';
      } else {
        _favorites.remove(asset.id);
        _statusMessage = '已取消收藏：${asset.label}';
      }
    });
    widget.onFavoritesChanged?.call(Set<String>.unmodifiable(_favorites));
  }

  void _applyAsset(PrefabAsset asset) {
    setState(() {
      _recentIds = _normalizeRecents([asset.id, ..._recentIds]);
      _statusMessage = '已应用：${asset.label}';
    });
    widget.onRecentChanged?.call(List<String>.unmodifiable(_recentIds));
    widget.onApply?.call(asset);
  }

  void _selectRecentAsset(PrefabAsset asset) {
    setState(() {
      _filter = null;
      _subcategory = null;
      if (_favoritesOnly && !_favorites.contains(asset.id)) {
        _favoritesOnly = false;
      }
      _statusMessage = '已定位最近使用：${asset.label}，确认后可点击应用';
    });
    _select(asset);
  }

  void _clearRecents() {
    setState(() {
      _recentIds = <String>[];
      _statusMessage = '已清空最近使用';
    });
    widget.onRecentChanged?.call(const <String>[]);
  }

  List<String> _subcategories(PrefabRegistry registry) {
    final items = _filter == null
        ? [
            for (final lane in PrefabCatalogLane.values)
              ..._laneItems(registry, lane),
          ]
        : _filter == 'appVisual'
        ? _laneItems(registry, PrefabCatalogLane.app)
        : _filter == 'lookView'
        ? _laneItems(registry, PrefabCatalogLane.looks)
        : registry.ofType(_filter!).toList();
    final seen = <String>{};
    final labels = <String>[];
    for (final asset in items) {
      final value = prefabSubcategory(asset);
      if (value.isEmpty || !seen.add(value)) continue;
      labels.add(value);
    }
    return labels;
  }

  List<PrefabCatalogLane> get _lanes =>
      widget.visibleLanes ?? PrefabCatalogLane.values;

  String _laneLabel(String type) {
    final override = widget.laneLabels?[type];
    if (override != null) return override;
    if (type == 'all') return widget.allLaneLabel ?? 'All';
    for (final lane in _lanes) {
      if (lane.type == type) return lane.label;
    }
    return type;
  }

  void _setLane(String? type) {
    setState(() {
      _filter = type;
      _subcategory = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highContrast = PrefabBayColors.looksLikeHighContrast(theme);
    final canvas = highContrast
        ? theme.colorScheme.surface
        : PrefabBayColors.canvas;
    final surface = highContrast
        ? theme.colorScheme.surface
        : PrefabBayColors.surface;
    final raised = highContrast
        ? theme.colorScheme.surface
        : PrefabBayColors.surfaceRaised;
    final ink = highContrast
        ? theme.colorScheme.onSurface
        : PrefabBayColors.textPrimary;
    final muted = highContrast
        ? theme.colorScheme.onSurface
        : PrefabBayColors.textSecondary;
    final registry = _registry;
    final items = registry == null ? const <PrefabAsset>[] : _visible(registry);
    return Material(
      key: const Key('prefab-browser-canvas'),
      color: canvas,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: SingleChildScrollView(
          key: PrefabAssetBrowser.panelKey,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: PrefabAssetBrowser.honestyCopy,
                child: Container(
                  key: PrefabAssetBrowser.honestyKey,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: surface,
                    border: Border.all(
                      color: highContrast
                          ? theme.colorScheme.onSurface
                          : PrefabBayColors.hairline,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    PrefabAssetBrowser.honestyCopy,
                    style: TextStyle(color: ink, fontSize: 14, height: 1.3),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  key: const Key('prefab-load-error'),
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('$_error', style: TextStyle(color: muted)),
                ),
              if (registry != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  label: 'Search prefab assets',
                  textField: true,
                  child: TextField(
                    key: const Key('prefab-search-field'),
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    style: TextStyle(color: ink, fontSize: 14),
                    decoration: InputDecoration(
                      hintText:
                          widget.searchHint ??
                          'Search labels, tags, or subcategories',
                      hintStyle: TextStyle(color: muted),
                      filled: true,
                      fillColor: surface,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip(
                      _laneLabel('all'),
                      'all',
                      _filter == null,
                      () => _setLane(null),
                      ink,
                      surface,
                      key: const Key('prefab-category-all'),
                    ),
                    for (final lane in _lanes)
                      _chip(
                        _laneLabel(lane.type),
                        lane.type,
                        _filter == lane.type,
                        () => _setLane(lane.type),
                        ink,
                        surface,
                        key: Key(lane.categoryKey),
                        hint: lane.hint,
                      ),
                    _chip(
                      '仅看收藏 (${_favorites.length})',
                      'favorites',
                      _favoritesOnly,
                      () => setState(() {
                        _favoritesOnly = !_favoritesOnly;
                        _statusMessage = _favoritesOnly
                            ? '已开启仅看收藏筛选'
                            : '已显示全部预制资源';
                      }),
                      ink,
                      surface,
                      key: PrefabAssetBrowser.favoritesFilterKey,
                      hint: '仅看收藏 (${_favorites.length})',
                    ),
                  ],
                ),
                if (_statusMessage != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    label: _statusMessage,
                    child: Container(
                      key: PrefabAssetBrowser.statusBannerKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: highContrast ? ink : PrefabBayColors.hairline,
                        ),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(color: ink, fontSize: 12),
                      ),
                    ),
                  ),
                ],
                if (_recentAssets(registry).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    key: PrefabAssetBrowser.recentStripKey,
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: highContrast ? ink : PrefabBayColors.hairline,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '最近使用（点击定位预览）',
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                            _chip(
                              '清空最近',
                              'clear-recent',
                              false,
                              _clearRecents,
                              ink,
                              raised,
                              key: PrefabAssetBrowser.clearRecentKey,
                              hint: '清空最近使用列表',
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final recent in _recentAssets(registry))
                              _chip(
                                recent.label,
                                'recent-${recent.id}',
                                _selectedId == recent.id,
                                () => _selectRecentAsset(recent),
                                ink,
                                raised,
                                key: PrefabAssetBrowser.recentChipKeyFor(
                                  recent.id,
                                ),
                                hint: '定位最近使用 ${recent.label}',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (_filter != null && _subcategories(registry).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    key: const Key('prefab-subcategory-row'),
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final sub in _subcategories(registry))
                        _chip(
                          sub,
                          sub,
                          _subcategory == sub,
                          () => setState(() {
                            _subcategory = _subcategory == sub ? null : sub;
                          }),
                          ink,
                          surface,
                          key: Key('prefab-subcategory-$sub'),
                          hint: 'Subcategory $sub',
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  '${items.length} visible · ${registry.assets.length} packed · ${registry.license} · commercial=${registry.rights.commercial} · original procedural',
                  key: const Key('prefab-registry-summary'),
                  style: TextStyle(color: muted, fontSize: 13),
                ),
                Text(
                  '${items.length} of ${registry.assets.length} visible · CC0-1.0 original',
                  key: const Key('prefab-asset-count'),
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Semantics(
                  label: 'Original CC0-1.0 license badge',
                  child: Text(
                    'CC0-1.0 · original procedural · third-party capture=false',
                    key: const Key('prefab-license-badge'),
                    style: TextStyle(
                      color: highContrast ? ink : PrefabBayColors.statusOk,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (_filter == 'lookView') ...[
                  const SizedBox(height: 12),
                  CharacterLookPreview(loader: _loader),
                ],
                const SizedBox(height: 12),
                if (_favoritesOnly && items.isEmpty)
                  Container(
                    key: PrefabAssetBrowser.favoritesEmptyKey,
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: highContrast ? ink : PrefabBayColors.hairline,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '当前筛选条件下暂无已收藏的预制资源',
                          style: TextStyle(color: ink, fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        _chip(
                          '查看全部',
                          'clear-favorites-filter',
                          false,
                          () => setState(() {
                            _favoritesOnly = false;
                            _statusMessage = '已显示全部预制资源';
                          }),
                          ink,
                          raised,
                          key: PrefabAssetBrowser.favoritesClearFilterKey,
                          hint: '取消仅看收藏并查看全部资源',
                        ),
                      ],
                    ),
                  )
                else
                  Wrap(
                    key: const Key('prefab-card-grid'),
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final asset in items)
                        _card(asset, ink, muted, surface, raised, highContrast),
                    ],
                  ),
                if (_selectedId != null) _detail(ink, muted, surface, raised),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(
    String label,
    String type,
    bool selected,
    VoidCallback onTap,
    Color ink,
    Color surface, {
    Key? key,
    String? hint,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        label: hint ?? 'Filter $label',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Material(
            color: selected ? PrefabBayColors.accent : surface,
            borderRadius: BorderRadius.circular(8),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: key,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? PrefabBayColors.onAccent : ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool _wideCard(PrefabAsset asset) =>
      asset.type == 'playCover' || asset.type == 'playScene';

  Widget _card(
    PrefabAsset asset,
    Color ink,
    Color muted,
    Color surface,
    Color raised,
    bool highContrast,
  ) {
    final selected = _selectedId == asset.id;
    final duration = PrefabBayColors.chromeDuration(context);
    return Semantics(
      button: true,
      label: '${asset.label} ${asset.type}',
      child: AnimatedScale(
        scale: selected ? 1.02 : 1,
        duration: duration,
        child: Material(
          color: surface,
          elevation: selected ? 2 : 0,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: Key('prefab-card-${asset.id}'),
            onTap: () => _select(asset),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: 48,
                minHeight: 48,
                maxWidth: _wideCard(asset) ? 260 : 200,
              ),
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: selected
                        ? PrefabBayColors.accent
                        : (highContrast ? ink : PrefabBayColors.hairline),
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: _wideCard(asset) ? 96 : 72,
                        width: _wideCard(asset) ? 244 : 184,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: raised,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: _preview(asset),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        asset.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: ink, fontSize: 13, height: 1.2),
                      ),
                      Text(
                        prefabSubcategory(asset).isEmpty
                            ? '${asset.type} · ${asset.license}'
                            : '${prefabSubcategory(asset)} · ${asset.license}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _favoriteButton(
                            asset,
                            key: PrefabAssetBrowser.favoriteCardButtonKeyFor(
                              asset.id,
                            ),
                            ink: ink,
                            surface: raised,
                          ),
                          if (widget.onApply != null)
                            FilledButton(
                              key: Key('prefab-apply-card-${asset.id}'),
                              onPressed: () => _applyAsset(asset),
                              child: Text(
                                widget.applyLabel ?? 'Apply',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _preview(PrefabAsset asset) {
    if (asset.type == 'lutCube' && _luts[asset.id] != null) {
      return PrefabLutSwatch(
        key: Key('prefab-lut-swatch-${asset.id}'),
        lut: _luts[asset.id]!,
      );
    }
    final transition = _transitions[asset.id];
    if (transition != null) {
      return PrefabTransitionDiagram(
        key: Key('prefab-transition-diagram-${asset.id}'),
        preset: transition,
      );
    }
    final caption = _captions[asset.id];
    if (caption != null) {
      return PrefabCaptionStylePreview(
        key: Key('prefab-caption-preview-${asset.id}'),
        style: caption,
      );
    }
    final image = _images[asset.id];
    if (image != null) {
      return Padding(
        padding: const EdgeInsets.all(4),
        child: Image.memory(
          image,
          key: Key('prefab-thumb-${asset.id}'),
          fit: BoxFit.contain,
          filterQuality: FilterQuality.none,
        ),
      );
    }
    return const SizedBox.expand();
  }

  Widget _favoriteButton(
    PrefabAsset asset, {
    required Key key,
    required Color ink,
    required Color surface,
  }) {
    final isFav = _favorites.contains(asset.id);
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: isFav,
        label: isFav ? '取消收藏 ${asset.label}' : '收藏 ${asset.label}',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Material(
            color: isFav ? PrefabBayColors.accent : surface,
            borderRadius: BorderRadius.circular(8),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: key,
              onTap: () => _toggleFavorite(asset),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                child: Text(
                  isFav ? '★ 已收藏' : '☆ 收藏',
                  style: TextStyle(
                    color: isFav ? PrefabBayColors.onAccent : ink,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _detail(Color ink, Color muted, Color surface, Color raised) {
    final asset = _registry!.byId(_selectedId!);
    return Container(
      key: const Key('prefab-asset-detail'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PrefabBayColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(asset.label, style: TextStyle(color: ink, fontSize: 16)),
          const SizedBox(height: 6),
          Text('id=${asset.id}', style: TextStyle(color: muted, fontSize: 12)),
          if (prefabSubcategory(asset).isNotEmpty)
            Text(
              'subcategory=${prefabSubcategory(asset)}',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          if (prefabTags(asset).isNotEmpty)
            Text(
              'tags=${prefabTags(asset).join(', ')}',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          Text(
            key: const Key('prefab-detail-license'),
            'license=${asset.license} commercial=${asset.rights.commercial} origin=${asset.rights.origin}',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          Text(
            key: const Key('prefab-detail-sha256'),
            'sha256=${asset.sha256}',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          if (_selectedLut != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              key: Key('prefab-lut-swatch-${asset.id}'),
              height: 36,
              width: double.infinity,
              child: PrefabLutSwatch(lut: _selectedLut!),
            ),
          ],
          if (_transitions[asset.id] != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              width: double.infinity,
              child: PrefabTransitionDiagram(preset: _transitions[asset.id]!),
            ),
          ],
          if (_captions[asset.id] != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 56,
              width: double.infinity,
              child: PrefabCaptionStylePreview(style: _captions[asset.id]!),
            ),
          ],
          if (_selectedBytes != null &&
              (asset.mediaType == 'image/png' ||
                  hasPngSignature(_selectedBytes!)))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Image.memory(
                _selectedBytes!,
                key: Key('prefab-raster-${asset.id}'),
                height: 96,
                filterQuality: FilterQuality.none,
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _favoriteButton(
                asset,
                key: PrefabAssetBrowser.favoriteDetailButtonKeyFor(asset.id),
                ink: ink,
                surface: raised,
              ),
              if (widget.onApply != null)
                FilledButton(
                  key: Key('prefab-apply-${asset.id}'),
                  onPressed: () => _applyAsset(asset),
                  child: Text(widget.applyLabel ?? 'Apply'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Deterministic LUT preview: a 32-stop gray ramp plus six color chips,
/// shown as a single before/after strip (input on the top half, mapped
/// output on the bottom half).
class PrefabLutSwatch extends StatelessWidget {
  const PrefabLutSwatch({super.key, required this.lut});

  final CubeLut lut;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _LutSwatchPainter(lut));
  }
}

class _LutSwatchPainter extends CustomPainter {
  _LutSwatchPainter(this.lut);

  final CubeLut lut;

  static const chips = <List<double>>[
    [0.2, 0.2, 0.2],
    [0.5, 0.5, 0.5],
    [0.85, 0.85, 0.85],
    [0.76, 0.58, 0.48],
    [0.15, 0.35, 0.75],
    [0.20, 0.55, 0.22],
    [1, 0, 0],
    [0, 1, 0],
    [0, 0, 1],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rampWidth = size.width * 0.46;
    const stops = 32;
    final stopW = rampWidth / stops;
    for (var i = 0; i < stops; i++) {
      final t = i / (stops - 1);
      final x = i * stopW;
      canvas.drawRect(
        Rect.fromLTWH(x, 0, stopW + 0.5, size.height / 2),
        Paint()..color = Color.fromARGB(255, _ch(t), _ch(t), _ch(t)),
      );
      final mapped = lut.sample(t, t, t);
      canvas.drawRect(
        Rect.fromLTWH(x, size.height / 2, stopW + 0.5, size.height / 2),
        Paint()
          ..color = Color.fromARGB(
            255,
            _ch(mapped[0]),
            _ch(mapped[1]),
            _ch(mapped[2]),
          ),
      );
    }
    final chipW = (size.width - rampWidth) / chips.length;
    for (var i = 0; i < chips.length; i++) {
      final chip = chips[i];
      final x = rampWidth + i * chipW;
      canvas.drawRect(
        Rect.fromLTWH(x, 0, chipW, size.height / 2),
        Paint()
          ..color = Color.fromARGB(
            255,
            _ch(chip[0]),
            _ch(chip[1]),
            _ch(chip[2]),
          ),
      );
      final mapped = lut.sample(chip[0], chip[1], chip[2]);
      canvas.drawRect(
        Rect.fromLTWH(x, size.height / 2, chipW, size.height / 2),
        Paint()
          ..color = Color.fromARGB(
            255,
            _ch(mapped[0]),
            _ch(mapped[1]),
            _ch(mapped[2]),
          ),
      );
    }
  }

  int _ch(double v) => (v.clamp(0.0, 1.0) * 255).round();

  @override
  bool shouldRepaint(covariant _LutSwatchPainter oldDelegate) =>
      oldDelegate.lut != lut;
}

/// Original schematic for an admitted dissolve or incomingLuma preset.
/// This is a diagram, not a brand transition thumbnail and not a render.
class PrefabTransitionDiagram extends StatelessWidget {
  const PrefabTransitionDiagram({super.key, required this.preset});

  final TransitionPreset preset;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TransitionPainter(preset),
      child: const SizedBox.expand(),
    );
  }
}

class _TransitionPainter extends CustomPainter {
  _TransitionPainter(this.preset);

  final TransitionPreset preset;

  @override
  void paint(Canvas canvas, Size size) {
    final a = Paint()..color = const Color(0xFF4A5163);
    final b = Paint()..color = const Color(0xFF8EC0FF);
    final mid = size.width * 0.5;
    if (preset.kind == 'dissolve') {
      canvas.drawRect(Rect.fromLTWH(0, 0, mid + 8, size.height), a);
      final fade = Paint()
        ..shader = LinearGradient(
          colors: const [Color(0x00000000), Color(0xFF8EC0FF)],
        ).createShader(Rect.fromLTWH(mid - 24, 0, 48, size.height));
      canvas.drawRect(
        Rect.fromLTWH(mid - 8, 0, size.width - mid + 8, size.height),
        b,
      );
      canvas.drawRect(Rect.fromLTWH(mid - 24, 0, 48, size.height), fade);
    } else {
      // incomingLuma: A left, B right, threshold bar whose thickness
      // follows softness. Invert swaps the fills.
      final left = preset.invert == true ? b : a;
      final right = preset.invert == true ? a : b;
      canvas.drawRect(Rect.fromLTWH(0, 0, mid, size.height), left);
      canvas.drawRect(
        Rect.fromLTWH(mid, 0, size.width - mid, size.height),
        right,
      );
      final soft = ((preset.softness ?? 0.1) * size.width).clamp(4.0, 28.0);
      final bar = Paint()..color = const Color(0xFFF4F6FA);
      canvas.drawRect(
        Rect.fromLTWH(mid - soft / 2, 4, soft, size.height - 8),
        bar,
      );
    }
    final total = preset.beforeSeconds + preset.afterSeconds;
    final beforeW = size.width * (preset.beforeSeconds / total);
    final rhythm = Paint()..color = const Color(0xFFE8C15A);
    canvas.drawRect(Rect.fromLTWH(0, size.height - 5, beforeW, 5), rhythm);
    canvas.drawRect(
      Rect.fromLTWH(beforeW, size.height - 5, size.width - beforeW, 5),
      Paint()..color = const Color(0xFF8ED9A4),
    );
    final ticks = total <= 0.4
        ? 6
        : total <= 1.0
        ? 4
        : 3;
    final tick = Paint()..color = const Color(0xFFF4F6FA);
    for (var i = 1; i < ticks; i++) {
      final x = size.width * (i / ticks);
      canvas.drawRect(Rect.fromLTWH(x, size.height - 7, 1.5, 7), tick);
    }
  }

  @override
  bool shouldRepaint(covariant _TransitionPainter oldDelegate) =>
      oldDelegate.preset != preset;
}

/// Readable lettering / caption-style preview. Uses the generic
/// sans-serif family already declared in the preset; no font file is
/// embedded and no third-party lettering pack is referenced.
class PrefabCaptionStylePreview extends StatelessWidget {
  const PrefabCaptionStylePreview({super.key, required this.style});

  final CaptionStylePreset style;

  static const sample = 'Aa';

  @override
  Widget build(BuildContext context) {
    final fill = _hex(style.primaryColour);
    final outline = _hex(style.outlineColour);
    final back = _hex(style.backColour);
    final plate = style.highlightFill != null
        ? _hex(style.highlightFill!)
        : (style.id.contains('bar') ||
                  style.id.contains('pill') ||
                  style.id.contains('chip') ||
                  style.id.contains('card') ||
                  style.id.contains('info')
              ? back
              : const Color(0xFF1B1E28));
    final outer = style.outline <= 0
        ? 0.0
        : style.outline.toDouble().clamp(1, 8).toDouble();
    final inner = style.outlineInner <= 0
        ? 0.0
        : style.outlineInner.toDouble().clamp(1, 6).toDouble();
    final shadows = <Shadow>[
      if (style.shadow > 0)
        Shadow(
          color: back.withValues(alpha: 0.85),
          offset: Offset(0, style.shadow.toDouble()),
          blurRadius: style.shadow.toDouble() * 1.4,
        ),
      if (style.glow > 0)
        Shadow(
          color: (style.accentColour != null ? _hex(style.accentColour!) : fill)
              .withValues(alpha: 0.7),
          offset: Offset.zero,
          blurRadius: style.glow.toDouble() * 1.8,
        ),
    ];
    final pad = style.padding;
    final lettering = <Widget>[
      if (outer > 0)
        Text(
          sample,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: style.lineHeight <= 0 ? 1 : style.lineHeight,
            letterSpacing: style.letterSpacing,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = outer
              ..color = outline,
            shadows: shadows,
          ),
        ),
      if (inner > 0)
        Text(
          sample,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: style.lineHeight <= 0 ? 1 : style.lineHeight,
            letterSpacing: style.letterSpacing,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = inner
              ..color = back,
          ),
        ),
      Text(
        sample,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          height: style.lineHeight <= 0 ? 1 : style.lineHeight,
          letterSpacing: style.letterSpacing,
          color: fill,
          shadows: outer > 0 ? const [] : shadows,
        ),
      ),
    ];
    Widget text = Stack(alignment: Alignment.center, children: lettering);
    if (style.gradientEndColour != null) {
      text = ShaderMask(
        shaderCallback: (rect) =>
            LinearGradient(colors: [fill, _hex(style.gradientEndColour!)])
                .createShader(rect),
        blendMode: BlendMode.srcIn,
        child: text,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: plate.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(
          style.cornerRadius > 0
              ? style.cornerRadius.clamp(0, 18).toDouble()
              : 4,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          pad.isEmpty ? 4 : pad[0].clamp(0, 16).toDouble(),
          pad.length > 1 ? pad[1].clamp(0, 12).toDouble() : 4,
          pad.length > 2 ? pad[2].clamp(0, 16).toDouble() : 4,
          pad.length > 3 ? pad[3].clamp(0, 12).toDouble() : 4,
        ),
        child: Center(child: text),
      ),
    );
  }

  static Color _hex(String rgb) {
    final value = int.parse(rgb, radix: 16);
    return Color(0xFF000000 | value);
  }
}
