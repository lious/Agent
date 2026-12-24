/// Slice C1 (2026-12-25): Inspector inline single-step effect enabled toggle
/// backed by U3 `SetEffectEnabled` and `controller.nleDocument`.
///
/// Web-safe pure Flutter/Dart: no `dart:io`, no `flutter/material.dart`,
/// no `studio_sdk`, no modal dialogs, and no hardcoded `Color(0x...)`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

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

  void _toggleEffect(String effectId, bool nextEnabled) {
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetEffectEnabled(effectId: effectId, enabled: nextEnabled),
      okMessage: nextEnabled ? '已启用效果 $effectId' : '已停用效果 $effectId',
      idPrefix: 'pro-fx-toggle',
    );
    setState(() => _lastOutcome = outcome);
  }

  @override
  Widget build(BuildContext context) {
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
            color: const Color(EditingBayTokens.surface),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: const Color(EditingBayTokens.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '文档效果开关（共 ${effects.length} 项）',
                key: const Key('inspector-effect-enabled-header'),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(EditingBayTokens.textPrimary),
                ),
              ),
              const SizedBox(height: 6),
              if (effects.isEmpty)
                const Text(
                  '当前工程暂无可切换的文档效果。',
                  key: Key('inspector-effect-enabled-empty'),
                  style: TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                  ),
                )
              else
                for (final effect in effects)
                  if (effect['id'] is String)
                    _buildEffectRow(effect),
              if (last != null) ...[
                const SizedBox(height: 6),
                Text(
                  last.message,
                  key: const Key('inspector-effect-enabled-outcome'),
                  style: TextStyle(
                    color: Color(
                      last.ok
                          ? EditingBayTokens.statusOk
                          : EditingBayTokens.statusError,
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

  Widget _buildEffectRow(Map<String, dynamic> effect) {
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
                Text(
                  '$type ($id)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
                Text(
                  '${enabled ? '已启用' : '已停用'}$ownerSummary',
                  key: Key('inspector-effect-state-$id'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(
                      enabled
                          ? EditingBayTokens.statusOk
                          : EditingBayTokens.textSecondary,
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
                  ? const Color(EditingBayTokens.accent)
                  : const Color(EditingBayTokens.surfaceRaised),
              foregroundColor: enabled
                  ? const Color(EditingBayTokens.onAccent)
                  : const Color(EditingBayTokens.textPrimary),
              side: BorderSide(
                color: Color(
                  enabled
                      ? EditingBayTokens.accent
                      : EditingBayTokens.hairline,
                ),
              ),
            ),
            onPressed: () => _toggleEffect(id, !enabled),
            icon: Icon(
              enabled
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: EditingBayTokens.iconSize,
            ),
            label: Text(enabled ? '停用' : '启用'),
          ),
        ],
      ),
    );
  }
}
