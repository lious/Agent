import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'caption_style_presets.dart';
import 'lut_cube.dart';
import 'prefab_loader.dart';
import 'prefab_registry.dart';
import 'transition_presets.dart';

/// Dark-bay colors compatible with the already-planned 12D workbench
/// visual language and the Increment 4.90/4.91 editing-bay tokens.
/// This is not a second token API, does not overwrite an I-055
/// high-contrast paper/ink theme, and does not copy any third-party
/// editor's assets, icons, fonts, names, or brand marks. The card
/// hierarchy borrows only a generic professional NLE information
/// structure: high-contrast dark bay, clear toolbar / card / detail
/// layers, and restrained 120 ms chrome feedback.
final class PrefabBayColors {
  const PrefabBayColors._();

  static const canvas = Color(0xFF12141A);
  static const surface = Color(0xFF1B1E28);
  static const surfaceRaised = Color(0xFF242833);
  static const hairline = Color(0xFF4A5163);
  static const accent = Color(0xFF8EC0FF);
  static const onAccent = Color(0xFF0B1220);
  static const textPrimary = Color(0xFFF4F6FA);
  static const textSecondary = Color(0xFFC8CEDA);
  static const statusOk = Color(0xFF8ED9A4);
  static const statusWarn = Color(0xFFE8C15A);

  static bool looksLikeHighContrast(ThemeData theme) =>
      theme.colorScheme.surface == const Color(0xFFFFFFFF) &&
      theme.colorScheme.onSurface == const Color(0xFF000000);

  /// 12D: chrome motion is zero when reduced motion is on. This never
  /// strips authored program motion; the browser has no autoplay or
  /// flicker preview.
  static Duration chromeDuration(BuildContext context) {
    final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Duration(milliseconds: reduced ? 0 : 120);
  }
}

/// User-facing catalog lanes. Keys stay type-stable for tests.
enum PrefabCatalogLane {
  filters('lutCube', 'Filters', 'Filter LUT colour cards'),
  transitions('transitionPreset', 'Transitions', 'Admitted transition diagrams'),
  stickers('sticker', 'Stickers', 'Original sticker thumbnails'),
  captions('captionStyle', 'Caption styles', 'Readable lettering / caption style cards'),
  looks('lookView', 'Looks', 'Starter three-view placeholders'),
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

/// Browse and preview packable starter prefab assets. Linux/Web safe.
class PrefabAssetBrowser extends StatefulWidget {
  const PrefabAssetBrowser({
    super.key,
    this.loader,
    this.registry,
    this.onClaimCheck,
  });

  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;
  final void Function(PrefabRegistry registry)? onClaimCheck;

  static const panelKey = Key('prefab-asset-browser-panel');
  static const honestyKey = Key('prefab-honesty-badge');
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
  String? _selectedId;
  Uint8List? _selectedBytes;
  CubeLut? _selectedLut;
  final _luts = <String, CubeLut>{};
  final _images = <String, Uint8List>{};
  final _captions = <String, CaptionStylePreset>{};
  final _transitions = <String, TransitionPreset>{};

  @override
  void initState() {
    super.initState();
    _loader = widget.loader ?? PrefabAssetLoader();
    _registry = widget.registry;
    if (_registry != null) {
      widget.onClaimCheck?.call(_registry!);
      _hydrate(_registry!);
    } else {
      _load();
    }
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
        ...registry.ofType('playCover'),
        ...registry.assets.where(_isAppVisual),
      ]) {
        final png = asset.meta['png'];
        if (png is String) thumbs[asset.id] = png;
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

  List<PrefabAsset> _laneItems(PrefabRegistry registry, PrefabCatalogLane lane) {
    if (lane == PrefabCatalogLane.app) {
      return [for (final asset in registry.assets) if (_isAppVisual(asset)) asset];
    }
    return registry.ofType(lane.type).toList();
  }

  List<PrefabAsset> _visible(PrefabRegistry registry) {
    if (_filter == null) {
      return [
        for (final lane in PrefabCatalogLane.values) ..._laneItems(registry, lane),
      ];
    }
    if (_filter == 'appVisual') {
      return _laneItems(registry, PrefabCatalogLane.app);
    }
    return registry.ofType(_filter!).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highContrast = PrefabBayColors.looksLikeHighContrast(theme);
    final canvas = highContrast ? theme.colorScheme.surface : PrefabBayColors.canvas;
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
        child: ListView(
          key: PrefabAssetBrowser.panelKey,
          padding: const EdgeInsets.all(16),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip(
                    'All',
                    'all',
                    _filter == null,
                    () => setState(() => _filter = null),
                    ink,
                    surface,
                  ),
                  for (final lane in PrefabCatalogLane.values)
                    _chip(
                      lane.label,
                      lane.type,
                      _filter == lane.type,
                      () => setState(() => _filter = lane.type),
                      ink,
                      surface,
                      key: Key(lane.categoryKey),
                      hint: lane.hint,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${items.length} assets · ${registry.license} · commercial=${registry.rights.commercial}',
                key: const Key('prefab-registry-summary'),
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 12),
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
    return Semantics(
      button: true,
      label: hint ?? 'Filter $label',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Material(
          color: selected ? PrefabBayColors.accent : surface,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: key,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
    );
  }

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
              constraints: const BoxConstraints(
                minWidth: 48,
                minHeight: 48,
                maxWidth: 200,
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
                        height: 72,
                        width: 184,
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
                        style: TextStyle(
                          color: ink,
                          fontSize: 13,
                          height: 1.2,
                        ),
                      ),
                      Text(
                        '${asset.type} · ${asset.license}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: muted, fontSize: 11),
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
    [1, 0, 0],
    [0, 1, 0],
    [0, 0, 1],
    [1, 1, 0],
    [0, 1, 1],
    [1, 0, 1],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rampWidth = size.width * 0.7;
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
      canvas.drawRect(Rect.fromLTWH(mid - 8, 0, size.width - mid + 8, size.height), b);
      canvas.drawRect(Rect.fromLTWH(mid - 24, 0, 48, size.height), fade);
    } else {
      // incomingLuma: A left, B right, threshold bar whose thickness
      // follows softness. Invert swaps the fills.
      final left = preset.invert == true ? b : a;
      final right = preset.invert == true ? a : b;
      canvas.drawRect(Rect.fromLTWH(0, 0, mid, size.height), left);
      canvas.drawRect(Rect.fromLTWH(mid, 0, size.width - mid, size.height), right);
      final soft = ((preset.softness ?? 0.1) * size.width).clamp(4.0, 28.0);
      final bar = Paint()..color = const Color(0xFFF4F6FA);
      canvas.drawRect(
        Rect.fromLTWH(mid - soft / 2, 4, soft, size.height - 8),
        bar,
      );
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
    final width = style.outline.toDouble().clamp(1, 6).toDouble();
    final shadows = style.shadow <= 0
        ? const <Shadow>[]
        : [
            Shadow(
              color: back.withValues(alpha: 0.85),
              offset: Offset(0, style.shadow.toDouble()),
              blurRadius: style.shadow.toDouble() * 1.4,
            ),
          ];
    final bar = style.id.endsWith('bar-readable') ||
        style.id.endsWith('lower-third-documentary');
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bar ? back.withValues(alpha: 0.92) : const Color(0xFF1B1E28),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              sample,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1,
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = width
                  ..color = outline,
                shadows: shadows,
              ),
            ),
            Text(
              sample,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1,
                color: fill,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _hex(String rgb) {
    final value = int.parse(rgb, radix: 16);
    return Color(0xFF000000 | value);
  }
}
