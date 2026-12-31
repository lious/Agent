/// Slice C1 (2026-12-25) & Slice A45 (2027-01-01): Inspector inline single-step
/// effect enabled toggle backed by U3 `SetEffectEnabled` and `controller.nleDocument`,
/// wired to M47 dynamic `EditingBayPalette.of(context)` and 5-locale RTL.
///
/// Web-safe pure Flutter/Dart: no `dart:io`, no `flutter/material.dart`,
/// no `studio_sdk`, no modal dialogs, and no hardcoded `Color(0x...)`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'inspector_status_panels_i18n.dart';
import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

const double _kMinTouch = EditingBayTokens.minTouch;

/// CapCut-aligned per-effect single-step eye/enabled toggle ("效果开关")
/// reading directly from `controller.nleDocument.toJson()['effects']` and
/// committing `SetEffectEnabled` via `controller.applyDocumentEditOperation`.
class InspectorEffectEnabledControls extends StatefulWidget {
  const InspectorEffectEnabledControls({
    super.key,
    required this.controller,
  });

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorEffectEnabledControls> createState() =>
      _InspectorEffectEnabledControlsState();
}

class _InspectorEffectEnabledControlsState
    extends State<InspectorEffectEnabledControls> {
  InspectorEditOutcome? _lastOutcome;

  void _toggleEffect(
    InspectorStatusPanelsI18n i18n,
    String effectId,
    bool nextEnabled,
  ) {
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetEffectEnabled(effectId: effectId, enabled: nextEnabled),
      okMessage: i18n.effectToggleOutcome(effectId, nextEnabled),
      idPrefix: 'pro-fx-toggle',
    );
    setState(() => _lastOutcome = outcome);
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = InspectorStatusPanelsI18n.of(context);

    return ListenableBuilder(
      listenable: widget.controller.session,
      builder: (context, _) {
        final projectJson = widget.controller.nleDocument.toJson();
        final effects = (projectJson['effects'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: false);
        final last = _lastOutcome;

        return Container(
          key: const Key('inspector-effect-enabled-section'),
          margin: const EdgeInsets.only(top: 6, bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Color(palette.surface),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: Color(palette.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    '${i18n.effectHeaderLabel()}${i18n.effectCountBadge(effects.length)}',
                    key: const Key('inspector-effect-enabled-header'),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(palette.textPrimary),
                    ),
                  ),
                  Directionality(
                    key: const Key('a45-effect-technical-ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '#${effects.length}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(palette.textSecondary),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (effects.isEmpty)
                Text(
                  i18n.effectEmpty(),
                  key: const Key('inspector-effect-enabled-empty'),
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                  ),
                )
              else
                for (final effect in effects)
                  if (effect['id'] is String)
                    _buildEffectRow(palette, i18n, effect),
              if (last != null) ...[
                const SizedBox(height: 6),
                Text(
                  last.message,
                  key: const Key('inspector-effect-enabled-outcome'),
                  style: TextStyle(
                    color: Color(
                      last.ok ? palette.statusOk : palette.statusError,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildEffectRow(
    EditingBayPalette palette,
    InspectorStatusPanelsI18n i18n,
    Map<String, dynamic> effect,
  ) {
    final id = effect['id'] as String;
    final type = '${effect['type'] ?? 'unknown'}';
    final enabled = effect['enabled'] != false;
    final owner = effect['owner'] is Map
        ? Map<String, dynamic>.from(effect['owner'] as Map)
        : const <String, dynamic>{};
    final ownerSummary = owner.isEmpty
        ? ''
        : ' · ${owner['kind'] ?? ''}:${owner['id'] ?? ''}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$type ($id)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(palette.textPrimary),
                    ),
                  ),
                ),
                Text(
                  '${i18n.effectState(enabled)}$ownerSummary',
                  key: Key('inspector-effect-state-$id'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(
                      enabled ? palette.statusOk : palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            key: Key('inspector-effect-toggle-$id'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(_kMinTouch, _kMinTouch),
              backgroundColor: enabled
                  ? Color(palette.accent)
                  : Color(palette.surfaceRaised),
              foregroundColor: enabled
                  ? Color(palette.onAccent)
                  : Color(palette.textPrimary),
              side: BorderSide(
                color: Color(enabled ? palette.accent : palette.hairline),
              ),
            ),
            onPressed: () => _toggleEffect(i18n, id, !enabled),
            icon: Icon(
              enabled
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: EditingBayTokens.iconSize,
            ),
            label: Text(i18n.effectToggleAction(enabled)),
          ),
        ],
      ),
    );
  }
}
