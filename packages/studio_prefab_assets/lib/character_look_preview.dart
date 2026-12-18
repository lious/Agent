import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'look_catalog.dart';
import 'prefab_loader.dart';
import 'prefab_theme.dart';

/// Interactive original 2D three-view / expression preview.
///
/// This is a starter placeholder browser, not a glTF runtime, not a
/// captured likeness, and not a claim that I-061 or V-026 is complete.
class CharacterLookPreview extends StatefulWidget {
  const CharacterLookPreview({
    super.key,
    this.loader,
    this.catalog,
    this.selectedLookId,
    this.onLookSelected,
  });

  final PrefabAssetLoader? loader;
  final LookCatalog? catalog;
  final String? selectedLookId;
  final ValueChanged<String>? onLookSelected;

  static const panelKey = Key('prefab-character-look-preview');
  static const honestyKey = Key('prefab-look-honesty-badge');
  static const honestyCopy =
      'original 2D starter placeholder / not glTF / not NeRF / I-061 and V-026 unclaimed';

  @override
  State<CharacterLookPreview> createState() => CharacterLookPreviewState();
}

class CharacterLookPreviewState extends State<CharacterLookPreview> {
  late final PrefabAssetLoader _loader;
  LookCatalog? _catalog;
  Object? _error;
  String? _lookId;
  String _role = 'front';
  String _expression = 'neutral';
  final _images = <String, Uint8List>{};

  String _resolveLookId(LookCatalog catalog, String? preferred) {
    if (preferred != null &&
        catalog.looks.any((item) => item.lookId == preferred)) {
      return preferred;
    }
    return catalog.looks.first.lookId;
  }

  @override
  void initState() {
    super.initState();
    _loader = widget.loader ?? PrefabAssetLoader();
    _catalog = widget.catalog;
    if (_catalog != null) {
      _lookId = _resolveLookId(_catalog!, widget.selectedLookId);
      _hydrate(_catalog!);
    } else {
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant CharacterLookPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final catalog = _catalog;
    final nextId = widget.selectedLookId;
    if (catalog != null &&
        nextId != null &&
        nextId != oldWidget.selectedLookId &&
        nextId != _lookId &&
        catalog.looks.any((item) => item.lookId == nextId)) {
      _lookId = nextId;
      _role = 'front';
      _expression = 'neutral';
    }
  }

  Future<void> _load() async {
    try {
      final catalog = await _loader.loadLookCatalog();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _lookId = _resolveLookId(catalog, widget.selectedLookId);
      });
      await _hydrate(catalog);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  Future<void> _hydrate(LookCatalog catalog) async {
    try {
      for (final look in catalog.looks) {
        for (final view in look.roles.values) {
          _images['${look.lookId}:${view.role}'] = await _loader.loadBytes(
            view.pngPath,
          );
        }
        for (final view in look.expressions.values) {
          _images['${look.lookId}:expr:${view.expression}'] = await _loader
              .loadBytes(view.pngPath);
        }
      }
      if (!mounted) return;
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highContrast = PrefabBayColors.looksLikeHighContrast(theme);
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
    final catalog = _catalog;
    final look = catalog == null || _lookId == null
        ? null
        : catalog.byId(_lookId!);
    final duration = PrefabBayColors.chromeDuration(context);
    final viewImage = look == null ? null : _images['${look.lookId}:$_role'];
    final exprImage = look == null
        ? null
        : _images['${look.lookId}:expr:$_expression'];
    return Container(
      key: CharacterLookPreview.panelKey,
      padding: const EdgeInsets.all(12),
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
          Semantics(
            label: CharacterLookPreview.honestyCopy,
            child: Text(
              CharacterLookPreview.honestyCopy,
              key: CharacterLookPreview.honestyKey,
              style: TextStyle(color: ink, fontSize: 13, height: 1.3),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('$_error', style: TextStyle(color: muted)),
            ),
          if (catalog != null) ...[
            const SizedBox(height: 10),
            Wrap(
              key: const Key('prefab-character-chip-row'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in catalog.looks)
                  _chip(
                    item.label.split(' (').first,
                    selected: item.lookId == _lookId,
                    onTap: () {
                      setState(() {
                        _lookId = item.lookId;
                        _role = 'front';
                        _expression = 'neutral';
                      });
                      widget.onLookSelected?.call(item.lookId);
                    },
                    ink: ink,
                    surface: raised,
                    key: Key('prefab-character-chip-${item.slug}'),
                    hint: 'Character ${item.label}',
                  ),
              ],
            ),
          ],
          if (look != null) ...[
            const SizedBox(height: 10),
            Wrap(
              key: const Key('prefab-look-role-row'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in const ['front', 'left', 'right', 'back'])
                  _chip(
                    role,
                    selected: _role == role,
                    onTap: () => setState(() => _role = role),
                    ink: ink,
                    surface: raised,
                    key: Key('prefab-look-role-$role'),
                    hint: 'Three-view $role',
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              key: const Key('prefab-look-expression-row'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final emotion in lookExpressionRoles)
                  _chip(
                    emotion,
                    selected: _expression == emotion,
                    onTap: () => setState(() => _expression = emotion),
                    ink: ink,
                    surface: raised,
                    key: Key('prefab-look-expression-$emotion'),
                    hint: 'Expression $emotion',
                  ),
              ],
            ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: duration,
              child: Row(
                key: Key(
                  'prefab-look-stage-${look.lookId}-$_role-$_expression',
                ),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _frame(
                    viewImage,
                    Key('prefab-look-view-${look.slug}-$_role'),
                    168,
                    168,
                    raised,
                  ),
                  const SizedBox(width: 10),
                  _frame(
                    exprImage,
                    Key(
                      'prefab-look-expression-view-${look.slug}-$_expression',
                    ),
                    128,
                    128,
                    raised,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(look.label, style: TextStyle(color: ink, fontSize: 14)),
            Text(look.wardrobe, style: TextStyle(color: muted, fontSize: 12)),
            Text(
              look.stateDescription,
              style: TextStyle(color: muted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Wrap(
              key: const Key('prefab-look-outfit-row'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final outfit in look.outfits)
                  Container(
                    key: Key('prefab-look-outfit-${look.slug}-${outfit.id}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: raised,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: highContrast ? ink : PrefabBayColors.hairline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final color in outfit.colors.values.take(3))
                          Container(
                            width: 12,
                            height: 12,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(
                              color: _parseColor(color),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: ink.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        Text(
                          outfit.label,
                          style: TextStyle(color: ink, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'personality=${look.personality.join(', ')}',
              key: Key('prefab-look-personality-${look.slug}'),
              style: TextStyle(color: muted, fontSize: 12),
            ),
            Text(
              'playTypes=${look.playTypes.join(', ')}',
              key: Key('prefab-look-play-types-${look.slug}'),
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _frame(
    Uint8List? bytes,
    Key key,
    double width,
    double height,
    Color raised,
  ) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: raised,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PrefabBayColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: bytes == null
          ? const SizedBox.expand()
          : Image.memory(
              bytes,
              key: key,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
            ),
    );
  }

  Widget _chip(
    String label, {
    required bool selected,
    required VoidCallback onTap,
    required Color ink,
    required Color surface,
    Key? key,
    String? hint,
  }) {
    return Semantics(
      button: true,
      label: hint ?? label,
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
}

Color _parseColor(String hex) {
  final value = hex.replaceFirst('#', '');
  if (value.length != 6) return PrefabBayColors.accent;
  return Color(int.parse('FF$value', radix: 16));
}
