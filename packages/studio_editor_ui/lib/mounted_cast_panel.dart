import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_session.dart';

bool isCastPrefab(AppliedPrefab a) => [
  'lookView',
  'characterLook',
  'characterLookView',
  'lookExpression',
  'playScene',
  'playProp',
].contains(a.type);

const CreativeLibraryCatalog _creativeCatalog = CreativeLibraryCatalog();

/// Locale-aware host: reuses an ancestor [WorkbenchLocaleScope] when present,
/// otherwise falls back to the shared process store.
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
    style: TextStyle(color: Color(palette.textPrimary)),
    child: IconTheme.merge(
      data: IconThemeData(color: Color(palette.textPrimary)),
      child: Builder(builder: body),
    ),
  );
}

StudioUiLocale _creativeLocale(BuildContext context) =>
    (WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared)
        .locale;

String _creativeText(
  StudioUiLocale locale,
  CreativeLibraryKey key, [
  Map<String, Object> args = const {},
]) => _creativeCatalog.text(locale, key, args);

/// Display label for a stored pose value. zh-CN keeps the raw value.
String _poseLabel(StudioUiLocale locale, String value) {
  if (locale == StudioUiLocale.zhHans) return value;
  final key = switch (value) {
    'front' => CreativeLibraryKey.castViewFront,
    'back' => CreativeLibraryKey.castViewBack,
    'left' => CreativeLibraryKey.castViewLeft,
    'right' => CreativeLibraryKey.castViewRight,
    'neutral' => CreativeLibraryKey.castExpressionNeutral,
    'smile' => CreativeLibraryKey.castExpressionSmile,
    'surprised' => CreativeLibraryKey.castExpressionSurprised,
    'focused' => CreativeLibraryKey.castExpressionFocused,
    _ => null,
  };
  if (key == null) return value;
  return _creativeCatalog.text(locale, key);
}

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
    return _creativeLocaleHost(context, (inner) => _buildBody(inner, items));
  }

  Widget _buildBody(BuildContext context, List<AppliedPrefab> items) {
    final palette = EditingBayPalette.of(context);
    final locale = _creativeLocale(context);
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return Material(
      key: const Key('mounted-cast-panel'),
      color: Color(palette.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: Color(palette.hairline)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Container(
                key: const Key('mounted-cast-honesty-badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Color(palette.surfaceRaised),
                  borderRadius: radius,
                  border: Border.all(color: Color(palette.statusInfo)),
                ),
                child: Text(
                  _creativeText(locale, CreativeLibraryKey.castHonesty),
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final a in items) ...[
              _buildItemCard(context, a, radius, palette, locale),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildItemCard(
    BuildContext context,
    AppliedPrefab a,
    BorderRadius radius,
    EditingBayPalette palette,
    StudioUiLocale locale,
  ) {
    final isLook = a.assetId.startsWith('look.');
    final assetSlug = a.assetId.contains('.')
        ? a.assetId.split('.')[1]
        : a.assetId;
    final summary = isLook
        ? '${a.type} · ${_poseLabel(locale, a.view)} / ${_poseLabel(locale, a.expression)}'
        : '${a.type} · $assetSlug';
    final summaryText = Text(
      summary,
      style: TextStyle(color: Color(palette.textSecondary), fontSize: 11),
    );
    return Material(
      key: Key('mounted-cast-item-${a.id}'),
      color: Color(palette.surfaceRaised),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: Color(palette.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              a.label,
              style: TextStyle(
                color: Color(palette.textPrimary),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 2),
            if (locale == StudioUiLocale.zhHans)
              summaryText
            else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: summaryText,
                ),
              ),
            if (isLook && !controls) ...[
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 110,
                    child: _image(
                      'looks/$assetSlug/${a.view}.png',
                      radius,
                      palette,
                      locale,
                    ),
                  ),
                  SizedBox(
                    height: 110,
                    child: _image(
                      'looks/$assetSlug/expressions/${a.expression}.png',
                      radius,
                      palette,
                      locale,
                    ),
                  ),
                ],
              ),
            ],
            if (isLook && controls) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildPoseDropdown(
                    dropdownKey: Key('cast-view-${a.id}'),
                    semanticLabel: locale == StudioUiLocale.zhHans
                        ? '${a.label} 视角'
                        : _creativeText(
                            locale,
                            CreativeLibraryKey.castViewSemantics,
                            {
                              'label': CreativeLibraryCatalog.isolateUser(
                                a.label,
                              ),
                            },
                          ),
                    value: a.view,
                    options: const ['front', 'back', 'left', 'right'],
                    radius: radius,
                    palette: palette,
                    locale: locale,
                    onChanged: (v) => session.setCharacterPose(a.id, view: v),
                  ),
                  _buildPoseDropdown(
                    dropdownKey: Key('cast-expression-${a.id}'),
                    semanticLabel: locale == StudioUiLocale.zhHans
                        ? '${a.label} 表情'
                        : _creativeText(
                            locale,
                            CreativeLibraryKey.castExpressionSemantics,
                            {
                              'label': CreativeLibraryCatalog.isolateUser(
                                a.label,
                              ),
                            },
                          ),
                    value: a.expression,
                    options: const [
                      'neutral',
                      'smile',
                      'surprised',
                      'focused',
                    ],
                    radius: radius,
                    palette: palette,
                    locale: locale,
                    onChanged: (v) =>
                        session.setCharacterPose(a.id, expression: v),
                  ),
                ],
              ),
            ],
            if (!isLook && !controls) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 110,
                child: _image(
                  '${a.type == 'playScene' ? 'scenes' : 'props'}/$assetSlug.png',
                  radius,
                  palette,
                  locale,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPoseDropdown({
    required Key dropdownKey,
    required String semanticLabel,
    required String value,
    required List<String> options,
    required BorderRadius radius,
    required EditingBayPalette palette,
    required StudioUiLocale locale,
    required ValueChanged<String?> onChanged,
  }) {
    return Semantics(
      label: semanticLabel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Color(palette.surface),
            borderRadius: radius,
            border: Border.all(color: Color(palette.hairline)),
          ),
          alignment: AlignmentDirectional.centerStart,
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: dropdownKey,
              value: value,
              isDense: false,
              itemHeight: EditingBayTokens.minTouch,
              dropdownColor: Color(palette.surfaceRaised),
              style: TextStyle(color: Color(palette.textPrimary), fontSize: 13),
              items: [
                for (final v in options)
                  DropdownMenuItem(
                    value: v,
                    child: Text(_poseLabel(locale, v)),
                  ),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
  }

  Widget _image(
    String path,
    BorderRadius radius,
    EditingBayPalette palette,
    StudioUiLocale locale,
  ) => Image.asset(
    'packages/studio_prefab_assets/assets/prefab/$path',
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Color(palette.surface),
        borderRadius: radius,
        border: Border.all(color: Color(palette.hairline)),
      ),
      alignment: Alignment.center,
      child: Text(
        _creativeText(locale, CreativeLibraryKey.castUnavailable),
        style: TextStyle(color: Color(palette.textSecondary), fontSize: 12),
      ),
    ),
  );
}
