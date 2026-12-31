/// Workbench UI Slice B (2026-12-17) + Slice M21 (2026-12-25):
/// inspector "序列文件 LUT" and directional transition inline controls
/// (push / slide / wipe).
/// Web-safe: no dart:io. The .cube text is supplied by a host-injected
/// picker callback or pasted inline; this library never opens files.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'media_archive_lut_3panels_i18n.dart';
import 'workbench_editing_bay_theme.dart';

/// Host-injected picker returning .cube file text (null = user cancelled).
typedef FileLutCubeTextPicker = Future<String?> Function();

const _touch = Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch);

ButtonStyle _primaryTouchStyle(BuildContext context) => FilledButton.styleFrom(
  minimumSize: _touch,
  backgroundColor: Color(EditingBayPalette.of(context).accent),
  foregroundColor: Color(EditingBayPalette.of(context).onAccent),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
  ),
);

ButtonStyle _secondaryTouchStyle(BuildContext context) => OutlinedButton.styleFrom(
  minimumSize: _touch,
  foregroundColor: Color(EditingBayPalette.of(context).textPrimary),
  side: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
  ),
);

Widget _m21SectionCard({
  required Key key,
  required String title,
  required Key statusBadgeKey,
  required String statusLabel,
  required Color statusColor,
  required Widget child,
}) {
  return Builder(builder: (context) {
  return Material(
    key: key,
    color: Color(EditingBayPalette.of(context).surface),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      side: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(EditingBayPalette.of(context).textPrimary),
                ),
              ),
              Container(
                key: statusBadgeKey,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Color(EditingBayPalette.of(context).surfaceRaised),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    ),
  );
  });
}

Widget _m21FeedbackBanner({
  required Key key,
  required String message,
  required bool ok,
}) {
  return Builder(builder: (context) {
  final tone = ok
      ? Color(EditingBayPalette.of(context).statusOk)
      : Color(EditingBayPalette.of(context).statusError);
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Color(EditingBayPalette.of(context).surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: tone.withValues(alpha: 0.65)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ok ? Icons.check_circle_outline : Icons.error_outline,
            size: 16,
            color: tone,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              key: key,
              style: TextStyle(fontSize: 11, color: tone),
            ),
          ),
        ],
      ),
    ),
  );
  });
}

Widget _m21InfoBanner({required String text, Key? key, Color? tone}) {
  return Builder(builder: (context) {
  final color = tone ?? Color(EditingBayPalette.of(context).textSecondary);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Color(EditingBayPalette.of(context).surfaceRaised),
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      border: Border.all(
        color: tone != null
            ? tone.withValues(alpha: 0.55)
            : Color(EditingBayPalette.of(context).hairline),
      ),
    ),
    child: Text(
      text,
      key: key,
      style: TextStyle(fontSize: 11, color: color),
    ),
  );
  });
}

/// B1: inline "序列文件 LUT" block.
class InspectorFileLutControls extends StatefulWidget {
  const InspectorFileLutControls({
    super.key,
    required this.controller,
    this.cubeTextPicker,
  });

  final ProfessionalWorkbenchController controller;

  /// Optional host picker. When null, the inline paste field is used.
  final FileLutCubeTextPicker? cubeTextPicker;

  @override
  State<InspectorFileLutControls> createState() =>
      _InspectorFileLutControlsState();
}

class _InspectorFileLutControlsState extends State<InspectorFileLutControls> {
  final _paste = TextEditingController();
  InspectorEditOutcome? _last;

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    String? text;
    final picker = widget.cubeTextPicker;
    if (picker != null) {
      try {
        text = await picker();
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _last = InspectorEditOutcome.refused(
            'S2_LUT_CUBE_UNAVAILABLE',
            MediaArchiveLut3PanelsStrings.of(context).lutCubeUnavailable,
          );
        });
        return;
      }
      if (text == null) return; // cancelled: no change
    } else {
      text = _paste.text;
      if (text.trim().isEmpty) {
        setState(() {
          _last = InspectorEditOutcome.refused(
            'S2_LUT_CUBE_UNAVAILABLE',
            MediaArchiveLut3PanelsStrings.of(context).lutCubeMissingInput,
          );
        });
        return;
      }
    }
    if (!mounted) return;
    final outcome = widget.controller.applyInspectorSequenceFileLut(text);
    setState(() => _last = outcome);
  }

  void _clear() {
    final outcome = widget.controller.removeInspectorSequenceFileLut();
    setState(() => _last = outcome);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final effect = c.sequenceFileLutEffect;
    final locked = c.sequenceFileLutLocked;
    final cube = effect == null
        ? null
        : (effect['parameters'] as Map?)?['cubeText'] as String?;
    final sizeLine = cube
        ?.split('\n')
        .map((l) => l.trim())
        .where((l) => l.startsWith('LUT_3D_SIZE') || l.startsWith('LUT_1D_SIZE'))
        .firstOrNull;
    final last = _last;
    final t = MediaArchiveLut3PanelsStrings.of(context);
    final statusLabel = locked
        ? t.lutBadgeLocked
        : (effect == null ? t.lutBadgeUnset : (sizeLine ?? t.lutBadgeLoaded));
    final statusColor = locked
        ? Color(EditingBayPalette.of(context).statusWarn)
        : (effect == null
            ? Color(EditingBayPalette.of(context).textSecondary)
            : Color(EditingBayPalette.of(context).accent));

    return _m21SectionCard(
      key: const Key('inspector-file-lut-section'),
      title: t.lutTitle,
      statusBadgeKey: const Key('inspector-file-lut-status-badge'),
      statusLabel: statusLabel,
      statusColor: statusColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _m21InfoBanner(
            key: const Key('inspector-file-lut-state'),
            text: effect == null ? t.lutStateUnset : t.lutStateSet(sizeLine),
            tone: effect == null
                ? Color(EditingBayPalette.of(context).textSecondary)
                : Color(EditingBayPalette.of(context).textPrimary),
          ),
          if (locked) ...[
            const SizedBox(height: 6),
            _m21InfoBanner(
              key: const Key('inspector-file-lut-locked'),
              text: t.lutTrackLockedNotice,
              tone: Color(EditingBayPalette.of(context).statusWarn),
            ),
          ],
          if (widget.cubeTextPicker == null) ...[
            const SizedBox(height: 8),
            TextField(
              key: const Key('inspector-file-lut-text'),
              controller: _paste,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: t.lutPasteLabel,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('inspector-file-lut-pick'),
                style: _secondaryTouchStyle(context),
                onPressed: _pick,
                icon: const Icon(Icons.gradient),
                label: Text(
                  widget.cubeTextPicker == null ? t.lutApplyTextBtn : t.lutPickFileBtn,
                ),
              ),
              OutlinedButton.icon(
                key: const Key('inspector-file-lut-clear'),
                style: _secondaryTouchStyle(context),
                onPressed: effect == null ? null : _clear,
                icon: const Icon(Icons.layers_clear),
                label: Text(t.lutClearBtn),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Directionality(
                key: const Key('c48-lut-push-technical-ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  'SetFileLut (.cube)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(EditingBayPalette.of(context).textSecondary),
                  ),
                ),
              ),
              Text(
                t.lutHonestyNote,
                style: TextStyle(
                  fontSize: 11,
                  color: Color(EditingBayPalette.of(context).textSecondary),
                ),
              ),
            ],
          ),
          if (last != null)
            _m21FeedbackBanner(
              key: Key(
                last.ok
                    ? 'inspector-file-lut-status'
                    : 'inspector-file-lut-error',
              ),
              message: last.message,
              ok: last.ok,
            ),
        ],
      ),
    );
  }
}

/// Reusable 4-direction selector for inline directional transition controls.
class _FourDirectionSelector extends StatelessWidget {
  const _FourDirectionSelector({
    required this.keyPrefix,
    required this.allowedDirections,
    required this.selectedDirection,
    required this.appliedDirection,
    required this.onSelect,
  });

  final String keyPrefix;
  final Set<String> allowedDirections;
  final String selectedDirection;
  final Object? appliedDirection;
  final ValueChanged<String> onSelect;

  static const _icons = {
    'left': Icons.arrow_back,
    'right': Icons.arrow_forward,
    'up': Icons.arrow_upward,
    'down': Icons.arrow_downward,
  };
  static const _order = ['left', 'right', 'up', 'down'];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final dir in _order)
          if (allowedDirections.contains(dir))
            Semantics(
              selected: selectedDirection == dir,
              button: true,
              child: OutlinedButton.icon(
                key: Key('$keyPrefix-$dir'),
                onPressed: () => onSelect(dir),
                style: OutlinedButton.styleFrom(
                  minimumSize: _touch,
                  backgroundColor: selectedDirection == dir
                      ? Color(EditingBayPalette.of(context).accent)
                      : Color(EditingBayPalette.of(context).surfaceRaised),
                  foregroundColor: selectedDirection == dir
                      ? Color(EditingBayPalette.of(context).onAccent)
                      : Color(EditingBayPalette.of(context).textPrimary),
                  side: BorderSide(
                    width: selectedDirection == dir ? 2 : 1,
                    color: selectedDirection == dir
                        ? Color(EditingBayPalette.of(context).accent)
                        : Color(EditingBayPalette.of(context).hairline),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                  ),
                ),
                icon: Icon(_icons[dir], size: 16),
                label: Text(
                  '${MediaArchiveLut3PanelsStrings.of(context).directionLabel(dir)}${appliedDirection == dir ? ' ●' : ''}',
                ),
              ),
            ),
      ],
    );
  }
}

/// B2: inline "推镜转场" block for the selected LEFT clip.
class InspectorPushTransitionControls extends StatefulWidget {
  const InspectorPushTransitionControls({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorPushTransitionControls> createState() =>
      _InspectorPushTransitionControlsState();
}

class _InspectorPushTransitionControlsState
    extends State<InspectorPushTransitionControls> {
  final _before = TextEditingController(text: '6');
  final _after = TextEditingController(text: '6');
  String _direction = doc.pushTransitionDefaultDirection;
  String? _boundLeftId;
  bool _bound = false;
  InspectorEditOutcome? _last;

  @override
  void dispose() {
    _before.dispose();
    _after.dispose();
    super.dispose();
  }

  String? get _leftId =>
      widget.controller.session.selected.firstOrNull?.id;

  void _syncFromDocument(String? leftId) {
    if (_bound && leftId == _boundLeftId) return;
    _bound = true;
    _boundLeftId = leftId;
    _direction = doc.pushTransitionDefaultDirection;
    _before.text = '6';
    _after.text = '6';
    if (leftId == null) return;
    final existing = widget.controller.pushTransitionForLeftClip(leftId);
    if (existing == null) return;
    final p = existing['parameters'] as Map;
    final dir = p['direction'];
    if (dir is String && doc.pushTransitionDirections.contains(dir)) {
      _direction = dir;
    }
    final perFrame = widget.controller.sequenceFrameRateQ.frameTime(BigInt.one);
    int frames(String key) {
      final q = doc.Q.fromJson(Map<String, dynamic>.from(p[key] as Map));
      return ((q.n * perFrame.d) ~/ (q.d * perFrame.n)).toInt();
    }

    _before.text = '${frames('before')}';
    _after.text = '${frames('after')}';
  }

  void _apply() {
    final leftId = _leftId;
    if (leftId == null) {
      setState(() {
        _last = InspectorEditOutcome.refused(
          'CLIP_NOT_FOUND',
          MediaArchiveLut3PanelsStrings.of(context).transitionSelectLeftClipError,
        );
      });
      return;
    }
    final b = int.tryParse(_before.text.trim());
    final a = int.tryParse(_after.text.trim());
    if (b == null || a == null) {
      final message = MediaArchiveLut3PanelsStrings.of(context).transitionRangeError;
      widget.controller.status(message);
      setState(() {
        _last = InspectorEditOutcome.refused('TRANSITION_RANGE', message);
      });
      return;
    }
    final outcome = widget.controller.applyInspectorPushTransition(
      leftId,
      direction: _direction,
      beforeFrames: b,
      afterFrames: a,
    );
    setState(() => _last = outcome);
  }

  void _remove() {
    final leftId = _leftId;
    if (leftId == null) return;
    final outcome = widget.controller.removeInspectorPushTransition(leftId);
    setState(() {
      _last = outcome;
      if (outcome.ok) _direction = doc.pushTransitionDefaultDirection;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final leftId = _leftId;
    _syncFromDocument(leftId);
    final existing = leftId == null ? null : c.pushTransitionForLeftClip(leftId);
    final rightId = leftId == null ? null : c.pushRightNeighbourId(leftId);
    final currentDir = existing == null
        ? null
        : (existing['parameters'] as Map)['direction'];
    final last = _last;
    final t = MediaArchiveLut3PanelsStrings.of(context);
    final dirText = t.directionLabel(_direction);
    final badgeLabel = t.transitionBadge(existing != null, dirText);
    final badgeColor = existing == null
        ? Color(EditingBayPalette.of(context).textSecondary)
        : Color(EditingBayPalette.of(context).accent);

    return _m21SectionCard(
      key: const Key('inspector-push-section'),
      title: t.pushTitle,
      statusBadgeKey: const Key('inspector-push-status-badge'),
      statusLabel: badgeLabel,
      statusColor: badgeColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _m21InfoBanner(
            key: const Key('inspector-push-pair'),
            text: leftId == null
                ? t.transitionNoClipSelected
                : t.transitionCutPair(leftId, rightId),
          ),
          const SizedBox(height: 6),
          Text(
            t.pushState(existing != null, t.directionLabel('$currentDir')),
            key: const Key('inspector-push-state'),
            style: TextStyle(
              fontSize: 12,
              color: Color(EditingBayPalette.of(context).textPrimary),
            ),
          ),
          const SizedBox(height: 8),
          _FourDirectionSelector(
            keyPrefix: 'inspector-push-dir',
            allowedDirections: doc.pushTransitionDirections,
            selectedDirection: _direction,
            appliedDirection: currentDir,
            onSelect: (dir) => setState(() => _direction = dir),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('inspector-push-before'),
                  controller: _before,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t.transitionBeforeLabel),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('inspector-push-after'),
                  controller: _after,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t.transitionAfterLabel),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                key: const Key('inspector-push-apply'),
                style: _primaryTouchStyle(context),
                onPressed: _apply,
                child: Text(t.pushApplyBtn),
              ),
              OutlinedButton(
                key: const Key('inspector-push-remove'),
                style: _secondaryTouchStyle(context),
                onPressed: existing == null ? null : _remove,
                child: Text(t.pushRemoveBtn),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t.pushNote,
            style: TextStyle(
              fontSize: 11,
              color: Color(EditingBayPalette.of(context).textSecondary),
            ),
          ),
          if (last != null)
            _m21FeedbackBanner(
              key: Key(
                last.ok ? 'inspector-push-status' : 'inspector-push-error',
              ),
              message: last.message,
              ok: last.ok,
            ),
        ],
      ),
    );
  }
}

/// Batch 2 Slice 1: inline "滑入覆盖转场" (G6 slide) block for the selected LEFT clip.
class InspectorSlideTransitionControls extends StatefulWidget {
  const InspectorSlideTransitionControls({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorSlideTransitionControls> createState() =>
      _InspectorSlideTransitionControlsState();
}

class _InspectorSlideTransitionControlsState
    extends State<InspectorSlideTransitionControls> {
  final _before = TextEditingController(text: '6');
  final _after = TextEditingController(text: '6');
  String _direction = doc.slideTransitionDefaultDirection;
  String? _boundLeftId;
  bool _bound = false;
  InspectorEditOutcome? _last;

  @override
  void dispose() {
    _before.dispose();
    _after.dispose();
    super.dispose();
  }

  String? get _leftId =>
      widget.controller.session.selected.firstOrNull?.id;

  void _syncFromDocument(String? leftId) {
    if (_bound && leftId == _boundLeftId) return;
    _bound = true;
    _boundLeftId = leftId;
    _direction = doc.slideTransitionDefaultDirection;
    _before.text = '6';
    _after.text = '6';
    if (leftId == null) return;
    final existing = widget.controller.slideTransitionForLeftClip(leftId);
    if (existing == null) return;
    final p = existing['parameters'] as Map;
    final dir = p['direction'];
    if (dir is String && doc.slideTransitionDirections.contains(dir)) {
      _direction = dir;
    }
    final perFrame = widget.controller.sequenceFrameRateQ.frameTime(BigInt.one);
    int frames(String key) {
      final q = doc.Q.fromJson(Map<String, dynamic>.from(p[key] as Map));
      return ((q.n * perFrame.d) ~/ (q.d * perFrame.n)).toInt();
    }

    _before.text = '${frames('before')}';
    _after.text = '${frames('after')}';
  }

  void _apply() {
    final leftId = _leftId;
    if (leftId == null) {
      setState(() {
        _last = InspectorEditOutcome.refused(
          'CLIP_NOT_FOUND',
          MediaArchiveLut3PanelsStrings.of(context).transitionSelectLeftClipError,
        );
      });
      return;
    }
    final b = int.tryParse(_before.text.trim());
    final a = int.tryParse(_after.text.trim());
    if (b == null || a == null) {
      final message = MediaArchiveLut3PanelsStrings.of(context).transitionRangeError;
      widget.controller.status(message);
      setState(() {
        _last = InspectorEditOutcome.refused('TRANSITION_RANGE', message);
      });
      return;
    }
    final outcome = widget.controller.applyInspectorSlideTransition(
      leftId,
      direction: _direction,
      beforeFrames: b,
      afterFrames: a,
    );
    setState(() => _last = outcome);
  }

  void _remove() {
    final leftId = _leftId;
    if (leftId == null) return;
    final outcome = widget.controller.removeInspectorSlideTransition(leftId);
    setState(() {
      _last = outcome;
      if (outcome.ok) _direction = doc.slideTransitionDefaultDirection;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final leftId = _leftId;
    _syncFromDocument(leftId);
    final existing =
        leftId == null ? null : c.slideTransitionForLeftClip(leftId);
    final rightId = leftId == null ? null : c.pushRightNeighbourId(leftId);
    final currentDir = existing == null
        ? null
        : (existing['parameters'] as Map)['direction'];
    final last = _last;
    final t = MediaArchiveLut3PanelsStrings.of(context);
    final dirText = t.directionLabel(_direction);
    final badgeLabel = t.transitionBadge(existing != null, dirText);
    final badgeColor = existing == null
        ? Color(EditingBayPalette.of(context).textSecondary)
        : Color(EditingBayPalette.of(context).accent);

    return _m21SectionCard(
      key: const Key('inspector-slide-section'),
      title: t.slideTitle,
      statusBadgeKey: const Key('inspector-slide-status-badge'),
      statusLabel: badgeLabel,
      statusColor: badgeColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _m21InfoBanner(
            key: const Key('inspector-slide-pair'),
            text: leftId == null
                ? t.transitionNoClipSelected
                : t.transitionCutPair(leftId, rightId),
          ),
          const SizedBox(height: 6),
          Text(
            t.slideState(existing != null, t.directionLabel('$currentDir')),
            key: const Key('inspector-slide-state'),
            style: TextStyle(
              fontSize: 12,
              color: Color(EditingBayPalette.of(context).textPrimary),
            ),
          ),
          const SizedBox(height: 8),
          _FourDirectionSelector(
            keyPrefix: 'inspector-slide-dir',
            allowedDirections: doc.slideTransitionDirections,
            selectedDirection: _direction,
            appliedDirection: currentDir,
            onSelect: (dir) => setState(() => _direction = dir),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('inspector-slide-before'),
                  controller: _before,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t.transitionBeforeLabel),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('inspector-slide-after'),
                  controller: _after,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t.transitionAfterLabel),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                key: const Key('inspector-slide-apply'),
                style: _primaryTouchStyle(context),
                onPressed: _apply,
                child: Text(t.slideApplyBtn),
              ),
              OutlinedButton(
                key: const Key('inspector-slide-remove'),
                style: _secondaryTouchStyle(context),
                onPressed: existing == null ? null : _remove,
                child: Text(t.slideRemoveBtn),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t.slideNote,
            style: TextStyle(
              fontSize: 11,
              color: Color(EditingBayPalette.of(context).textSecondary),
            ),
          ),
          if (last != null)
            _m21FeedbackBanner(
              key: Key(
                last.ok ? 'inspector-slide-status' : 'inspector-slide-error',
              ),
              message: last.message,
              ok: last.ok,
            ),
        ],
      ),
    );
  }
}

/// Batch 3 Slice 1: inline "硬边擦除转场" (G7 wipe) block for the selected LEFT clip.
class InspectorWipeTransitionControls extends StatefulWidget {
  const InspectorWipeTransitionControls({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorWipeTransitionControls> createState() =>
      _InspectorWipeTransitionControlsState();
}

class _InspectorWipeTransitionControlsState
    extends State<InspectorWipeTransitionControls> {
  final _before = TextEditingController(text: '6');
  final _after = TextEditingController(text: '6');
  String _direction = doc.wipeTransitionDefaultDirection;
  String? _boundLeftId;
  bool _bound = false;
  InspectorEditOutcome? _last;

  @override
  void dispose() {
    _before.dispose();
    _after.dispose();
    super.dispose();
  }

  String? get _leftId =>
      widget.controller.session.selected.firstOrNull?.id;

  void _syncFromDocument(String? leftId) {
    if (_bound && leftId == _boundLeftId) return;
    _bound = true;
    _boundLeftId = leftId;
    _direction = doc.wipeTransitionDefaultDirection;
    _before.text = '6';
    _after.text = '6';
    if (leftId == null) return;
    final existing = widget.controller.wipeTransitionForLeftClip(leftId);
    if (existing == null) return;
    final p = existing['parameters'] as Map;
    final dir = p['direction'];
    if (dir is String && doc.wipeTransitionDirections.contains(dir)) {
      _direction = dir;
    }
    final perFrame = widget.controller.sequenceFrameRateQ.frameTime(BigInt.one);
    int frames(String key) {
      final q = doc.Q.fromJson(Map<String, dynamic>.from(p[key] as Map));
      return ((q.n * perFrame.d) ~/ (q.d * perFrame.n)).toInt();
    }

    _before.text = '${frames('before')}';
    _after.text = '${frames('after')}';
  }

  void _apply() {
    final leftId = _leftId;
    if (leftId == null) {
      setState(() {
        _last = InspectorEditOutcome.refused(
          'CLIP_NOT_FOUND',
          MediaArchiveLut3PanelsStrings.of(context).transitionSelectLeftClipError,
        );
      });
      return;
    }
    final b = int.tryParse(_before.text.trim());
    final a = int.tryParse(_after.text.trim());
    if (b == null || a == null) {
      final message = MediaArchiveLut3PanelsStrings.of(context).transitionRangeError;
      widget.controller.status(message);
      setState(() {
        _last = InspectorEditOutcome.refused('TRANSITION_RANGE', message);
      });
      return;
    }
    final outcome = widget.controller.applyInspectorWipeTransition(
      leftId,
      direction: _direction,
      beforeFrames: b,
      afterFrames: a,
    );
    setState(() => _last = outcome);
  }

  void _remove() {
    final leftId = _leftId;
    if (leftId == null) return;
    final outcome = widget.controller.removeInspectorWipeTransition(leftId);
    setState(() {
      _last = outcome;
      if (outcome.ok) _direction = doc.wipeTransitionDefaultDirection;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final leftId = _leftId;
    _syncFromDocument(leftId);
    final existing =
        leftId == null ? null : c.wipeTransitionForLeftClip(leftId);
    final rightId = leftId == null ? null : c.pushRightNeighbourId(leftId);
    final currentDir = existing == null
        ? null
        : (existing['parameters'] as Map)['direction'];
    final last = _last;
    final t = MediaArchiveLut3PanelsStrings.of(context);
    final dirText = t.directionLabel(_direction);
    final badgeLabel = t.transitionBadge(existing != null, dirText);
    final badgeColor = existing == null
        ? Color(EditingBayPalette.of(context).textSecondary)
        : Color(EditingBayPalette.of(context).accent);

    return _m21SectionCard(
      key: const Key('inspector-wipe-section'),
      title: t.wipeTitle,
      statusBadgeKey: const Key('inspector-wipe-status-badge'),
      statusLabel: badgeLabel,
      statusColor: badgeColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _m21InfoBanner(
            key: const Key('inspector-wipe-pair'),
            text: leftId == null
                ? t.transitionNoClipSelected
                : t.transitionCutPair(leftId, rightId),
          ),
          const SizedBox(height: 6),
          Text(
            t.wipeState(existing != null, t.directionLabel('$currentDir')),
            key: const Key('inspector-wipe-state'),
            style: TextStyle(
              fontSize: 12,
              color: Color(EditingBayPalette.of(context).textPrimary),
            ),
          ),
          const SizedBox(height: 8),
          _FourDirectionSelector(
            keyPrefix: 'inspector-wipe-dir',
            allowedDirections: doc.wipeTransitionDirections,
            selectedDirection: _direction,
            appliedDirection: currentDir,
            onSelect: (dir) => setState(() => _direction = dir),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('inspector-wipe-before'),
                  controller: _before,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t.transitionBeforeLabel),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('inspector-wipe-after'),
                  controller: _after,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t.transitionAfterLabel),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                key: const Key('inspector-wipe-apply'),
                style: _primaryTouchStyle(context),
                onPressed: _apply,
                child: Text(t.wipeApplyBtn),
              ),
              OutlinedButton(
                key: const Key('inspector-wipe-remove'),
                style: _secondaryTouchStyle(context),
                onPressed: existing == null ? null : _remove,
                child: Text(t.wipeRemoveBtn),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t.wipeNote,
            style: TextStyle(
              fontSize: 11,
              color: Color(EditingBayPalette.of(context).textSecondary),
            ),
          ),
          if (last != null)
            _m21FeedbackBanner(
              key: Key(
                last.ok ? 'inspector-wipe-status' : 'inspector-wipe-error',
              ),
              message: last.message,
              ok: last.ok,
            ),
        ],
      ),
    );
  }
}
