import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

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
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return Material(
      key: const Key('mounted-cast-panel'),
      color: const Color(EditingBayTokens.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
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
                  color: const Color(EditingBayTokens.surfaceRaised),
                  borderRadius: radius,
                  border: Border.all(
                    color: const Color(EditingBayTokens.statusInfo),
                  ),
                ),
                child: const Text(
                  '原创 2D 占位；非 glTF/NeRF，不宣称 I-061/V-026',
                  style: TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final a in items) ...[
              _buildItemCard(a, radius),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildItemCard(AppliedPrefab a, BorderRadius radius) {
    final isLook = a.assetId.startsWith('look.');
    final assetSlug = a.assetId.contains('.')
        ? a.assetId.split('.')[1]
        : a.assetId;
    return Material(
      key: Key('mounted-cast-item-${a.id}'),
      color: const Color(EditingBayTokens.surfaceRaised),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              a.label,
              style: const TextStyle(
                color: Color(EditingBayTokens.textPrimary),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              isLook
                  ? '${a.type} · ${a.view} / ${a.expression}'
                  : '${a.type} · $assetSlug',
              style: const TextStyle(
                color: Color(EditingBayTokens.textSecondary),
                fontSize: 11,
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
                    child: _image('looks/$assetSlug/${a.view}.png', radius),
                  ),
                  SizedBox(
                    height: 110,
                    child: _image(
                      'looks/$assetSlug/expressions/${a.expression}.png',
                      radius,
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
                    semanticLabel: '${a.label} 视角',
                    value: a.view,
                    options: const ['front', 'back', 'left', 'right'],
                    radius: radius,
                    onChanged: (v) => session.setCharacterPose(a.id, view: v),
                  ),
                  _buildPoseDropdown(
                    dropdownKey: Key('cast-expression-${a.id}'),
                    semanticLabel: '${a.label} 表情',
                    value: a.expression,
                    options: const [
                      'neutral',
                      'smile',
                      'surprised',
                      'focused',
                    ],
                    radius: radius,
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
            color: const Color(EditingBayTokens.surface),
            borderRadius: radius,
            border: Border.all(color: const Color(EditingBayTokens.hairline)),
          ),
          alignment: Alignment.centerLeft,
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: dropdownKey,
              value: value,
              isDense: false,
              itemHeight: EditingBayTokens.minTouch,
              dropdownColor: const Color(EditingBayTokens.surfaceRaised),
              style: const TextStyle(
                color: Color(EditingBayTokens.textPrimary),
                fontSize: 13,
              ),
              items: [
                for (final v in options)
                  DropdownMenuItem(value: v, child: Text(v)),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
  }

  Widget _image(String path, BorderRadius radius) => Image.asset(
    'packages/studio_prefab_assets/assets/prefab/$path',
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: radius,
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      alignment: Alignment.center,
      child: const Text(
        '预览资源不可用',
        style: TextStyle(
          color: Color(EditingBayTokens.textSecondary),
          fontSize: 12,
        ),
      ),
    ),
  );
}
